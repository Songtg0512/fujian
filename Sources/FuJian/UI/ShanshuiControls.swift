import FuJianCore
import SwiftUI

/// Horizontal divider rule adapting across Shanshui (Wusilan hairline), Kawaii (pastel dashed stitch), and Manga (ink rule).
struct WusilanRule: View {
    let palette: ShanshuiPalette
    var verticalPadding: CGFloat = 4

    var body: some View {
        if palette.isKawaii {
            Canvas { context, size in
                var p = Path()
                p.move(to: CGPoint(x: 0, y: size.height * 0.5))
                p.addLine(to: CGPoint(x: size.width, y: size.height * 0.5))
                context.stroke(
                    p,
                    with: .color(palette.boardBorder.opacity(0.65)),
                    style: StrokeStyle(lineWidth: 1.1, lineCap: .round, dash: [4, 3.5])
                )
            }
            .frame(height: 1.5)
            .padding(.vertical, verticalPadding)
        } else if palette.isManga {
            Rectangle()
                .fill(Color(hex: 0x111111, opacity: 0.22))
                .frame(height: 1.3)
                .padding(.vertical, verticalPadding)
        } else {
            Rectangle()
                .fill(palette.wusilanLine)
                .frame(height: 0.85)
                .padding(.vertical, verticalPadding)
        }
    }
}

/// Custom toggle switch adapting to Shanshui (square inkstone), Kawaii (bouncy pastel capsule), and Manga (bold comic switch).
struct ShanshuiInkSwitch: View {
    @Binding var isOn: Bool
    let palette: ShanshuiPalette
    var useCinnabarWhenOn: Bool = false

    @State private var isHovered = false

    var body: some View {
        let activeFill = (useCinnabarWhenOn || palette.isKawaii) ? palette.sealRed : palette.pillActiveBg
        let trackFill = isOn ? activeFill : palette.seamBg
        let knobFill: Color = {
            if palette.isManga {
                return Color(hex: 0x111111)
            }
            if palette.isKawaii {
                return isOn ? Color.white : palette.sealRed.opacity(0.75)
            }
            return isOn
                ? (useCinnabarWhenOn ? Color(hex: 0xF7F6F1) : palette.pillActiveText)
                : palette.inkDan
        }()
        let trackRadius: CGFloat = palette.isKawaii ? 10 : (palette.isManga ? 4 : 4.5)
        let knobRadius: CGFloat = palette.isKawaii ? 7 : 3

        Button {
            withAnimation(Theme.quickSpring) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: trackRadius, style: .continuous)
                    .fill(trackFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: trackRadius, style: .continuous)
                            .strokeBorder(
                                palette.isManga
                                    ? Color(hex: 0x111111)
                                    : (isOn ? activeFill : (isHovered ? palette.inkDan : palette.boardBorder)),
                                lineWidth: palette.isManga ? 1.7 : 0.9
                            )
                    )

                RoundedRectangle(cornerRadius: knobRadius, style: .continuous)
                    .fill(knobFill)
                    .frame(width: 14, height: 14)
                    .padding(3)
            }
            .frame(width: 36, height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }
}

/// Custom calligraphic ink-track slider with a square seal-stone thumb.
struct ShanshuiBrushSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double? = nil
    let palette: ShanshuiPalette

    @State private var isHovering = false

    private var normalized: Double {
        let span = range.upperBound - range.lowerBound
        guard span > 0 else { return 0 }
        return min(max((value - range.lowerBound) / span, 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let thumbSize: CGFloat = 14
            let travel = max(0, width - thumbSize)
            let thumbX = CGFloat(normalized) * travel

            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(palette.wusilanLine.opacity(1.6))
                    .frame(height: 3)

                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [palette.inkNong, palette.sealRed],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, thumbX + thumbSize * 0.5), height: 3)

                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(palette.sealRed)
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .strokeBorder(Color(hex: 0xF7F6F1, opacity: 0.65), lineWidth: 0.7)
                            .padding(2)
                    )
                    .scaleEffect(isHovering ? 1.08 : 1.0)
                    .offset(x: thumbX)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let fraction = min(max((gesture.location.x - thumbSize * 0.5) / max(1, travel), 0), 1)
                        var raw = range.lowerBound + Double(fraction) * (range.upperBound - range.lowerBound)
                        if let step, step > 0 {
                            raw = (raw / step).rounded() * step
                        }
                        value = min(max(raw, range.lowerBound), range.upperBound)
                    }
            )
            .onHover { isHovering = $0 }
        }
        .frame(height: 22)
    }
}

