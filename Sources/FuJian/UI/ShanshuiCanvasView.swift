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

/// Kawaii Pastel Notebook backdrop: creamy dot-grid paper + fluffy clouds + 4-point sparkles + cute cat-paw print.
struct KawaiiNotebookBackdrop: View {
    var dotOpacity: Double = 0.34
    var showCloudsAndPaw: Bool = true

    var body: some View {
        Canvas { context, size in
            guard size.width > 16, size.height > 16 else { return }
            let w = size.width
            let h = size.height

            // 1. Creamy notebook dot-grid matrix
            let step: CGFloat = 16
            let dotColor = Color(hex: 0xF0C2D1, opacity: dotOpacity)
            var y: CGFloat = 12
            while y < h - 6 {
                var x: CGFloat = 12
                while x < w - 6 {
                    let rect = CGRect(x: x - 1.0, y: y - 1.0, width: 2.0, height: 2.0)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                    x += step
                }
                y += step
            }

            guard showCloudsAndPaw else { return }

            // 2. Fluffy pastel pink & sky-blue corner clouds
            var cloud = Path()
            let cx = w - 64
            let cy = h - 8
            cloud.move(to: CGPoint(x: cx - 54, y: cy))
            cloud.addCurve(
                to: CGPoint(x: cx - 22, y: cy - 22),
                control1: CGPoint(x: cx - 54, y: cy - 16),
                control2: CGPoint(x: cx - 36, y: cy - 25)
            )
            cloud.addCurve(
                to: CGPoint(x: cx + 22, y: cy - 24),
                control1: CGPoint(x: cx - 12, y: cy - 42),
                control2: CGPoint(x: cx + 14, y: cy - 40)
            )
            cloud.addCurve(
                to: CGPoint(x: cx + 56, y: cy),
                control1: CGPoint(x: cx + 38, y: cy - 26),
                control2: CGPoint(x: cx + 56, y: cy - 14)
            )
            cloud.closeSubpath()
            context.fill(cloud, with: .color(Color(hex: 0xFFE3EC, opacity: 0.65)))

            // 3. Cute 4-point anime sparkle stars
            for (sx, sy, r, col): (CGFloat, CGFloat, CGFloat, UInt32) in [
                (w - 34, max(24, h - 54), 6.5, 0xFFD166),
                (w - 86, max(22, h - 42), 5.0, 0x72C3F2),
                (max(28, w * 0.14), h - 26, 4.5, 0xFF8FA3)
            ] {
                var star = Path()
                star.move(to: CGPoint(x: sx, y: sy - r))
                star.addQuadCurve(to: CGPoint(x: sx + r, y: sy), control: CGPoint(x: sx + r * 0.22, y: sy - r * 0.22))
                star.addQuadCurve(to: CGPoint(x: sx, y: sy + r), control: CGPoint(x: sx + r * 0.22, y: sy + r * 0.22))
                star.addQuadCurve(to: CGPoint(x: sx - r, y: sy), control: CGPoint(x: sx - r * 0.22, y: sy + r * 0.22))
                star.addQuadCurve(to: CGPoint(x: sx, y: sy - r), control: CGPoint(x: sx - r * 0.22, y: sy - r * 0.22))
                star.closeSubpath()
                context.fill(star, with: .color(Color(hex: col, opacity: 0.72)))
            }

            // 4. Subtle cat-paw watermark when wide enough
            if w >= 240 {
                let px = w - 50
                let py = max(34, h - 24)
                let pawColor = Color(hex: 0xFF9EB5, opacity: 0.36)
                context.fill(Path(ellipseIn: CGRect(x: px - 6.5, y: py - 4.5, width: 13, height: 10)), with: .color(pawColor))
                for (ox, oy): (CGFloat, CGFloat) in [(-7.5, -7.5), (-2.5, -10.5), (3.0, -10.2), (7.6, -7.0)] {
                    context.fill(Path(ellipseIn: CGRect(x: px + ox - 2.3, y: py + oy - 2.6, width: 4.6, height: 5.2)), with: .color(pawColor))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Pop Manga Halftone backdrop: corner comic screentone dots + subtle action speed-lines.
struct MangaHalftoneBackdrop: View {
    var accentColor: Color = Color(hex: 0xFF2E54)
    var showSpeedLines: Bool = true

    var body: some View {
        Canvas { context, size in
            guard size.width > 20, size.height > 20 else { return }
            let w = size.width
            let h = size.height

            // 1. Bottom-right diagonal comic screentone halftone dot gradient
            let step: CGFloat = 8.5
            let zoneW = min(156, w * 0.52)
            let zoneH = min(116, h * 0.56)
            var y = h - zoneH
            while y < h - 3 {
                var x = w - zoneW
                while x < w - 3 {
                    let nx = (x - (w - zoneW)) / max(1, zoneW)
                    let ny = (y - (h - zoneH)) / max(1, zoneH)
                    let strength = (nx * 0.55 + ny * 0.65) - 0.35
                    if strength > 0.05 {
                        let r = min(2.3, 0.8 + strength * 1.9)
                        let dot = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                        context.fill(Path(ellipseIn: dot), with: .color(accentColor.opacity(0.17)))
                    }
                    x += step
                }
                y += step
            }

            // 2. Crisp manga corner speed-lines
            if showSpeedLines, w >= 240 {
                let lineTone = Color.black.opacity(0.065)
                for idx in 0..<4 {
                    let offset = CGFloat(idx) * 11
                    var slash = Path()
                    slash.move(to: CGPoint(x: w - 18 - offset * 1.6, y: 0))
                    slash.addLine(to: CGPoint(x: w, y: 14 + offset * 1.2))
                    context.stroke(slash, with: .color(lineTone), lineWidth: idx == 1 ? 1.5 : 0.9)
                }
            }
        }
        .allowsHitTesting(false)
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

/// Top accent bar adapting across Shanshui (ink brushstroke), Kawaii (candy washi stripe), and Manga (comic header strip).
struct InkBrushTopBar: View {
    let startColor: Color
    let midColor: Color
    var height: CGFloat = 3.5
    var palette: ShanshuiPalette? = nil

    var body: some View {
        if let palette, palette.isManga {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    startColor
                    Color(hex: 0xFFE600)
                        .frame(width: 44)
                }
                .frame(height: max(4.5, height + 1))
                Rectangle()
                    .fill(Color(hex: 0x111111))
                    .frame(height: 1.6)
            }
            .allowsHitTesting(false)
        } else if let palette, palette.isKawaii {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(midColor.opacity(0.35)))
                let stripeW: CGFloat = 10
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    var stripe = Path()
                    stripe.move(to: CGPoint(x: x, y: size.height))
                    stripe.addLine(to: CGPoint(x: x + stripeW * 0.55, y: size.height))
                    stripe.addLine(to: CGPoint(x: x + size.height + stripeW * 0.55, y: 0))
                    stripe.addLine(to: CGPoint(x: x + size.height, y: 0))
                    stripe.closeSubpath()
                    context.fill(stripe, with: .color(startColor.opacity(0.75)))
                    x += stripeW * 1.35
                }
            }
            .frame(height: max(5.0, height + 1.5))
            .allowsHitTesting(false)
        } else {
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
}

/// Multi-world Brand / Status Stamp: Xiling Cinnabar Seal in Shanshui, Pastel Sticker Pill in Kawaii, Pop Comic Badge in Manga.
struct XilingSealStamp: View {
    enum Variant {
        case whiteCut // 实底主章（如「浮笺」）
        case redCut   // 镂空副章（如「已毕」「已搞定」「★ K.O.!」）
    }

    let text: String
    var variant: Variant = .redCut
    var fontSize: CGFloat = 10.5
    var rotation: Double = -5
    var sealColor: Color = ShanshuiPalette.xishan.sealRed
    var palette: ShanshuiPalette? = nil

    var body: some View {
        if let palette, palette.isKawaii {
            kawaiiBadge
                .allowsHitTesting(false)
        } else if let palette, palette.isManga {
            mangaBadge
                .allowsHitTesting(false)
        } else {
            shanshuiSeal
                .allowsHitTesting(false)
        }
    }

    private var kawaiiBadge: some View {
        Group {
            if variant == .whiteCut {
                HStack(spacing: 3) {
                    Text("✿")
                        .font(.system(size: fontSize * 0.85, weight: .heavy, design: .rounded))
                    Text(text)
                        .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(sealColor))
                .overlay(Capsule().strokeBorder(Color.white, lineWidth: 1.6))
                .shadow(color: sealColor.opacity(0.28), radius: 4, y: 1.5)
            } else {
                HStack(spacing: 3) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: fontSize * 0.82, weight: .bold))
                    Text(text)
                        .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                }
                .foregroundStyle(sealColor)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(Color.white.opacity(0.92)))
                .overlay(Capsule().strokeBorder(sealColor, lineWidth: 1.5))
                .rotationEffect(.degrees(rotation))
            }
        }
    }

