import AppKit
import FuJianCore
import SwiftUI

struct SeamView: View {
    @ObservedObject var state: SeamState

    var onTapAtPoint: (CGPoint, CGSize) -> Void
    var onRightClickAtPoint: (CGPoint, CGSize, NSEvent, NSView) -> Void
    var onHoverPointChanged: (CGPoint?, CGSize) -> String?
    var onDragBegan: () -> Void
    var onDragMoved: () -> Void
    var onDragEnded: () -> Void
    var onHoverChanged: (Bool) -> Void

    var body: some View {
        ZStack {
            Color.clear
            SeamTitleSlipsView(state: state)
                .allowsHitTesting(false)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            SeamMouseLayer(
                isDragDisabled: state.isPositionLocked,
                onTapAtPoint: onTapAtPoint,
                onRightClickAtPoint: onRightClickAtPoint,
                onHoverPointChanged: onHoverPointChanged,
                onDragBegan: onDragBegan,
                onDragMoved: onDragMoved,
                onDragEnded: onDragEnded,
                onHoverChanged: onHoverChanged
            )
        )
    }
}

private struct SeamMouseLayer: NSViewRepresentable {
    var isDragDisabled: Bool
    var onTapAtPoint: (CGPoint, CGSize) -> Void
    var onRightClickAtPoint: (CGPoint, CGSize, NSEvent, NSView) -> Void
    var onHoverPointChanged: (CGPoint?, CGSize) -> String?
    var onDragBegan: () -> Void
    var onDragMoved: () -> Void
    var onDragEnded: () -> Void
    var onHoverChanged: (Bool) -> Void

    func makeNSView(context: Context) -> SeamMouseView {
        let view = SeamMouseView()
        apply(to: view)
        return view
    }

    func updateNSView(_ nsView: SeamMouseView, context: Context) {
        apply(to: nsView)
    }

    private func apply(to view: SeamMouseView) {
        view.isDragDisabled = isDragDisabled
        view.onTapAtPoint = onTapAtPoint
        view.onRightClickAtPoint = onRightClickAtPoint
        view.onHoverPointChanged = onHoverPointChanged
        view.onDragBegan = onDragBegan
        view.onDragMoved = onDragMoved
        view.onDragEnded = onDragEnded
        view.onHoverChanged = onHoverChanged
    }
}

final class SeamMouseView: NSView {
    var isDragDisabled = false
    var onTapAtPoint: ((CGPoint, CGSize) -> Void)?
    var onRightClickAtPoint: ((CGPoint, CGSize, NSEvent, NSView) -> Void)?
    var onHoverPointChanged: ((CGPoint?, CGSize) -> String?)?
    var onDragBegan: (() -> Void)?
    var onDragMoved: (() -> Void)?
    var onDragEnded: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?

    private var initialMouse: NSPoint?
    private var initialOrigin: NSPoint?
    private var didDrag = false
    private var pushedCursor = false
    private var trackingAreaRef: NSTrackingArea?

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        let local = convert(point, from: superview)
        return bounds.contains(local) ? self : nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.acceptsMouseMovedEvents = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingAreaRef = area
    }

    override func mouseEntered(with event: NSEvent) {
        onHoverChanged?(true)
        let local = convert(event.locationInWindow, from: nil)
        toolTip = onHoverPointChanged?(local, bounds.size)
    }

    override func mouseMoved(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        let tip = onHoverPointChanged?(local, bounds.size)
        if toolTip != tip {
            toolTip = tip
        }
    }

    override func mouseExited(with event: NSEvent) {
        _ = onHoverPointChanged?(nil, bounds.size)
        toolTip = nil
        onHoverChanged?(false)
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        addCursorRect(bounds, cursor: .pointingHand)
    }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            let local = convert(event.locationInWindow, from: nil)
            onRightClickAtPoint?(local, bounds.size, event, self)
            return
        }
        initialMouse = NSEvent.mouseLocation
        initialOrigin = window?.frame.origin
        didDrag = false
    }

    override func rightMouseDown(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        onRightClickAtPoint?(local, bounds.size, event, self)
    }

    override func mouseDragged(with event: NSEvent) {
        guard !isDragDisabled,
              let initialMouse,
              let initialOrigin,
              let window else { return }
        let current = NSEvent.mouseLocation
        let deltaX = current.x - initialMouse.x
        let deltaY = current.y - initialMouse.y
        if !didDrag, hypot(deltaX, deltaY) > 5 {
            didDrag = true
            if !pushedCursor {
                NSCursor.closedHand.push()
                pushedCursor = true
            }
            onDragBegan?()
        }
        guard didDrag else { return }
        window.setFrameOrigin(NSPoint(x: initialOrigin.x + deltaX, y: initialOrigin.y + deltaY))
        onDragMoved?()
    }

    override func mouseUp(with event: NSEvent) {
        if pushedCursor {
            NSCursor.pop()
            pushedCursor = false
        }
        if didDrag {
            onDragEnded?()
        } else if initialMouse != nil {
            let local = convert(event.locationInWindow, from: nil)
            onTapAtPoint?(local, bounds.size)
        }
        initialMouse = nil
        initialOrigin = nil
        didDrag = false
    }
}
