import AppKit
import FuJianCore
import SwiftUI

struct NoteCardDragSurface: NSViewRepresentable {
    let noteID: UUID
    var quickCompleteEnabled: Bool = true
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let image: (Bool) -> NSImage?
    let onOpen: () -> Void
    let onDragBegan: () -> Void
    let onDragMoved: (CGPoint) -> CardDropTarget
    let onDragEnded: (CGPoint, Bool) -> Void

    func makeNSView(context: Context) -> NoteCardDragView {
        let view = NoteCardDragView()
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: NoteCardDragView, context: Context) {
        view.noteID = noteID
        view.quickCompleteEnabled = quickCompleteEnabled
        view.palette = palette
        view.fontMode = fontMode
        view.image = image
        view.onOpen = onOpen
        view.onDragBegan = onDragBegan
        view.onDragMoved = onDragMoved
        view.onDragEnded = onDragEnded
    }
}

final class NoteCardDragView: NSView, NSDraggingSource {
    var noteID = UUID()
    var quickCompleteEnabled = true
    var palette: ShanshuiPalette = .xishan
    var fontMode: TypographyMode = .songTitlePingBody
    var image: (Bool) -> NSImage? = { _ in nil }
    var onOpen: () -> Void = {}
    var onDragBegan: () -> Void = {}
    var onDragMoved: (CGPoint) -> CardDropTarget = { _ in .none }
    var onDragEnded: (CGPoint, Bool) -> Void = { _, _ in }

    private var mouseDownPoint: CGPoint?
    private var dragging = false
    private var dragItem: NSDraggingItem?
    private var isArmed = false
    private var grabOffset = CGPoint.zero
    private var renderedImages: [Bool: NSImage] = [:]
    private var hintPanel: NSPanel?
    private var hintHost: NSHostingView<CardDropHint>?
    private var hintTarget: CardDropTarget?
    private var hintSize = CGSize.zero
    private var cachedScreen: NSScreen?

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Pass clicks in the top-right quick-complete button area directly through
    /// to SwiftUI's native `Button` so 1-click completion never triggers drag or open.
    static func isInsideQuickCompleteZone(_ localPoint: CGPoint, in bounds: CGRect) -> Bool {
        guard bounds.width > 0, bounds.height > 0 else { return false }
        let zoneWidth: CGFloat = 80
        let zoneHeight: CGFloat = 36
        return localPoint.x >= bounds.maxX - zoneWidth && localPoint.y <= bounds.minY + zoneHeight
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        guard bounds.contains(local) else { return nil }
        if quickCompleteEnabled, Self.isInsideQuickCompleteZone(local, in: bounds) {
            return nil
        }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        mouseDownPoint = event.locationInWindow
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard !dragging,
              let start = mouseDownPoint,
              hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) >= 6,
              let image = renderedImage(armed: false) else { return }
        dragging = true
        cachedScreen = nil
        hintPanel = makeHintPanel()
        let item = NSPasteboardItem()
        item.setString(noteID.uuidString, forType: NSPasteboard.PasteboardType("com.songtg.fujian.card"))
        let dragItem = NSDraggingItem(pasteboardWriter: item)
        dragItem.setDraggingFrame(bounds, contents: image)
        self.dragItem = dragItem
        let session = beginDraggingSession(with: [dragItem], event: event, source: self)
        session.animatesToStartingPositionsOnCancelOrFail = false
    }

    override func mouseUp(with event: NSEvent) {
        defer { mouseDownPoint = nil }
        guard !dragging,
              mouseDownPoint != nil,
              bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        onOpen()
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .delete
    }

    func draggingSession(_ session: NSDraggingSession, willBeginAt screenPoint: NSPoint) {
        grabOffset = pointerOffset(at: screenPoint)
        onDragBegan()
    }

    func draggingSession(_ session: NSDraggingSession, movedTo screenPoint: NSPoint) {
        let target = onDragMoved(screenPoint)
        let armed = target == .delete
        if armed != isArmed {
            isArmed = armed
            if let image = renderedImage(armed: armed) {
                dragItem?.setDraggingFrame(bounds, contents: image)
            }
        }
        if target == .none {
            hideHint()
        } else {
            updateHint(for: target, at: screenPoint)
        }
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        mouseDownPoint = nil
        dragging = false
        dragItem = nil
        isArmed = false
        grabOffset = .zero
        renderedImages.removeAll()
        teardownHint()
        let cancelled = NSEvent.pressedMouseButtons & 1 != 0
            || (NSApp.currentEvent?.type == .keyDown && NSApp.currentEvent?.keyCode == 53)
        onDragEnded(screenPoint, cancelled)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil { teardownHint() }
    }

    private func renderedImage(armed: Bool) -> NSImage? {
        if let cached = renderedImages[armed] { return cached }
        guard let img = image(armed) else { return nil }
        renderedImages[armed] = img
        return img
    }

    private func pointerOffset(at screenPoint: CGPoint) -> CGPoint {
        guard let window else {
            return CGPoint(x: bounds.midX, y: bounds.height / 2)
        }
        let winPt = window.convertPoint(fromScreen: screenPoint)
        return CGPoint(x: max(0, min(bounds.width, winPt.x - frame.minX)),
                       y: max(0, min(bounds.height, bounds.height / 2)))
    }

    private func cardFrame(at screenPoint: CGPoint) -> CGRect {
        CGRect(
            x: screenPoint.x - grabOffset.x,
            y: screenPoint.y - grabOffset.y,
            width: bounds.width,
            height: bounds.height
        )
    }

    private func updateHint(for target: CardDropTarget, at screenPoint: CGPoint) {
        guard let panel = hintPanel, let host = hintHost, let screen = screen(at: screenPoint) else { return }
        if target != hintTarget {
            hintTarget = target
            host.rootView = CardDropHint(target: target, palette: palette, fontMode: fontMode)
            hintSize = host.fittingSize
            panel.setContentSize(hintSize)
        }
        let frame = CardDropHintLayout.placement(
            cardFrame: cardFrame(at: screenPoint),
            hintSize: hintSize,
            screenFrame: screen.visibleFrame
        )
        if panel.frame.origin != frame.origin {
            panel.setFrameOrigin(frame.origin)
        }
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    private func hideHint() {
        guard let panel = hintPanel, panel.isVisible else { return }
        panel.orderOut(nil)
    }

    private func teardownHint() {
        hintPanel?.orderOut(nil)
        hintPanel = nil
        hintHost = nil
        hintTarget = nil
        hintSize = .zero
    }

    private func screen(at point: CGPoint) -> NSScreen? {
        if let cachedScreen, cachedScreen.frame.contains(point) { return cachedScreen }
        let screens = NSScreen.screens
        guard let idx = EdgeGeometry.screenIndex(for: point, among: screens.map(\.frame)) else { return nil }
        cachedScreen = screens[idx]
        return screens[idx]
    }

    private func makeHintPanel() -> NSPanel {
        let host = NSHostingView(rootView: CardDropHint(target: .delete, palette: palette, fontMode: fontMode))
        let size = host.fittingSize
        let panel = PanelFactory.make(frame: NSRect(origin: .zero, size: size), keyable: false)
        panel.level = .screenSaver
        panel.ignoresMouseEvents = true
        panel.contentView = host
        hintHost = host
        hintSize = size
        return panel
    }
}
