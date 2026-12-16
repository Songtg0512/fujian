import AppKit
import FuJianCore
import SwiftUI

@MainActor
final class EdgeGlowWindow {
    private let panel: NSPanel
    private let host: NSHostingView<AnyView>
    private var visible = false

    init() {
        panel = PanelFactory.make(frame: NSRect(x: 0, y: 0, width: 10, height: 10), keyable: false)
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.alphaValue = 0

        host = NSHostingView(rootView: AnyView(EdgeGlowView(edge: .left, fraction: 0.5, accent: ShanshuiPalette.xishan.sealRed)))
        host.frame = NSRect(origin: .zero, size: panel.frame.size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
    }

    func present(in rect: CGRect, edge: EdgeSide, fraction: CGFloat, accent: Color) {
        if panel.frame != rect {
            panel.setFrame(rect, display: true)
        }
        host.rootView = AnyView(EdgeGlowView(edge: edge, fraction: fraction, accent: accent))
        host.frame = NSRect(origin: .zero, size: rect.size)

        if !visible {
            visible = true
            panel.alphaValue = 0
            panel.orderFrontRegardless()
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    func hide(immediately: Bool = false) {
        guard visible else { return }
        visible = false
        if immediately {
            panel.alphaValue = 0
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, !self.visible else { return }
                self.panel.orderOut(nil)
            }
        }
    }
}

struct EdgeGlowView: View {
    let edge: EdgeSide
    let fraction: CGFloat
    let accent: Color

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let isVertical = edge.isVertical
            let centreAlong = isVertical
                ? size.height * min(max(fraction, 0), 1)
                : size.width * min(max(fraction, 0), 1)
            let centre = isVertical
                ? CGPoint(
                    x: edge == .left ? 2 : size.width - 2,
                    y: min(max(centreAlong, 36), size.height - 36)
                )
                : CGPoint(
                    x: min(max(centreAlong, 36), size.width - 36),
                    y: edge == .top ? size.height - 2 : 2
                )

            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [accent.opacity(0), accent.opacity(0.88), accent.opacity(0)],
                        startPoint: isVertical ? .top : .leading,
                        endPoint: isVertical ? .bottom : .trailing
                    )
                )
                .frame(width: isVertical ? 3 : 160, height: isVertical ? 160 : 3)
                .position(centre)
                .shadow(color: accent.opacity(0.55), radius: 7)
        }
        .allowsHitTesting(false)
    }
}
