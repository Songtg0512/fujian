import AppKit
import FuJianCore
import SwiftUI

private final class MovableVisualEffectView: NSVisualEffectView {
    override var mouseDownCanMoveWindow: Bool { true }
}

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var isDark: Bool = false

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = MovableVisualEffectView()
        apply(to: view)
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        apply(to: nsView)
    }

    private func apply(to view: NSVisualEffectView) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = false
        view.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }
}

/// Multi-layered Shanshui ink-wash mountain backdrop with blank mist belt, solitary skiff, and distant wild geese.
struct ShanshuiMountainBackdrop: View {
    let inkColor: Color
    let density: ShanshuiMountainDensity

    private var multiplier: Double {
        switch density {
        case .plain: return 0
        case .mist: return 0.78
        case .layered: return 1.35
        }
    }

    var body: some View {
        if density == .plain {
            EmptyView()
        } else {
            Canvas { context, size in
                guard size.width > 10, size.height > 10 else { return }
                let w = size.width
                let h = size.height
                let bandTop = max(0, h - min(h * 0.56, 220))
                let bandH = h - bandTop

                // 1. Distant misty peaks (远岫清墨)
                var farPath = Path()
                farPath.move(to: CGPoint(x: 0, y: h))
                farPath.addLine(to: CGPoint(x: 0, y: bandTop + bandH * 0.44))
                farPath.addQuadCurve(
                    to: CGPoint(x: w * 0.28, y: bandTop + bandH * 0.34),
                    control: CGPoint(x: w * 0.14, y: bandTop + bandH * 0.06)
                )
                farPath.addQuadCurve(
                    to: CGPoint(x: w * 0.62, y: bandTop + bandH * 0.28),
                    control: CGPoint(x: w * 0.45, y: bandTop + bandH * 0.52)
                )
                farPath.addQuadCurve(
                    to: CGPoint(x: w, y: bandTop + bandH * 0.18),
                    control: CGPoint(x: w * 0.82, y: bandTop + bandH * 0.02)
                )
                farPath.addLine(to: CGPoint(x: w, y: h))
                farPath.closeSubpath()

                context.fill(
                    farPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            inkColor.opacity(0.055 * multiplier),
                            inkColor.opacity(0.006 * multiplier)
                        ]),
                        startPoint: CGPoint(x: w * 0.5, y: bandTop),
                        endPoint: CGPoint(x: w * 0.5, y: h)
                    )
                )

                // 2. Midground layered ridge leaving blank cloud mist (中山云带留白)
                var midPath = Path()
                midPath.move(to: CGPoint(x: 0, y: h))
                midPath.addLine(to: CGPoint(x: 0, y: bandTop + bandH * 0.64))
                midPath.addCurve(
                    to: CGPoint(x: w * 0.44, y: bandTop + bandH * 0.58),
                    control1: CGPoint(x: w * 0.16, y: bandTop + bandH * 0.32),
                    control2: CGPoint(x: w * 0.30, y: bandTop + bandH * 0.76)
                )
                midPath.addCurve(
                    to: CGPoint(x: w, y: bandTop + bandH * 0.46),
                    control1: CGPoint(x: w * 0.62, y: bandTop + bandH * 0.34),
                    control2: CGPoint(x: w * 0.82, y: bandTop + bandH * 0.60)
                )
                midPath.addLine(to: CGPoint(x: w, y: h))
                midPath.closeSubpath()

