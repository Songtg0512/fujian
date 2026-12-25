import AppKit
import FuJianCore
import SwiftUI

@MainActor
final class EditorOverlayState: ObservableObject {
    @Published var showDuePicker = false

    var hasOpenOverlay: Bool {
        showDuePicker
    }

    func dismissAll() {
        showDuePicker = false
    }
}

@MainActor
final class NoteEditorController {
    private var panel: NSPanel?
    private var host: FirstMouseHostingView<AnyView>?
    private var noteID: UUID?
    private var isNew = false
    private var store: NoteStore?
    private var preferences: AppPreferences?
    private var previousApp: NSRunningApplication?
    private var onDismiss: (() -> Void)?
    private var onSnapToEdge: ((EdgeAnchor, NSScreen) -> Void)?
    private var screen: NSScreen?
    private let undoToast = UndoToastController()
    private let overlayState = EditorOverlayState()

    var isOpen: Bool { panel?.isVisible == true }
    var editingNoteID: UUID? { isOpen ? noteID : nil }

    private func makeRootEditorView(note: StickyNote, isNew: Bool, store: NoteStore, preferences: AppPreferences) -> AnyView {
        AnyView(
            EditorView(
                store: store,
                preferences: preferences,
                overlayState: overlayState,
                note: note,
                isNew: isNew,
                onClose: { [weak self] in self?.close() },
                onDelete: { [weak self] in self?.deleteCurrentNote(preferences: preferences) },
                onDragEnded: { [weak self] in self?.clampPanelToScreen() },
                onSwitchNote: { [weak self] target in self?.switchNote(to: target) }
            )
            .id(note.id)
        )
    }

    func switchNote(to target: StickyNote) {
        guard isOpen, let host, let store, let preferences else { return }
        if let currentID = noteID {
            if isNew {
                store.finishDraft(id: currentID)
            } else {
                store.saveNow()
            }
        }
        overlayState.dismissAll()
        self.noteID = target.id
        self.isNew = false
        withAnimation(Theme.quickSpring) {
            host.rootView = makeRootEditorView(note: target, isNew: false, store: store, preferences: preferences)
        }
    }

    func open(
        note: StickyNote,
        isNew: Bool,
        store: NoteStore,
        preferences: AppPreferences,
        on screen: NSScreen,
        onSnapToEdge: ((EdgeAnchor, NSScreen) -> Void)? = nil,
        onDismiss: @escaping () -> Void
    ) {
        let visible = screen.visibleFrame
        let size = Layout.editorSize
        let origin = CGPoint(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.midY - size.height / 2 + 16).rounded()
        )
        let frame = CGRect(origin: origin, size: size)

        if isOpen {
            close(restoreFocus: false, callDismiss: false)
        }
        undoToast.hide(immediately: true)
        overlayState.dismissAll()
        if isNew { store.beginDraft(id: note.id) }

        if previousApp == nil {
            let front = NSWorkspace.shared.frontmostApplication
            if front?.bundleIdentifier != Bundle.main.bundleIdentifier {
                previousApp = front
            }
        }

        let panel = PanelFactory.make(frame: frame, keyable: true)
        panel.hasShadow = false
        panel.level = .statusBar
        panel.isMovableByWindowBackground = false

        let root = makeRootEditorView(note: note, isNew: isNew, store: store, preferences: preferences)
        let host = FirstMouseHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.alphaValue = 0

        self.panel = panel
        self.host = host
        self.noteID = note.id
        self.isNew = isNew
        self.store = store
        self.preferences = preferences
        self.onSnapToEdge = onSnapToEdge
        self.onDismiss = onDismiss
        self.screen = screen

        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeKey()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self, weak panel] in
            guard let self, let panel, self.isOpen else { return }
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKey()
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    func consumeEscapeIfNeeded() -> Bool {
        guard overlayState.hasOpenOverlay else { return false }
        withAnimation(Theme.quickSpring) {
            overlayState.dismissAll()
        }
        return true
    }

    func focus() {
        guard let panel else { return }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeKey()
    }

    func close(restoreFocus: Bool = true, callDismiss: Bool = true) {
        guard let panel, let noteID else { return }
        if isNew {
            store?.finishDraft(id: noteID)
        } else {
            store?.saveNow()
        }

        let dismiss = onDismiss
        let appToRestore = previousApp
        tearDownPanel(panel)

        if callDismiss { dismiss?() }

        if restoreFocus,
           let appToRestore,
           appToRestore.bundleIdentifier != Bundle.main.bundleIdentifier {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                appToRestore.activate(options: [])
            }
        }
    }

    private func deleteCurrentNote(preferences: AppPreferences) {
        guard let panel, let noteID, let store else { return }
        guard let note = store.note(with: noteID) else {
            close(restoreFocus: false, callDismiss: true)
            return
        }
        if isNew, note.isEmpty {
            close(restoreFocus: false)
            return
        }

        let targetScreen = panel.screen ?? screen ?? NSScreen.main
        let dismiss = onDismiss
        tearDownPanel(panel)
        undoToast.delete(
            note,
            from: store,
            palette: ShanshuiPalette.current(for: preferences),
            fontMode: preferences.typographyMode,
            on: targetScreen
        )
        dismiss?()
    }

    private func tearDownPanel(_ panel: NSPanel) {
        self.panel = nil
        self.host = nil
        self.noteID = nil
        self.store = nil
        self.preferences = nil
        self.onSnapToEdge = nil
        self.onDismiss = nil
        self.previousApp = nil
        self.screen = nil
        panel.ignoresMouseEvents = true
        panel.orderOut(nil)
    }

    private func clampPanelToScreen() {
        guard let panel, let targetScreen = panel.screen ?? screen ?? NSScreen.main else { return }
        let full = targetScreen.frame
        let paperFrame = panel.frame.insetBy(dx: 34, dy: 34)
        let snapThreshold: CGFloat = 14

        // Pushing the note paper up against any physical screen edge docks & retracts it into that edge!
        var snappedSide: EdgeSide?
        if paperFrame.minX <= full.minX + snapThreshold {
            snappedSide = .left
        } else if paperFrame.maxX >= full.maxX - snapThreshold {
            snappedSide = .right
        } else if paperFrame.maxY >= full.maxY - snapThreshold {
            snappedSide = .top
        } else if paperFrame.minY <= full.minY + snapThreshold {
            snappedSide = .bottom
        }

        if let side = snappedSide {
            let fraction: CGFloat = side.isVertical
                ? EdgeGeometry.clamp((paperFrame.midY - full.minY) / max(1, full.height), lower: 0.08, upper: 0.92)
                : EdgeGeometry.clamp((paperFrame.midX - full.minX) / max(1, full.width), lower: 0.08, upper: 0.92)
            let displayKey = NSDeviceDescriptionKey("NSScreenNumber")
            let did = (targetScreen.deviceDescription[displayKey] as? NSNumber)?.uint32Value
            let callback = onSnapToEdge
            close(restoreFocus: true, callDismiss: true)
            callback?(EdgeAnchor(edge: side, fraction: fraction, displayID: did), targetScreen)
            return
        }

        let visible = targetScreen.visibleFrame
        var frame = panel.frame
        let margin: CGFloat = 10
        frame.origin.x = min(max(frame.origin.x, visible.minX + margin), visible.maxX - frame.width - margin)
        frame.origin.y = min(max(frame.origin.y, visible.minY + margin), visible.maxY - frame.height - margin)
        if frame.origin != panel.frame.origin {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(frame, display: true)
            }
        }
    }
}