/// Custom Xuan-paper tabular counter replacing macOS plastic Stepper.
struct ShanshuiCounterStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let unit: String
    let palette: ShanshuiPalette
    let fontMode: TypographyMode

    var body: some View {
        HStack(spacing: 0) {
            stepButton(symbol: "minus", enabled: value > range.lowerBound) {
                if value > range.lowerBound { value -= 1 }
            }

            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.8, height: 18)

            Text("\(value) \(unit)")
                .font(FuJianTypography.monoFont(11.8))
                .foregroundStyle(palette.inkJiao)
                .frame(minWidth: 52)
                .padding(.horizontal, 6)

            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.8, height: 18)

            stepButton(symbol: "plus", enabled: value < range.upperBound) {
                if value < range.upperBound { value += 1 }
            }
        }
        .frame(height: 26)
        .background(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .fill(palette.seamBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .strokeBorder(palette.boardBorder, lineWidth: 0.85)
        )
    }

    private func stepButton(symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(enabled ? palette.inkJiao : palette.inkQing.opacity(0.5))
                .frame(width: 26, height: 26)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// Architectural vector diagram illustrating each of the 6 edge-docked modes.
struct EdgeFormDiagramIcon: View {
    let mode: SeamDisplayMode
    let palette: ShanshuiPalette
    let isSelected: Bool

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let bezelX = w - 3
            let accent = isSelected ? palette.sealRed : palette.inkNong
            let subInk = isSelected ? palette.inkJiao : palette.inkDan

            var bezel = Path()
            bezel.move(to: CGPoint(x: bezelX, y: 2))
            bezel.addLine(to: CGPoint(x: bezelX, y: h - 2))
            context.stroke(bezel, with: .color(palette.inkQing.opacity(0.6)), lineWidth: 1.1)

            switch mode {
            case .capsuleToTabs:
                for idx in 0..<2 {
                    let top = 4 + CGFloat(idx) * 14
                    var brush = Path()
                    brush.move(to: CGPoint(x: bezelX - 5.5, y: top))
                    brush.addQuadCurve(
                        to: CGPoint(x: bezelX - 5.5, y: top + 11),
                        control: CGPoint(x: bezelX - 3.6, y: top + 5.5)
                    )
                    brush.addQuadCurve(
                        to: CGPoint(x: bezelX - 5.5, y: top),
                        control: CGPoint(x: bezelX - 7.4, y: top + 5.5)
                    )
                    context.fill(brush, with: .color(idx == 0 ? accent : subInk))

                    var feibai = Path()
                    feibai.move(to: CGPoint(x: bezelX - 2.6, y: top + 2))
                    feibai.addLine(to: CGPoint(x: bezelX - 2.6, y: top + 9.5))
                    context.stroke(
                        feibai,
                        with: .color((idx == 0 ? accent : subInk).opacity(0.45)),
                        style: StrokeStyle(lineWidth: 0.85, dash: [3, 2])
                    )
                }

            case .plumBranch:
                // Gnarled vertical branch + lateral spur + 5-petal plum blossom
                var branch = Path()
                branch.move(to: CGPoint(x: bezelX - 1.5, y: 3))
                branch.addQuadCurve(to: CGPoint(x: bezelX - 3.2, y: 16), control: CGPoint(x: bezelX - 4.8, y: 9.5))
                branch.addQuadCurve(to: CGPoint(x: bezelX - 1.8, y: 29), control: CGPoint(x: bezelX - 0.5, y: 22.5))
                context.stroke(branch, with: .color(subInk), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))

                var twig = Path()
                twig.move(to: CGPoint(x: bezelX - 3.0, y: 16))
                twig.addQuadCurve(to: CGPoint(x: bezelX - 11.0, y: 13), control: CGPoint(x: bezelX - 7.0, y: 13.5))
                context.stroke(twig, with: .color(subInk), style: StrokeStyle(lineWidth: 1.05, lineCap: .round))

                let cx = bezelX - 11.5
                let cy: CGFloat = 12.5
                for p in 0..<5 {
                    let rad = (-90.0 + Double(p) * 72.0) * .pi / 180.0
                    let px = cx + CGFloat(cos(rad)) * 2.8
                    let py = cy + CGFloat(sin(rad)) * 2.8
                    context.fill(Path(ellipseIn: CGRect(x: px - 1.9, y: py - 1.9, width: 3.8, height: 3.8)), with: .color(palette.sealRed))
                }
                context.fill(Path(ellipseIn: CGRect(x: cx - 1.0, y: cy - 1.0, width: 2.0, height: 2.0)), with: .color(palette.seamBg))

                let bud = CGRect(x: bezelX - 9.2, y: 21.5, width: 4.0, height: 4.0)
                context.fill(Path(ellipseIn: bud), with: .color(accent.opacity(0.75)))

            case .collectorSeals:
                // Top solid white-cut Cinnabar seal + bottom oval seal
                let topSeal = CGRect(x: bezelX - 12.5, y: 3.5, width: 10.0, height: 10.0)
                context.fill(Path(roundedRect: topSeal, cornerSize: CGSize(width: 1.3, height: 1.3)), with: .color(palette.sealRed))
                let mark = CGRect(x: topSeal.midX - 1.8, y: topSeal.midY - 1.8, width: 3.6, height: 3.6)
                context.fill(Path(mark), with: .color(Color(hex: 0xFAF6EC)))

                let ovalSeal = CGRect(x: bezelX - 12.0, y: 16.0, width: 9.0, height: 12.5)
                let ovalPath = Path(roundedRect: ovalSeal, cornerSize: CGSize(width: 4.5, height: 4.5))
                context.stroke(ovalPath, with: .color(accent), style: StrokeStyle(lineWidth: 1.1, dash: [8, 1.6]))

            case .inkHalo:
                // Concentric wet-on-wet ink diffusion drop + spatter micro-dot
                let outer = CGRect(x: bezelX - 18.0, y: 7.0, width: 15.5, height: 15.5)
                context.fill(Path(ellipseIn: outer), with: .color(accent.opacity(0.24)))
                let inner = outer.insetBy(dx: 2.6, dy: 2.6)
                context.stroke(
                    Path(ellipseIn: inner),
                    with: .color(accent),
                    style: StrokeStyle(lineWidth: 1.1, dash: [9, 2])
                )
                let spatter = CGRect(x: bezelX - 19.8, y: 5.2, width: 2.4, height: 2.4)
                context.fill(Path(ellipseIn: spatter), with: .color(palette.sealRed))

            case .riverSkiff:
                // Arched canopy + sweeping upturned skiff hull + water ripple
                let cx = bezelX - 11.5
                let by: CGFloat = 17.5
                var canopy = Path()
                canopy.move(to: CGPoint(x: cx - 4.2, y: by))
                canopy.addQuadCurve(to: CGPoint(x: cx + 4.2, y: by), control: CGPoint(x: cx, y: by - 5.2))
                context.fill(canopy, with: .color(accent.opacity(0.3)))
                context.stroke(canopy, with: .color(accent), lineWidth: 1.05)

                var hull = Path()
                hull.move(to: CGPoint(x: cx - 8.5, y: by - 0.5))
                hull.addQuadCurve(to: CGPoint(x: cx + 8.5, y: by - 1.0), control: CGPoint(x: cx, y: by + 4.8))
                hull.addQuadCurve(to: CGPoint(x: cx - 8.5, y: by - 0.5), control: CGPoint(x: cx, y: by + 2.8))
                hull.closeSubpath()
                context.fill(hull, with: .color(subInk))

                let lantern = CGRect(x: cx - 8.5, y: by - 3.6, width: 2.5, height: 2.5)
                context.fill(Path(ellipseIn: lantern), with: .color(palette.sealRed))

                var ripple = Path()
                ripple.move(to: CGPoint(x: cx - 5.5, y: by + 5.2))
                ripple.addLine(to: CGPoint(x: cx + 5.5, y: by + 5.2))
                context.stroke(ripple, with: .color(accent.opacity(0.48)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))

            case .inkBadges:
                for idx in 0..<2 {
                    let top = 4 + CGFloat(idx) * 14
                    let rect = CGRect(x: bezelX - 11.5, y: top, width: 11, height: 11)
                    let path = Path(roundedRect: rect, cornerSize: CGSize(width: 2.2, height: 2.2))
                    context.fill(path, with: .color(idx == 0 ? accent.opacity(0.16) : palette.inkWash))
                    context.stroke(path, with: .color(idx == 0 ? accent : subInk), lineWidth: 1)

                    let inner = rect.insetBy(dx: 3.4, dy: 3.4)
                    context.fill(Path(inner), with: .color(idx == 0 ? accent : subInk))
                }
            }
        }
        .frame(width: 28, height: 32)
    }
}