                context.fill(
                    midPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            inkColor.opacity(0.088 * multiplier),
                            inkColor.opacity(0.012 * multiplier)
                        ]),
                        startPoint: CGPoint(x: w * 0.5, y: bandTop + bandH * 0.32),
                        endPoint: CGPoint(x: w * 0.5, y: h)
                    )
                )

                // 3. Foreground ink shoal (近岸宿墨)
                var nearPath = Path()
                nearPath.move(to: CGPoint(x: 0, y: h))
                nearPath.addLine(to: CGPoint(x: 0, y: bandTop + bandH * 0.80))
                nearPath.addQuadCurve(
                    to: CGPoint(x: w * 0.48, y: bandTop + bandH * 0.82),
                    control: CGPoint(x: w * 0.22, y: bandTop + bandH * 0.66)
                )
                nearPath.addQuadCurve(
                    to: CGPoint(x: w, y: bandTop + bandH * 0.72),
                    control: CGPoint(x: w * 0.76, y: bandTop + bandH * 0.92)
                )
                nearPath.addLine(to: CGPoint(x: w, y: h))
                nearPath.closeSubpath()

                context.fill(
                    nearPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            inkColor.opacity(0.125 * multiplier),
                            inkColor.opacity(0.025 * multiplier)
                        ]),
                        startPoint: CGPoint(x: w * 0.5, y: bandTop + bandH * 0.66),
                        endPoint: CGPoint(x: w * 0.5, y: h)
                    )
                )

                // 4. Solitary skiff & wild geese (寒江扁舟 + 远鸿两三点) when panel is wide enough
                if w >= 320 {
                    let detailOpacity = min(0.28, 0.16 * multiplier)
                    var boat = Path()
                    let bx = w * 0.80
                    let by = bandTop + bandH * 0.79
                    boat.move(to: CGPoint(x: bx - 16, y: by))
                    boat.addQuadCurve(
                        to: CGPoint(x: bx + 16, y: by - 1),
                        control: CGPoint(x: bx, y: by + 5)
                    )
                    context.stroke(boat, with: .color(inkColor.opacity(detailOpacity)), lineWidth: 1.3)

                    var canopy = Path()
                    canopy.addRoundedRect(
                        in: CGRect(x: bx - 4, y: by - 4.5, width: 9, height: 4.5),
                        cornerSize: CGSize(width: 3, height: 3)
                    )
                    context.fill(canopy, with: .color(inkColor.opacity(detailOpacity)))

                    for (gx, gy, span): (CGFloat, CGFloat, CGFloat) in [
                        (w * 0.67, bandTop + bandH * 0.16, 7),
                        (w * 0.70, bandTop + bandH * 0.11, 5.5)
                    ] {
                        var bird = Path()
                        bird.move(to: CGPoint(x: gx - span, y: gy + 2))
                        bird.addQuadCurve(to: CGPoint(x: gx, y: gy), control: CGPoint(x: gx - span * 0.5, y: gy - 2))
                        bird.addQuadCurve(to: CGPoint(x: gx + span, y: gy + 2), control: CGPoint(x: gx + span * 0.5, y: gy - 2))
                        context.stroke(bird, with: .color(inkColor.opacity(detailOpacity)), lineWidth: 0.95)
                    }
                }
            }
            .allowsHitTesting(false)
        }
    }
}

/// Song-dynasty bookbinding Wusilan double-line corner ornaments (宋版书乌丝栏双线书角).
struct WusilanCornerOverlay: View {
    let color: Color
    var inset: CGFloat = 7
    var arm: CGFloat = 15

    var body: some View {
        Canvas { context, size in
            guard size.width > 40, size.height > 40 else { return }
            let corners: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
                (inset, inset, 1, 1),
                (size.width - inset, inset, -1, 1),
                (inset, size.height - inset, 1, -1),
                (size.width - inset, size.height - inset, -1, -1)
            ]
            for (ox, oy, dx, dy) in corners {
                var outer = Path()
                outer.move(to: CGPoint(x: ox, y: oy + dy * arm))
                outer.addLine(to: CGPoint(x: ox, y: oy))
                outer.addLine(to: CGPoint(x: ox + dx * arm, y: oy))
                context.stroke(outer, with: .color(color.opacity(0.45)), lineWidth: 0.9)

                let innerX = ox + dx * 3.2
                let innerY = oy + dy * 3.2
                let innerArm = max(4, arm - 4)
                var inner = Path()
                inner.move(to: CGPoint(x: innerX, y: innerY + dy * innerArm))
                inner.addLine(to: CGPoint(x: innerX, y: innerY))
                inner.addLine(to: CGPoint(x: innerX + dx * innerArm, y: innerY))
                context.stroke(inner, with: .color(color.opacity(0.32)), lineWidth: 0.75)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Calligraphic tapered ink brushstroke along the top edge of each Xuan paper card.
struct InkBrushTopBar: View {
    let startColor: Color
    let midColor: Color
    var height: CGFloat = 3.5

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: startColor, location: 0.0),
                .init(color: midColor, location: 0.58),
                .init(color: midColor.opacity(0.0), location: 1.0)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(height: height)
        .allowsHitTesting(false)
    }
}

/// Traditional Xiling Cinnabar Seal Stamp (白文名章 / 朱文闲章).
struct XilingSealStamp: View {
    enum Variant {
        case whiteCut // 白文阳刻（实底红印白字，如「浮笺」）
        case redCut   // 朱文阴刻（红框红字闲章，如「已毕」「逾时」「放开即删」）
    }