    private var mangaBadge: some View {
        let black = Color(hex: 0x111111)
        return Group {
            if variant == .whiteCut {
                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(black)
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(Color(hex: 0xFFE600))
                            .background(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .fill(black)
                                    .offset(x: 2.2, y: 2.2)
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .strokeBorder(black, lineWidth: 1.8)
                    )
                    .rotationEffect(.degrees(-2))
            } else {
                Text(text)
                    .font(.system(size: fontSize, weight: .black, design: .rounded))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(sealColor)
                            .background(
                                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                    .fill(black)
                                    .offset(x: 2.5, y: 2.5)
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .strokeBorder(black, lineWidth: 2.0)
                    )
                    .rotationEffect(.degrees(rotation))
            }
        }
    }

    private var shanshuiSeal: some View {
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
    }
}

/// Unified multi-world container:
/// - `.shanshui`: Raw Xuan frosted paper + Shanshui mountain wash + Wusilan corners
/// - `.anime (.kawaii)`: Creamy dot-grid + white die-cut sticker rim + pastel clouds/sparkles
/// - `.anime (.manga)`: Manga manuscript + halftone screentone + 2.4pt G-pen black ink frame
struct ShanshuiFrostedContainer<Content: View>: View {
    let palette: ShanshuiPalette
    let density: ShanshuiMountainDensity
    var cornerRadius: CGFloat = 14
    var showCorners: Bool = true
    @ViewBuilder let content: () -> Content