/// Miniature vector icon illustrating each of the 5 single-note hover expansion silhouettes.
struct PeekStyleDiagramIcon: View {
    let style: NotePeekStyle
    let palette: ShanshuiPalette
    let isSelected: Bool

    var body: some View {
        let accent = isSelected ? palette.sealRed : palette.inkNong
        let fill = palette.seamBg

        Canvas { context, _ in
            switch style {
            case .driftingCloud:
                var cloud = Path()
                cloud.move(to: CGPoint(x: 4, y: 16))
                cloud.addCurve(to: CGPoint(x: 9, y: 8), control1: CGPoint(x: 2, y: 12), control2: CGPoint(x: 4, y: 8))
                cloud.addCurve(to: CGPoint(x: 19, y: 6), control1: CGPoint(x: 12, y: 5), control2: CGPoint(x: 16, y: 5))
                cloud.addCurve(to: CGPoint(x: 29, y: 13), control1: CGPoint(x: 24, y: 7), control2: CGPoint(x: 27, y: 10))
                cloud.addCurve(to: CGPoint(x: 23, y: 20), control1: CGPoint(x: 30, y: 17), control2: CGPoint(x: 27, y: 20))
                cloud.addCurve(to: CGPoint(x: 4, y: 16), control1: CGPoint(x: 15, y: 21), control2: CGPoint(x: 6, y: 20))
                cloud.closeSubpath()
                context.fill(cloud, with: .color(fill))
                context.stroke(cloud, with: .color(accent), lineWidth: 1.2)

            case .hangingScroll:
                let topRod = CGRect(x: 7, y: 3, width: 18, height: 2)
                let paper = CGRect(x: 9, y: 5, width: 14, height: 18)
                let botRod = CGRect(x: 6, y: 23, width: 20, height: 2.5)
                context.fill(Path(paper), with: .color(fill))
                context.stroke(Path(paper), with: .color(accent.opacity(0.8)), lineWidth: 1.0)
                context.fill(Path(roundedRect: topRod, cornerSize: CGSize(width: 1, height: 1)), with: .color(accent))
                context.fill(Path(roundedRect: botRod, cornerSize: CGSize(width: 1, height: 1)), with: .color(accent))

            case .mountainRange:
                let sun = CGRect(x: 20, y: 5, width: 5, height: 5)
                context.fill(Path(ellipseIn: sun), with: .color(palette.sealRed))
                var mt = Path()
                mt.move(to: CGPoint(x: 3, y: 22))
                mt.addLine(to: CGPoint(x: 9, y: 13))
                mt.addLine(to: CGPoint(x: 13, y: 15))
                mt.addLine(to: CGPoint(x: 18, y: 6))
                mt.addLine(to: CGPoint(x: 24, y: 14))
                mt.addLine(to: CGPoint(x: 29, y: 22))
                mt.closeSubpath()
                context.fill(mt, with: .color(fill))
                context.stroke(mt, with: .color(accent), style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))

            case .bambooLeaf:
                var leaf = Path()
                leaf.move(to: CGPoint(x: 3, y: 12))
                leaf.addQuadCurve(to: CGPoint(x: 29, y: 15), control: CGPoint(x: 16, y: 4))
                leaf.addQuadCurve(to: CGPoint(x: 3, y: 12), control: CGPoint(x: 16, y: 23))
                leaf.closeSubpath()
                context.fill(leaf, with: .color(fill))
                context.stroke(leaf, with: .color(accent), lineWidth: 1.2)
                var ripple = Path()
                ripple.move(to: CGPoint(x: 9, y: 23))
                ripple.addLine(to: CGPoint(x: 23, y: 23))
                context.stroke(ripple, with: .color(accent.opacity(0.45)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

            case .moonBamboo:
                let moonRect = CGRect(x: 7, y: 4, width: 19, height: 19)
                context.fill(Path(ellipseIn: moonRect), with: .color(fill))
                context.stroke(Path(ellipseIn: moonRect), with: .color(accent), lineWidth: 1.15)
                var twig = Path()
                twig.move(to: CGPoint(x: 3, y: 12))
                twig.addQuadCurve(to: CGPoint(x: 14, y: 6), control: CGPoint(x: 8, y: 8))
                context.stroke(twig, with: .color(accent), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
            }
        }
        .frame(width: 32, height: 28)
    }
}

/// Miniature vector diagram illustrating each of the 5 Song-dynasty due-reminder card styles.
struct DueAlertStyleDiagramIcon: View {
    let style: DueAlertStyle
    let palette: ShanshuiPalette
    let isSelected: Bool

    var body: some View {
        let accent = isSelected ? palette.sealRed : palette.inkNong
        let fill = palette.seamBg

        Canvas { context, _ in
            switch style {
            case .xishanFolio:
                let rect = CGRect(x: 3, y: 5, width: 26, height: 18)
                let card = Path(roundedRect: rect, cornerSize: CGSize(width: 3, height: 3))
                context.fill(card, with: .color(fill))
                context.stroke(card, with: .color(accent), lineWidth: 1.1)
                let topBar = CGRect(x: 4, y: 5.5, width: 16, height: 1.8)
                context.fill(Path(topBar), with: .color(palette.sealRed))
                let seal = CGRect(x: 6, y: 9, width: 4.5, height: 4.5)
                context.fill(Path(roundedRect: seal, cornerSize: CGSize(width: 1, height: 1)), with: .color(palette.sealRed))

            case .sundialGnomon:
                let rect = CGRect(x: 3, y: 5, width: 26, height: 18)
                let card = Path(roundedRect: rect, cornerSize: CGSize(width: 3, height: 3))
                context.fill(card, with: .color(fill))
                context.stroke(card, with: .color(accent), lineWidth: 1.1)
                var ruler = Path()
                ruler.move(to: CGPoint(x: 3.5, y: 9.5))
                ruler.addLine(to: CGPoint(x: 28.5, y: 9.5))
                context.stroke(ruler, with: .color(accent.opacity(0.45)), lineWidth: 0.8)
                let dial = CGRect(x: 17.5, y: 10.5, width: 9.5, height: 9.5)
                context.stroke(Path(ellipseIn: dial), with: .color(palette.sealRed.opacity(0.75)), lineWidth: 0.95)
                var needle = Path()
                needle.move(to: CGPoint(x: 22.2, y: 15.2))
                needle.addLine(to: CGPoint(x: 25.4, y: 12.2))
                context.stroke(needle, with: .color(palette.sealRed), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))

            case .zhusilanLetter:
                let rect = CGRect(x: 3, y: 5, width: 26, height: 18)
                let card = Path(roundedRect: rect, cornerSize: CGSize(width: 3, height: 3))
                context.fill(card, with: .color(fill))
                context.stroke(card, with: .color(accent), lineWidth: 1.1)
                let leftBar = CGRect(x: 4.2, y: 6.5, width: 1.8, height: 15)
                context.fill(Path(leftBar), with: .color(palette.sealRed))
                for col in stride(from: 10.0, through: 22.0, by: 4.0) {
                    var rule = Path()
                    rule.move(to: CGPoint(x: col, y: 6.5))
                    rule.addLine(to: CGPoint(x: col, y: 21.5))
                    context.stroke(rule, with: .color(palette.sealRed.opacity(0.32)), lineWidth: 0.7)
                }
                let stamp = CGRect(x: 21, y: 8, width: 5.2, height: 5.2)
                context.stroke(Path(stamp), with: .color(palette.sealRed), lineWidth: 1.0)

            case .sunriseMountain:
                let rect = CGRect(x: 3, y: 5, width: 26, height: 18)
                let card = Path(roundedRect: rect, cornerSize: CGSize(width: 3, height: 3))
                context.fill(card, with: .color(fill))
                context.stroke(card, with: .color(accent), lineWidth: 1.1)
                let sun = CGRect(x: 19.5, y: 8.5, width: 5.2, height: 5.2)
                context.fill(Path(ellipseIn: sun), with: .color(palette.sealRed))
                var peaks = Path()
                peaks.move(to: CGPoint(x: 10, y: 22.2))
                peaks.addLine(to: CGPoint(x: 17, y: 13.5))
                peaks.addLine(to: CGPoint(x: 21, y: 17))
                peaks.addLine(to: CGPoint(x: 25, y: 12.5))
                peaks.addLine(to: CGPoint(x: 28.2, y: 16.5))
                peaks.addLine(to: CGPoint(x: 28.2, y: 22.2))
                peaks.closeSubpath()
                context.fill(peaks, with: .color(accent.opacity(0.35)))

            case .slimBanner:
                let rect = CGRect(x: 3, y: 9, width: 26, height: 10.5)
                let banner = Path(roundedRect: rect, cornerSize: CGSize(width: 2.6, height: 2.6))
                context.fill(banner, with: .color(fill))
                context.stroke(banner, with: .color(accent), lineWidth: 1.1)
                let edgeBar = CGRect(x: 3.5, y: 9.8, width: 2.0, height: 8.9)
                context.fill(Path(edgeBar), with: .color(palette.sealRed))
                var textLine = Path()
                textLine.move(to: CGPoint(x: 8, y: 14.2))
                textLine.addLine(to: CGPoint(x: 20, y: 14.2))
                context.stroke(textLine, with: .color(accent.opacity(0.65)), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                let pill = CGRect(x: 22, y: 12.2, width: 4.8, height: 4.0)
                context.fill(Path(roundedRect: pill, cornerSize: CGSize(width: 1, height: 1)), with: .color(palette.sealRed))
            }
        }
        .frame(width: 32, height: 28)
    }
}

/// Miniature Shanshui landscape palette folio card for theme selection.
struct ThemeSwatchCard: View {
    let mode: ShanshuiThemeMode
    let selected: Bool
    let activePalette: ShanshuiPalette
    let fontMode: TypographyMode
    let action: () -> Void

    private var subtitle: String {
        switch mode {
        case .xishan: return "净皮生宣 · 苍润松烟"
        case .yanyu: return "湿宣青黛 · 江南微雨"
        case .xiaoxiang: return "端砚寒江 · 静夜无金"
        case .followSystem: return "昼展溪山 · 夜入潇湘"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                swatchCanvas
                    .frame(height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(activePalette.boardBorder, lineWidth: 0.75)
                    )

                HStack(spacing: 5) {
                    VStack(alignment: .leading, spacing: 1.5) {
                        Text(mode.title)
                            .font(FuJianTypography.titleFont(12.8, mode: fontMode, weight: .bold))
                            .foregroundStyle(activePalette.inkJiao)
                        Text(subtitle)
                            .font(FuJianTypography.bodyFont(10.2, mode: fontMode))
                            .foregroundStyle(activePalette.inkDan)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    if selected {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(activePalette.sealRed)
                            .frame(width: 7, height: 7)
                    }
                }
            }
            .padding(9)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(selected ? activePalette.seamBg : activePalette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(
                        selected ? activePalette.sealRed : activePalette.boardBorder,
                        lineWidth: selected ? 1.25 : 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var swatchCanvas: some View {
        if mode == .followSystem {
            HStack(spacing: 0) {
                singlePalettePreview(ShanshuiPalette.xishan, showSeal: false)
                Rectangle()
                    .fill(activePalette.boardBorder)
                    .frame(width: 0.8)
                singlePalettePreview(ShanshuiPalette.xiaoxiang, showSeal: true)
            }
        } else {
            singlePalettePreview(ShanshuiPalette.resolve(mode), showSeal: true)
        }
    }

    private func singlePalettePreview(_ sample: ShanshuiPalette, showSeal: Bool) -> some View {
        ZStack(alignment: .topTrailing) {
            Color(hex: sample.boardHex)
            Canvas { context, size in
                let w = size.width
                let h = size.height
                var far = Path()
                far.move(to: CGPoint(x: 0, y: h))
                far.addLine(to: CGPoint(x: 0, y: h * 0.56))
                far.addQuadCurve(
                    to: CGPoint(x: w * 0.58, y: h * 0.48),
                    control: CGPoint(x: w * 0.28, y: h * 0.22)
                )
                far.addQuadCurve(
                    to: CGPoint(x: w, y: h * 0.36),
                    control: CGPoint(x: w * 0.82, y: h * 0.62)
                )
                far.addLine(to: CGPoint(x: w, y: h))
                far.closeSubpath()
                context.fill(far, with: .color(sample.mountainInk.opacity(0.16)))

                var near = Path()
                near.move(to: CGPoint(x: 0, y: h))
                near.addLine(to: CGPoint(x: 0, y: h * 0.78))
                near.addQuadCurve(
                    to: CGPoint(x: w, y: h * 0.66),
                    control: CGPoint(x: w * 0.48, y: h * 0.54)
                )
                near.addLine(to: CGPoint(x: w, y: h))
                near.closeSubpath()
                context.fill(near, with: .color(sample.mountainInk.opacity(0.28)))

                let line1 = CGRect(x: 8, y: 9, width: min(36, w * 0.48), height: 2.6)
                let line2 = CGRect(x: 8, y: 15, width: min(24, w * 0.32), height: 2.0)
                context.fill(Path(roundedRect: line1, cornerSize: CGSize(width: 1, height: 1)), with: .color(sample.inkJiao.opacity(0.75)))
                context.fill(Path(roundedRect: line2, cornerSize: CGSize(width: 1, height: 1)), with: .color(sample.inkDan.opacity(0.55)))
            }
            if showSeal {
                RoundedRectangle(cornerRadius: 1.8, style: .continuous)
                    .fill(sample.sealRed)
                    .frame(width: 8, height: 8)
                    .padding(7)
            }
        }
    }
}

/// Interactive 16:10 Shanshui desktop screen miniature showing live edge & offset placement.
struct ScreenAnchorPreview: View {
    let edge: EdgeSide
    let fraction: CGFloat
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let onSelectEdge: (EdgeSide) -> Void

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(palette.seamBg)

                Group {
                    if palette.isKawaii {
                        KawaiiNotebookBackdrop(dotOpacity: 0.30, showCloudsAndPaw: true)
                    } else if palette.isManga {
                        MangaHalftoneBackdrop(accentColor: palette.sealRed, showSpeedLines: true)
                    } else {
                        ShanshuiMountainBackdrop(inkColor: palette.mountainInk, density: .mist)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Top macOS menu bar hint inside miniature screen
                VStack(spacing: 0) {
                    HStack {
                        Circle().fill(palette.inkQing.opacity(0.45)).frame(width: 4.5, height: 4.5)
                        Circle().fill(palette.inkQing.opacity(0.45)).frame(width: 4.5, height: 4.5)
                        Spacer()
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(palette.sealRed.opacity(0.75))
                            .frame(width: 7, height: 5)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 14)
                    .background(palette.inkWash)

                    Rectangle().fill(palette.wusilanLine).frame(height: 0.7)
                    Spacer()
                }
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Center caption
                VStack(spacing: 2) {
                    Text("\(edge.displayName) · 偏移 \(Int((fraction * 100).rounded()))%")
                        .font(FuJianTypography.titleFont(12, mode: fontMode))
                        .foregroundStyle(palette.inkNong)
                    Text("点击屏风四缘可即刻换边")
                        .font(FuJianTypography.bodyFont(10.2, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }

                // Live miniature Xuan micro-tabs docked on the active edge
                dockedMicroTabsIndicator(in: CGSize(width: w, height: h))
            }
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(palette.boardBorder, lineWidth: 1.1)
            )
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture()
                    .onEnded { tap in
                        let nx = tap.location.x / max(1, w)
                        let ny = tap.location.y / max(1, h)
                        let dLeft = nx
                        let dRight = 1 - nx
                        let dTop = ny
                        let dBottom = 1 - ny
                        let minD = min(min(dLeft, dRight), min(dTop, dBottom))
                        if minD == dLeft {
                            onSelectEdge(.left)
                        } else if minD == dRight {
                            onSelectEdge(.right)
                        } else if minD == dTop {
                            onSelectEdge(.top)
                        } else {
                            onSelectEdge(.bottom)
                        }
                    }
            )
        }
        .frame(height: 132)
    }

    private func dockedMicroTabsIndicator(in size: CGSize) -> some View {
        let clamped = min(max(fraction, 0.12), 0.88)
        // Note: AppKit screen coordinates have 0 at bottom, 1 at top; SwiftUI view has 0 at top, 1 at bottom.
        let viewY = size.height * (1 - clamped)
        let viewX = size.width * clamped

        return Canvas { context, _ in
            switch edge {
            case .left:
                for i in -1...1 {
                    let cy = viewY + CGFloat(i) * 14
                    let rect = CGRect(x: 1, y: cy - 5.5, width: 8.5, height: 11)
                    let path = Path(roundedRect: rect, cornerSize: CGSize(width: 2, height: 2))
                    context.fill(path, with: .color(i == 1 ? palette.sealRed : palette.pillActiveBg))
                }
            case .right:
                for i in -1...1 {
                    let cy = viewY + CGFloat(i) * 14
                    let rect = CGRect(x: size.width - 9.5, y: cy - 5.5, width: 8.5, height: 11)
                    let path = Path(roundedRect: rect, cornerSize: CGSize(width: 2, height: 2))
                    context.fill(path, with: .color(i == 1 ? palette.sealRed : palette.pillActiveBg))
                }
            case .top:
                for i in -1...1 {
                    let cx = viewX + CGFloat(i) * 16
                    let rect = CGRect(x: cx - 6.5, y: 1, width: 13, height: 7.5)
                    let path = Path(roundedRect: rect, cornerSize: CGSize(width: 2, height: 2))
                    context.fill(path, with: .color(i == 1 ? palette.sealRed : palette.pillActiveBg))
                }
            case .bottom:
                for i in -1...1 {
                    let cx = viewX + CGFloat(i) * 16
                    let rect = CGRect(x: cx - 6.5, y: size.height - 8.5, width: 13, height: 7.5)
                    let path = Path(roundedRect: rect, cornerSize: CGSize(width: 2, height: 2))
                    context.fill(path, with: .color(i == 1 ? palette.sealRed : palette.pillActiveBg))
                }
            }
        }
        .allowsHitTesting(false)
        .animation(Theme.quickSpring, value: edge)
        .animation(Theme.quickSpring, value: fraction)
    }
}

/// Cartoon/Anime swatch preview card for switching between A (Kawaii Sticker) and B (Pop Manga).
struct AnimeThemeSwatchCard: View {
    let mode: AnimeThemeMode
    let selected: Bool
    let activePalette: ShanshuiPalette
    let fontMode: TypographyMode
    let action: () -> Void

    var body: some View {
        let radius: CGFloat = activePalette.isKawaii ? 14 : 9
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                swatchCanvas
                    .frame(height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: radius - 3, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: radius - 3, style: .continuous)
                            .strokeBorder(
                                mode == .manga ? Color(hex: 0x111111) : Color(hex: 0xF4B8C9),
                                lineWidth: mode == .manga ? 1.8 : 1.1
                            )
                    )

                HStack(spacing: 5) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(mode == .kawaii ? "A · 萌宠手账风" : "B · 波普漫画风")
                            .font(FuJianTypography.titleFont(13.0, mode: fontMode, weight: .bold))
                            .foregroundStyle(activePalette.inkJiao)
                        Text(mode.subtitle)
                            .font(FuJianTypography.bodyFont(10.3, mode: fontMode))
                            .foregroundStyle(activePalette.inkDan)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 2)
                    if selected {
                        Circle()
                            .fill(activePalette.sealRed)
                            .frame(width: 8, height: 8)
                    }
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(selected ? activePalette.seamBg : activePalette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(
                        selected ? (activePalette.isManga ? Color(hex: 0x111111) : activePalette.sealRed) : activePalette.boardBorder,
                        lineWidth: selected ? (activePalette.isManga ? 2.2 : 1.6) : 1.0
                    )
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var swatchCanvas: some View {
        if mode == .kawaii {
            ZStack(alignment: .topTrailing) {
                Color(hex: 0xFFF9FB)
                KawaiiNotebookBackdrop(dotOpacity: 0.35, showCloudsAndPaw: true)
                VStack(alignment: .leading, spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: 0xFF8FA3))
                        .frame(width: 34, height: 4)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: 0x4A3B4E, opacity: 0.75))
                        .frame(width: 54, height: 3)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(hex: 0x72C3F2, opacity: 0.8))
                        .frame(width: 38, height: 3)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(9)

                Text("✿ 搞定!")
                    .font(.system(size: 9.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(hex: 0xFF6384)))
                    .padding(7)
            }
        } else {
            ZStack(alignment: .topTrailing) {
                Color(hex: 0xFAF6EC)
                MangaHalftoneBackdrop(accentColor: Color(hex: 0xFF2E54), showSpeedLines: true)
                VStack(alignment: .leading, spacing: 4) {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color(hex: 0x111111))
                        .frame(width: 48, height: 4)
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Color(hex: 0x38B6FF))
                        .frame(width: 36, height: 3.5)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(9)

                Text("★ K.O.!")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundStyle(Color(hex: 0x111111))
                    .padding(.horizontal, 5.5)
                    .padding(.vertical, 2)
                    .background(Color(hex: 0xFFE600))
                    .overlay(Rectangle().strokeBorder(Color(hex: 0x111111), lineWidth: 1.5))
                    .padding(7)
            }
        }
    }
}