    let text: String
    var variant: Variant = .redCut
    var fontSize: CGFloat = 10.5
    var rotation: Double = -5
    var sealColor: Color = ShanshuiPalette.xishan.sealRed

    var body: some View {
        Group {
            if variant == .whiteCut {
                Text(text)
                    .font(FuJianTypography.sealFont(fontSize))
                    .tracking(1.0)
                    .foregroundStyle(Color(hex: 0xF7F6F1))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(sealColor)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 1.8, style: .continuous)
                            .strokeBorder(Color(hex: 0xF7F6F1, opacity: 0.55), lineWidth: 0.7)
                            .padding(1.6)
                    )
            } else {
                Text(text)
                    .font(FuJianTypography.sealFont(fontSize))
                    .tracking(1.8)
                    .foregroundStyle(sealColor)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(sealColor.opacity(0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .strokeBorder(sealColor.opacity(0.86), lineWidth: 1.35)
                    )
                    .rotationEffect(.degrees(rotation))
            }
        }
        .allowsHitTesting(false)
    }
}

/// Unified frosted raw-Xuan container with Shanshui mountain wash and Wusilan corners.
struct ShanshuiFrostedContainer<Content: View>: View {
    let palette: ShanshuiPalette
    let density: ShanshuiMountainDensity
    var cornerRadius: CGFloat = 14
    var showCorners: Bool = true
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            VisualEffectView(
                material: palette.isDark ? .hudWindow : .popover,
                blendingMode: .behindWindow,
                isDark: palette.isDark
            )
            palette.boardBackground
            ShanshuiMountainBackdrop(inkColor: palette.mountainInk, density: density)
            if showCorners {
                WusilanCornerOverlay(color: palette.inkDan)
            }
            content()
        }
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(palette.boardBorder, lineWidth: 1)
        )
        .overlay(
            shape.inset(by: 3)
                .strokeBorder(palette.wusilanLine, lineWidth: 0.75)
                .allowsHitTesting(false)
        )
    }
}

/// AppKit-backed drag region that initiates smooth native OS window dragging (`performDrag(with:)`).
struct NativeWindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NativeDragNSView {
        NativeDragNSView()
    }

    func updateNSView(_ nsView: NativeDragNSView, context: Context) {}
}

final class NativeDragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

/// Three mineral-toned macOS window control buttons (关闭 / 最小化 / 居中归位) embedded harmoniously inside Xuan-paper views.
struct InPageWindowControls: View {
    let onClose: () -> Void
    let onMinimize: () -> Void
    let onRecenter: () -> Void

    @State private var isGroupHovered = false

    var body: some View {
        HStack(spacing: 8) {
            circleButton(
                fill: Color(hex: 0xD44C3A),
                border: Color(hex: 0xAD3627),
                symbol: "xmark",
                symbolSize: 7.2,
                help: "关闭偏好规制（⌘W）",
                action: onClose
            )

            circleButton(
                fill: Color(hex: 0xD99E36),
                border: Color(hex: 0xB37E20),
                symbol: "minus",
                symbolSize: 7.5,
                help: "最小化窗口（⌘M）",
                action: onMinimize
            )

            circleButton(
                fill: Color(hex: 0x4E946D),
                border: Color(hex: 0x397553),
                symbol: "arrow.up.left.and.arrow.down.right",
                symbolSize: 6.6,
                help: "窗口回归屏幕正中",
                action: onRecenter
            )
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onHover { isGroupHovered = $0 }
    }

    private func circleButton(
        fill: Color,
        border: Color,
        symbol: String,
        symbolSize: CGFloat,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(fill)
                    .overlay(
                        Circle().strokeBorder(border.opacity(0.75), lineWidth: 0.7)
                    )

                if isGroupHovered {
                    Image(systemName: symbol)
                        .font(.system(size: symbolSize, weight: .black))
                        .foregroundStyle(Color.black.opacity(0.68))
                }
            }
            .frame(width: 12.5, height: 12.5)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}
