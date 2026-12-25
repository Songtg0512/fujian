import AppKit
import SwiftUI

/// Non-intercepting AppKit tracking layer that sets `NSCursor.pointingHand` (or `.arrow`)
/// reliably inside non-activating panels and overlays without swallowing SwiftUI clicks.
private struct AppKitCursorOverlay: NSViewRepresentable {
    let kind: Kind

    enum Kind {
        case pointingHand
        case arrow
    }

    func makeNSView(context: Context) -> CursorTrackingNSView {
        let view = CursorTrackingNSView()
        view.kind = kind
        return view
    }

    func updateNSView(_ nsView: CursorTrackingNSView, context: Context) {
        if nsView.kind != kind {
            nsView.kind = kind
            nsView.window?.invalidateCursorRects(for: nsView)
        }
    }

    final class CursorTrackingNSView: NSView {
        var kind: Kind = .pointingHand
        private var trackingRef: NSTrackingArea?

        private var resolvedCursor: NSCursor {
            switch kind {
            case .pointingHand: return .pointingHand
            case .arrow: return .arrow
            }
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let trackingRef {
                removeTrackingArea(trackingRef)
            }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.cursorUpdate, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            trackingRef = area
        }

        override func resetCursorRects() {
            super.resetCursorRects()
            addCursorRect(bounds, cursor: resolvedCursor)
        }

        override func cursorUpdate(with event: NSEvent) {
            resolvedCursor.set()
        }

        override func mouseEntered(with event: NSEvent) {
            resolvedCursor.set()
        }

        override func mouseExited(with event: NSEvent) {
            if kind == .pointingHand {
                NSCursor.arrow.set()
            }
        }
    }
}

extension View {
    /// Displays the macOS pointing-hand cursor ("小手") when hovering over an interactive control.
    func pointingHandCursor() -> some View {
        overlay(AppKitCursorOverlay(kind: .pointingHand))
    }

    /// Shields an overlay container from inheriting any underlying `NSTextView` I-Beam cursor.
    func arrowCursorSurface() -> some View {
        background(AppKitCursorOverlay(kind: .arrow))
    }
}