/// Miniature vector icon illustrating each of the 5 Cartoon/Anime edge-docked micro-tab forms.
struct AnimeEdgeFormDiagramIcon: View {
    let mode: AnimeEdgeMode
    let palette: ShanshuiPalette
    let isSelected: Bool

    var body: some View {
        Canvas { context, size in
            let bezelX = size.width - 3
            let accent = isSelected ? palette.sealRed : (palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFF758F))
            var bezel = Path()
            bezel.move(to: CGPoint(x: bezelX, y: 2))
            bezel.addLine(to: CGPoint(x: bezelX, y: size.height - 2))
            context.stroke(bezel, with: .color(palette.inkQing.opacity(0.6)), lineWidth: 1.1)

            switch mode {
            case .catEars:
                let tab = CGRect(x: bezelX - 16, y: 9, width: 15, height: 15)
                let p = Path(roundedRect: tab, cornerSize: CGSize(width: 6, height: 6))
                context.fill(p, with: .color(accent))
                var ear1 = Path()
                ear1.move(to: CGPoint(x: tab.minX + 2, y: tab.minY + 1))
                ear1.addLine(to: CGPoint(x: tab.minX + 4.5, y: tab.minY - 4.2))
                ear1.addLine(to: CGPoint(x: tab.minX + 7.5, y: tab.minY + 1))
                ear1.closeSubpath()
                context.fill(ear1, with: .color(accent))
                var ear2 = Path()
                ear2.move(to: CGPoint(x: tab.minX + 8.5, y: tab.minY + 1))
                ear2.addLine(to: CGPoint(x: tab.minX + 11.5, y: tab.minY - 4.2))
                ear2.addLine(to: CGPoint(x: tab.minX + 14, y: tab.minY + 1))
                ear2.closeSubpath()
                context.fill(ear2, with: .color(accent))

            case .pawPad:
                let circle = CGRect(x: bezelX - 17, y: 8, width: 16, height: 16)
                context.fill(Path(ellipseIn: circle), with: .color(accent.opacity(0.22)))
                context.stroke(Path(ellipseIn: circle), with: .color(accent), lineWidth: 1.3)
                context.fill(Path(ellipseIn: CGRect(x: circle.midX - 3.5, y: circle.midY - 1, width: 7, height: 5.5)), with: .color(accent))
                for ox: CGFloat in [-3.6, 0, 3.6] {
                    context.fill(Path(ellipseIn: CGRect(x: circle.midX + ox - 1.4, y: circle.midY - 4.8, width: 2.8, height: 2.8)), with: .color(accent))
                }

            case .mangaSlash:
                var slash = Path()
                slash.move(to: CGPoint(x: bezelX - 16, y: 9))
                slash.addLine(to: CGPoint(x: bezelX - 1, y: 6))
                slash.addLine(to: CGPoint(x: bezelX - 1, y: 23))
                slash.addLine(to: CGPoint(x: bezelX - 16, y: 26))
                slash.closeSubpath()
                context.fill(slash, with: .color(Color(hex: 0xFFE600)))
                context.stroke(slash, with: .color(Color(hex: 0x111111)), lineWidth: 1.6)

            case .comicBurst:
                let cx = bezelX - 10
                let cy: CGFloat = 16
                var star = Path()
                for i in 0..<10 {
                    let r: CGFloat = i.isMultiple(of: 2) ? 8.5 : 5.0
                    let rad = Double(i) * (.pi / 5.0)
                    let pt = CGPoint(x: cx + CGFloat(cos(rad)) * r, y: cy + CGFloat(sin(rad)) * r)
                    if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
                }
                star.closeSubpath()
                context.fill(star, with: .color(palette.sealRed))
                context.stroke(star, with: .color(Color(hex: 0x111111)), lineWidth: 1.2)

            case .animeBadges:
                for idx in 0..<2 {
                    let top = 4 + CGFloat(idx) * 13.5
                    let rect = CGRect(x: bezelX - 13, y: top, width: 12, height: 11)
                    let p = Path(roundedRect: rect, cornerSize: CGSize(width: 4, height: 4))
                    context.fill(p, with: .color(idx == 0 ? accent : palette.inkWash))
                    context.stroke(p, with: .color(palette.isManga ? Color(hex: 0x111111) : accent), lineWidth: 1.2)
                }
            }
        }
        .frame(width: 28, height: 32)
    }
}