    var body: some View {
        let effectiveRadius: CGFloat = palette.isKawaii ? max(cornerRadius + 4, 18) : (palette.isManga ? max(10, cornerRadius - 2) : cornerRadius)
        let shape = RoundedRectangle(cornerRadius: effectiveRadius, style: .continuous)

        ZStack {
            VisualEffectView(
                material: palette.isDark ? .hudWindow : .popover,
                blendingMode: .behindWindow,
                isDark: palette.isDark
            )
            palette.boardBackground

            if palette.isKawaii {
                KawaiiNotebookBackdrop(
                    dotOpacity: density == .plain ? 0.16 : 0.34,
                    showCloudsAndPaw: density != .plain
                )
            } else if palette.isManga {
                MangaHalftoneBackdrop(
                    accentColor: palette.sealRed,
                    showSpeedLines: density != .plain
                )
            } else {
                ShanshuiMountainBackdrop(inkColor: palette.mountainInk, density: density)
                if showCorners {
                    WusilanCornerOverlay(color: palette.inkDan)
                }
            }

            content()
        }
        .clipShape(shape)
        .overlay {
            if palette.isKawaii {
                ZStack {
                    shape.inset(by: 1.6)
                        .strokeBorder(Color.white.opacity(0.95), lineWidth: 2.6)
                    shape.strokeBorder(palette.boardBorder, lineWidth: 1.5)
                }
                .allowsHitTesting(false)
            } else if palette.isManga {
                ZStack {
                    shape.strokeBorder(Color(hex: 0x111111), lineWidth: 2.4)
                    if showCorners {
                        shape.inset(by: 4.5)
                            .strokeBorder(Color(hex: 0x111111, opacity: 0.16), lineWidth: 1.0)
                    }
                }
                .allowsHitTesting(false)
            } else {
                ZStack {
                    shape.strokeBorder(palette.boardBorder, lineWidth: 1)
                    shape.inset(by: 3)
                        .strokeBorder(palette.wusilanLine, lineWidth: 0.75)
                }
                .allowsHitTesting(false)
            }
        }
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
