import AppKit
import Combine
import FuJianCore
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var themeSub: AnyCancellable?

    var isOpen: Bool { window?.isVisible == true }

    func show(
        store: NoteStore,
        preferences: AppPreferences,
        updateManager: UpdateManager,
        onResetPosition: @escaping () -> Void,
        onRevealStorage: @escaping () -> Void,
        onPreviewPeekStyle: @escaping () -> Void = {},
        onPreviewDueAlert: @escaping () -> Void = {},
        onCheckUpdates: @escaping () -> Void = {}
    ) {
        if let existing = window {
            if existing.isMiniaturized {
                existing.deminiaturize(nil)
            }
            syncWindowAppearance(existing, themeMode: preferences.themeMode)
            hideSystemTrafficLights(existing)
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let size = Layout.settingsSize
        let rect = centeredRect(for: size)

        let win = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.title = "浮笺 · 偏好规制"
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = true
        win.isReleasedWhenClosed = false
        win.delegate = self
        syncWindowAppearance(win, themeMode: preferences.themeMode)
        hideSystemTrafficLights(win)

        themeSub = preferences.$themeMode
            .receive(on: RunLoop.main)
            .sink { [weak self, weak win] newMode in
                guard let self, let win else { return }
                self.syncWindowAppearance(win, themeMode: newMode)
                self.hideSystemTrafficLights(win)
            }

        let view = SettingsView(
            store: store,
            preferences: preferences,
            updateManager: updateManager,
            onResetPosition: onResetPosition,
            onRevealStorage: onRevealStorage,
            onPreviewPeekStyle: onPreviewPeekStyle,
            onPreviewDueAlert: onPreviewDueAlert,
            onCheckUpdates: onCheckUpdates,
            onCloseWindow: { [weak self] in self?.close() },
            onMinimizeWindow: { [weak self] in self?.minimize() },
            onRecenterWindow: { [weak self] in self?.recenter() }
        )
        let hosting = FirstMouseHostingView(rootView: view)
        hosting.sizingOptions = []
        hosting.safeAreaRegions = []
        hosting.frame = NSRect(origin: .zero, size: size)
        win.contentView = hosting
        win.setContentSize(size)
        win.setFrame(rect, display: true)
        hideSystemTrafficLights(win)

        self.window = win

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    private func centeredRect(for size: CGSize) -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        return NSRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.midY - size.height / 2).rounded(),
            width: size.width,
            height: size.height
        )
    }

    private func hideSystemTrafficLights(_ win: NSWindow) {
        win.standardWindowButton(.closeButton)?.isHidden = true
        win.standardWindowButton(.miniaturizeButton)?.isHidden = true
        win.standardWindowButton(.zoomButton)?.isHidden = true
    }

    private func syncWindowAppearance(_ win: NSWindow, themeMode: ShanshuiThemeMode) {
        let palette = ShanshuiPalette.current(for: themeMode)
        win.appearance = NSAppearance(named: palette.isDark ? .darkAqua : .aqua)
    }

    func minimize() {
        window?.miniaturize(nil)
    }

    func recenter() {
        guard let window else { return }
        let target = centeredRect(for: Layout.settingsSize)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
            window.animator().setFrame(target, display: true)
        }
    }

    func close() {
        themeSub?.cancel()
        themeSub = nil
        window?.close()
    }

    func windowWillClose(_ notification: Notification) {
        themeSub?.cancel()
        themeSub = nil
        window = nil
    }
}