/// Miniature vector icon illustrating each of the 4 Cartoon/Anime single-note hover peek styles.
struct AnimePeekStyleDiagramIcon: View {
    let style: AnimePeekStyle
    let palette: ShanshuiPalette
    let isSelected: Bool

    var body: some View {
        let accent = isSelected ? palette.sealRed : palette.inkNong
        Canvas { context, _ in
            switch style {
            case .washiSticker:
                let card = CGRect(x: 4, y: 6, width: 24, height: 17)
                let p = Path(roundedRect: card, cornerSize: CGSize(width: 5, height: 5))
                context.fill(p, with: .color(Color.white))
                context.stroke(p, with: .color(accent), lineWidth: 1.4)
                let tape = CGRect(x: 11, y: 3.5, width: 10, height: 4)
                context.fill(Path(roundedRect: tape, cornerSize: CGSize(width: 1, height: 1)), with: .color(palette.sealRed.opacity(0.85)))

            case .mangaSpeech:
                let card = CGRect(x: 3, y: 5, width: 22, height: 16)
                var bubble = Path(roundedRect: card, cornerSize: CGSize(width: 3, height: 3))
                bubble.move(to: CGPoint(x: 25, y: 10))
                bubble.addLine(to: CGPoint(x: 30, y: 13))
                bubble.addLine(to: CGPoint(x: 25, y: 16))
                context.fill(bubble, with: .color(Color(hex: 0xFFFDF5)))
                context.stroke(bubble, with: .color(Color(hex: 0x111111)), lineWidth: 1.6)

            case .catNotebook:
                let card = CGRect(x: 4, y: 8, width: 24, height: 15)
                let p = Path(roundedRect: card, cornerSize: CGSize(width: 5, height: 5))
                context.fill(p, with: .color(Color.white))
                context.stroke(p, with: .color(accent), lineWidth: 1.3)
                for ex: CGFloat in [7, 21] {
                    var ear = Path()
                    ear.move(to: CGPoint(x: ex, y: 8.5))
                    ear.addLine(to: CGPoint(x: ex + 2.8, y: 3.2))
                    ear.addLine(to: CGPoint(x: ex + 5.6, y: 8.5))
                    ear.closeSubpath()
                    context.fill(ear, with: .color(accent))
                }

            case .comicEpisode:
                let shadow = CGRect(x: 5.5, y: 7.5, width: 23, height: 16)
                context.fill(Path(roundedRect: shadow, cornerSize: CGSize(width: 2.5, height: 2.5)), with: .color(Color(hex: 0x111111)))
                let card = CGRect(x: 3.5, y: 5.5, width: 23, height: 16)
                context.fill(Path(roundedRect: card, cornerSize: CGSize(width: 2.5, height: 2.5)), with: .color(Color(hex: 0xFFFDF7)))
                context.fill(Path(CGRect(x: 3.5, y: 5.5, width: 23, height: 4.5)), with: .color(Color(hex: 0xFFE600)))
                context.stroke(Path(roundedRect: card, cornerSize: CGSize(width: 2.5, height: 2.5)), with: .color(Color(hex: 0x111111)), lineWidth: 1.5)
            }
        }
        .frame(width: 32, height: 28)
    }
}

/// Miniature vector icon illustrating each of the 3 Cartoon/Anime due-reminder card styles.
struct AnimeAlertStyleDiagramIcon: View {
    let style: AnimeAlertStyle
    let palette: ShanshuiPalette
    let isSelected: Bool

    var body: some View {
        let accent = isSelected ? palette.sealRed : palette.inkNong
        Canvas { context, _ in
            switch style {
            case .kawaiiBell:
                let rect = CGRect(x: 3, y: 5, width: 26, height: 18)
                let p = Path(roundedRect: rect, cornerSize: CGSize(width: 6, height: 6))
                context.fill(p, with: .color(Color.white))
                context.stroke(p, with: .color(accent), lineWidth: 1.4)
                context.fill(Path(ellipseIn: CGRect(x: 7, y: 9, width: 6, height: 6)), with: .color(palette.sealRed))

            case .mangaAction:
                let shadow = CGRect(x: 5, y: 7, width: 24, height: 16)
                context.fill(Path(shadow), with: .color(Color(hex: 0x111111)))
                let rect = CGRect(x: 3, y: 5, width: 24, height: 16)
                context.fill(Path(rect), with: .color(Color(hex: 0xFFFDF5)))
                context.stroke(Path(rect), with: .color(Color(hex: 0x111111)), lineWidth: 1.6)
                context.fill(Path(CGRect(x: 6, y: 8, width: 9, height: 4)), with: .color(Color(hex: 0xFFE600)))

            case .compactCapsule:
                let rect = CGRect(x: 3, y: 9, width: 26, height: 10)
                let p = Path(roundedRect: rect, cornerSize: CGSize(width: 5, height: 5))
                context.fill(p, with: .color(Color.white))
                context.stroke(p, with: .color(accent), lineWidth: 1.4)
                context.fill(Path(ellipseIn: CGRect(x: 6, y: 11.5, width: 5, height: 5)), with: .color(palette.sealRed))
            }
        }
        .frame(width: 32, height: 28)
    }
}
