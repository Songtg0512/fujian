import FuJianCore
import SwiftUI

// MARK: - Custom Oriental Classical Silhouettes

/// Asymmetric Song-dynasty drifting mist cloud (左涌云冠、长天舒卷、流岚云尾指向屏侧墨锋).
struct SongDriftingCloudShape: Shape {
    let tailOnLeft: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 352.0
        let sy = rect.height / 176.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let rx = tailOnLeft ? (352.0 - x) : x
            return CGPoint(x: rect.minX + rx * sx, y: rect.minY + y * sy)
        }

        var p = Path()
        p.move(to: pt(24, 102))
        p.addCurve(to: pt(48, 43), control1: pt(9, 82), control2: pt(18, 47))
        p.addCurve(to: pt(126, 17), control1: pt(66, 41), control2: pt(80, 17))
        p.addCurve(to: pt(238, 28), control1: pt(170, 17), control2: pt(196, 31))
        p.addCurve(to: pt(314, 64), control1: pt(275, 25), control2: pt(302, 39))
        p.addCurve(to: pt(342, 88), control1: pt(323, 81), control2: pt(333, 86))
        p.addCurve(to: pt(304, 124), control1: pt(331, 96), control2: pt(320, 108))
        p.addCurve(to: pt(198, 147), control1: pt(284, 145), control2: pt(246, 151))
        p.addCurve(to: pt(64, 144), control1: pt(150, 143), control2: pt(105, 153))
        p.addCurve(to: pt(24, 102), control1: pt(34, 138), control2: pt(34, 116))
        p.closeSubpath()
        return p
    }
}

/// Offset companion mist cloud behind the primary cloud for layered vapor depth (双层叠云副影).
struct SongCompanionCloudShape: Shape {
    let tailOnLeft: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 352.0
        let sy = rect.height / 176.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let rx = tailOnLeft ? (352.0 - x) : x
            return CGPoint(x: rect.minX + rx * sx, y: rect.minY + y * sy)
        }

        var p = Path()
        p.move(to: pt(16, 113))
        p.addCurve(to: pt(42, 53), control1: pt(5, 94), control2: pt(14, 59))
        p.addCurve(to: pt(122, 28), control1: pt(64, 49), control2: pt(84, 28))
        p.addCurve(to: pt(262, 39), control1: pt(168, 28), control2: pt(210, 41))
        p.addCurve(to: pt(324, 82), control1: pt(296, 38), control2: pt(318, 57))
        p.addCurve(to: pt(214, 155), control1: pt(318, 117), control2: pt(280, 156))
        p.addCurve(to: pt(50, 152), control1: pt(146, 154), control2: pt(90, 162))
        p.addCurve(to: pt(16, 113), control1: pt(26, 146), control2: pt(24, 127))
        p.closeSubpath()
        return p
    }
}

/// Song-dynasty four-lobed Begonia silk palace fan silhouette (四瓣海棠式纨扇面).
struct BegoniaPalaceFanShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let cx = rect.midX
        let cy = rect.midY
        let topIndent = rect.minY + h * 0.032
        let botIndent = rect.maxY - h * 0.032
        let leftIndent = rect.minX + w * 0.026
        let rightIndent = rect.maxX - w * 0.026

        var p = Path()
        p.move(to: CGPoint(x: cx, y: topIndent))
        // Top-right Begonia petal
        p.addCurve(
            to: CGPoint(x: rightIndent, y: cy),
            control1: CGPoint(x: cx + w * 0.34, y: rect.minY - h * 0.035),
            control2: CGPoint(x: rect.maxX + w * 0.03, y: cy - h * 0.34)
        )
        // Bottom-right Begonia petal
        p.addCurve(
            to: CGPoint(x: cx, y: botIndent),
            control1: CGPoint(x: rect.maxX + w * 0.03, y: cy + h * 0.34),
            control2: CGPoint(x: cx + w * 0.34, y: rect.maxY + h * 0.035)
        )
        // Bottom-left Begonia petal
        p.addCurve(
            to: CGPoint(x: leftIndent, y: cy),
            control1: CGPoint(x: cx - w * 0.34, y: rect.maxY + h * 0.035),
            control2: CGPoint(x: rect.minX - w * 0.03, y: cy + h * 0.34)
        )
        // Top-left Begonia petal
        p.addCurve(
            to: CGPoint(x: cx, y: topIndent),
            control1: CGPoint(x: rect.minX - w * 0.03, y: cy - h * 0.34),
            control2: CGPoint(x: cx - w * 0.34, y: rect.minY - h * 0.035)
        )
        p.closeSubpath()
        return p
    }
}

/// Upright hand-carved Xiling square Cinnabar seal button (`完` hollow red-cut -> `毕` solid white-cut).
struct CarvedCompleteSealButton: View {
    let isCompleted: Bool
    let sealRed: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isCompleted {
                    RoundedRectangle(cornerRadius: 2.4, style: .continuous)
                        .fill(sealRed)
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .strokeBorder(Color(hex: 0xFAF8F2, opacity: 0.65), lineWidth: 0.7)
                        .padding(1.8)
                } else {
                    Canvas { context, size in
                        let w = size.width
                        let h = size.height
                        var seg1 = Path()
                        seg1.move(to: CGPoint(x: w - 6.5, y: 1.5))
                        seg1.addLine(to: CGPoint(x: 3.8, y: 1.5))
                        seg1.addQuadCurve(to: CGPoint(x: 1.5, y: 3.8), control: CGPoint(x: 1.5, y: 1.5))
                        seg1.addLine(to: CGPoint(x: 1.5, y: h - 3.8))
                        seg1.addQuadCurve(to: CGPoint(x: 3.8, y: h - 1.5), control: CGPoint(x: 1.5, y: h - 1.5))
                        seg1.addLine(to: CGPoint(x: 9.5, y: h - 1.5))
                        context.stroke(seg1, with: .color(sealRed.opacity(0.84)), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))

                        var seg2 = Path()
                        seg2.move(to: CGPoint(x: w - 3.6, y: 1.5))
                        seg2.addQuadCurve(to: CGPoint(x: w - 1.5, y: 3.8), control: CGPoint(x: w - 1.5, y: 1.5))
                        seg2.addLine(to: CGPoint(x: w - 1.5, y: h - 3.8))
                        seg2.addQuadCurve(to: CGPoint(x: w - 3.8, y: h - 1.5), control: CGPoint(x: w - 1.5, y: h - 1.5))
                        seg2.addLine(to: CGPoint(x: 13.0, y: h - 1.5))
                        context.stroke(seg2, with: .color(sealRed.opacity(0.84)), style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 2.4, style: .continuous)
                            .fill(sealRed.opacity(0.06))
                    )
                }

                Text(isCompleted ? "毕" : "完")
                    .font(FuJianTypography.sealFont(11.8))
                    .foregroundStyle(isCompleted ? Color(hex: 0xFAF8F2) : sealRed)
            }
            .frame(width: 24, height: 24)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isCompleted ? "已落印完结（点击撤回）" : "点击钤印标记已毕")
    }
}

// MARK: - SingleNotePeekView (Four Configurable Classical Forms)

struct SingleNotePeekView: View {
    let note: StickyNote
    let group: TagGroup
    let edge: EdgeSide
    let peekStyle: NotePeekStyle
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    let mountainDensity: ShanshuiMountainDensity
    let onHover: (Bool) -> Void
    let onOpenEditor: () -> Void
    let onToggleComplete: () -> Void

    private var pigment: Color {
        note.isOverdue ? palette.sealRed : palette.cardStyle(for: note.color).capsuleColor
    }

    private var paperTop: Color {
        palette.isDark ? Color(hex: 0x1D2429) : Color(hex: 0xFAF8F1)
    }

    private var paperBottom: Color {
        palette.isDark ? Color(hex: 0x151B1F) : Color(hex: 0xEFECE1)
    }

    var body: some View {
        let size = SeamMetrics.peekSize(for: peekStyle)
        Group {
            switch peekStyle {
            case .driftingCloud:
                driftingCloudForm
            case .hangingScroll:
                hangingScrollForm
            case .begoniaFan:
                begoniaFanForm
            case .ebonyHandscroll:
                ebonyHandscrollForm
            }
        }
        .frame(width: size.width, height: size.height)
        .onHover(perform: onHover)
    }

    // MARK: - Form 1 (Cloud C): 烟岚云笺 (Feathered Layered Drifting Mist Cloud)

    private var driftingCloudForm: some View {
        let tailOnLeft = (edge == .left)
        let mainShape = SongDriftingCloudShape(tailOnLeft: tailOnLeft)
        let backShape = SongCompanionCloudShape(tailOnLeft: tailOnLeft)
        let bodyCopy = note.cardBodyText

        return ZStack {
            // 1. Feathered vapor aura behind main cloud (破墨雾化外云晕)
            backShape
                .fill(
                    LinearGradient(
                        colors: [paperTop.opacity(0.68), pigment.opacity(palette.isDark ? 0.36 : 0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .blur(radius: 4.8)

            // 2. Detached trailing cloud wisp near lower tail (流云碎缕)
            Canvas { context, size in
                let sx = size.width / 352.0
                let sy = size.height / 176.0
                func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    let rx = tailOnLeft ? (352.0 - x) : x
                    return CGPoint(x: rx * sx, y: y * sy)
                }
                var wisp = Path()
                wisp.move(to: pt(268, 158))
                wisp.addCurve(to: pt(332, 147), control1: pt(288, 152), control2: pt(312, 153))
                wisp.addCurve(to: pt(268, 158), control1: pt(320, 159), control2: pt(296, 164))
                wisp.closeSubpath()
                context.fill(wisp, with: .color(paperTop.opacity(0.60)))
            }
            .blur(radius: 0.6)
            .allowsHitTesting(false)

            // 3. Soft raw-Xuan cloud core + emerging cloud-sea mountain peak & mist ribbon
            ZStack {
                LinearGradient(colors: [paperTop, paperBottom], startPoint: .topLeading, endPoint: .bottomTrailing)

                if mountainDensity != .plain {
                    Canvas { context, size in
                        let w = size.width
                        let h = size.height
                        // Drifting mist ribbon across lower cloud belly
                        var mist = Path()
                        mist.move(to: CGPoint(x: w * 0.10, y: h * 0.74))
                        mist.addCurve(
                            to: CGPoint(x: w * 0.84, y: h * 0.65),
                            control1: CGPoint(x: w * 0.34, y: h * 0.62),
                            control2: CGPoint(x: w * 0.58, y: h * 0.80)
                        )
                        mist.addCurve(
                            to: CGPoint(x: w * 0.10, y: h * 0.74),
                            control1: CGPoint(x: w * 0.66, y: h * 0.82),
                            control2: CGPoint(x: w * 0.36, y: h * 0.85)
                        )
                        context.fill(mist, with: .color(pigment.opacity(0.15)))

                        // Distant mountain summit emerging through the sea of clouds (云海孤峰)
                        var peak = Path()
                        peak.move(to: CGPoint(x: w * 0.48, y: h * 0.84))
                        peak.addLine(to: CGPoint(x: w * 0.63, y: h * 0.56))
                        peak.addLine(to: CGPoint(x: w * 0.72, y: h * 0.71))
                        peak.addLine(to: CGPoint(x: w * 0.79, y: h * 0.60))
                        peak.addLine(to: CGPoint(x: w * 0.90, y: h * 0.84))
                        peak.closeSubpath()
                        context.fill(
                            peak,
                            with: .linearGradient(
                                Gradient(colors: [pigment.opacity(0.24), pigment.opacity(0.0)]),
                                startPoint: CGPoint(x: w * 0.65, y: h * 0.56),
                                endPoint: CGPoint(x: w * 0.65, y: h * 0.84)
                            )
                        )
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipShape(mainShape)
            .overlay(
                mainShape
                    .stroke(pigment.opacity(palette.isDark ? 0.30 : 0.22), lineWidth: 0.95)
                    .blur(radius: 0.35)
            )

            // 4. Poem Typography nestled inside the cloud belly
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 2) {
                            rubricLine
                            titleText(maxLines: bodyCopy.isEmpty ? 2 : 1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    CarvedCompleteSealButton(
                        isCompleted: note.isCompleted,
                        sealRed: palette.sealRed,
                        action: onToggleComplete
                    )
                }

                Button(action: onOpenEditor) {
                    VStack(alignment: .leading, spacing: 0) {
                        if !bodyCopy.isEmpty {
                            bodyText(bodyCopy, maxLines: 2)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, tailOnLeft ? 48 : 42)
            .padding(.trailing, tailOnLeft ? 42 : 48)
            .padding(.top, 34)
            .padding(.bottom, 30)
        }
        .padding(4)
    }

    // MARK: - Form 2 (Form A): 立轴花笺 (Tall 8-Column Vertical Hanging Scroll)

    private var hangingScrollForm: some View {
        let bodyCopy = note.cardBodyText
        let ruleColor = palette.isDark
            ? Color.white.opacity(0.07)
            : palette.sealRed.opacity(0.10)

        return VStack(spacing: 0) {
            // Top Ebony Hanging Rod (乌木天杆)
            RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x3D4347), Color(hex: 0x181B1D)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 208, height: 5.5)

            // Tall Vertical Xuan Letter Body (194 x 244pt)
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [paperTop, paperBottom], startPoint: .top, endPoint: .bottom)

                // Faint vertical Zhusilan 8-column letter lines (八行朱丝暗格)
                Canvas { context, size in
                    var x: CGFloat = 38
                    while x < size.width - 12 {
                        var col = Path()
                        col.move(to: CGPoint(x: x, y: 0))
                        col.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(col, with: .color(ruleColor), lineWidth: 0.7)
                        x += 38
                    }
                }
                .allowsHitTesting(false)

                // Upper Shanshui sunrise painting brow (笺首云山朝日画眉)
                if mountainDensity != .plain {
                    Canvas { context, size in
                        let w = size.width
                        var brow = Path()
                        brow.move(to: .zero)
                        brow.addLine(to: CGPoint(x: w, y: 0))
                        brow.addLine(to: CGPoint(x: w, y: 36))
                        brow.addQuadCurve(to: CGPoint(x: w * 0.56, y: 33), control: CGPoint(x: w * 0.78, y: 18))
                        brow.addQuadCurve(to: CGPoint(x: 0, y: 28), control: CGPoint(x: w * 0.32, y: 50))
                        brow.closeSubpath()
                        context.fill(
                            brow,
                            with: .linearGradient(
                                Gradient(colors: [pigment.opacity(0.28), pigment.opacity(0.0)]),
                                startPoint: CGPoint(x: w * 0.5, y: 0),
                                endPoint: CGPoint(x: w * 0.5, y: 52)
                            )
                        )

                        var ridge = Path()
                        ridge.move(to: CGPoint(x: 16, y: 32))
                        ridge.addQuadCurve(to: CGPoint(x: 112, y: 29), control: CGPoint(x: 64, y: 14))
                        ridge.addQuadCurve(to: CGPoint(x: w, y: 22), control: CGPoint(x: 154, y: 42))
                        context.stroke(ridge, with: .color(pigment.opacity(0.26)), lineWidth: 0.9)

                        let sun = CGRect(x: w - 42, y: 12, width: 9.5, height: 9.5)
                        context.fill(Path(ellipseIn: sun), with: .color(palette.sealRed.opacity(0.74)))
                    }
                    .frame(height: 54)
                    .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 5) {
                            rubricLine
                            titleText(maxLines: 2)
                            if !bodyCopy.isEmpty {
                                bodyText(bodyCopy, maxLines: 5)
                                    .padding(.top, 2)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack(alignment: .bottom) {
                        Text(DateText.relative(note.updatedAt))
                            .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                            .foregroundStyle(palette.inkQing)
                        Spacer()
                        CarvedCompleteSealButton(
                            isCompleted: note.isCompleted,
                            sealRed: palette.sealRed,
                            action: onToggleComplete
                        )
                    }
                }
                .padding(.horizontal, 15)
                .padding(.top, 38)
                .padding(.bottom, 12)
            }
            .frame(width: 194, height: 244)
            .overlay(
                Rectangle()
                    .strokeBorder(palette.boardBorder, lineWidth: 0.9)
            )

            // Bottom Weighted Scroll Roller with Cinnabar End-Caps (乌木地轴 · 朱砂轴首)
            ZStack {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x43494D), Color(hex: 0x16191B)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                HStack {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(palette.sealRed)
                        .frame(width: 4.5, height: 3.2)
                    Spacer()
                    RoundedRectangle(cornerRadius: 1)
                        .fill(palette.sealRed)
                        .frame(width: 4.5, height: 3.2)
                }
                .padding(.horizontal, 4)
            }
            .frame(width: 214, height: 7.5)
        }
        .padding(.vertical, 6)
    }

    // MARK: - Form 3: 宋韵海棠纨扇 (Quatrefoil Begonia Silk Palace Fan)

    private var begoniaFanForm: some View {
        let fanShape = BegoniaPalaceFanShape()
        let bodyCopy = note.cardBodyText

        return VStack(spacing: 0) {
            ZStack {
                // Silk fan face
                ZStack {
                    LinearGradient(colors: [paperTop, paperBottom], startPoint: .top, endPoint: .bottom)

                    // Faint central bamboo spine watermark (纨扇中骨暗影)
                    Rectangle()
                        .fill(pigment.opacity(0.055))
                        .frame(width: 2.2)

                    if mountainDensity != .plain {
                        Canvas { context, size in
                            let w = size.width
                            let h = size.height
                            var mt = Path()
                            mt.move(to: CGPoint(x: 0, y: h))
                            mt.addLine(to: CGPoint(x: 0, y: h * 0.72))
                            mt.addQuadCurve(
                                to: CGPoint(x: w * 0.54, y: h * 0.68),
                                control: CGPoint(x: w * 0.26, y: h * 0.50)
                            )
                            mt.addQuadCurve(
                                to: CGPoint(x: w, y: h * 0.60),
                                control: CGPoint(x: w * 0.78, y: h * 0.80)
                            )
                            mt.addLine(to: CGPoint(x: w, y: h))
                            mt.closeSubpath()
                            context.fill(
                                mt,
                                with: .linearGradient(
                                    Gradient(colors: [pigment.opacity(0.24), pigment.opacity(0.02)]),
                                    startPoint: CGPoint(x: w * 0.5, y: h * 0.54),
                                    endPoint: CGPoint(x: w * 0.5, y: h)
                                )
                            )

                            // Distant wild geese
                            for (gx, gy, span): (CGFloat, CGFloat, CGFloat) in [(w * 0.70, h * 0.56, 5.5), (w * 0.75, h * 0.52, 4.2)] {
                                var bird = Path()
                                bird.move(to: CGPoint(x: gx - span, y: gy + 1.5))
                                bird.addQuadCurve(to: CGPoint(x: gx, y: gy), control: CGPoint(x: gx - span * 0.5, y: gy - 1.5))
                                bird.addQuadCurve(to: CGPoint(x: gx + span, y: gy + 1.5), control: CGPoint(x: gx + span * 0.5, y: gy - 1.5))
                                context.stroke(bird, with: .color(pigment.opacity(0.36)), lineWidth: 0.9)
                            }
                        }
                        .allowsHitTesting(false)
                    }
                }
                .clipShape(fanShape)
                .overlay(
                    fanShape.stroke(pigment.opacity(palette.isDark ? 0.42 : 0.34), lineWidth: 1.6)
                )
                .overlay(
                    fanShape
                        .insetBy(dx: 4, dy: 4)
                        .stroke(palette.wusilanLine, lineWidth: 0.7)
                        .allowsHitTesting(false)
                )

                // Centered Palace Fan Calligraphy
                VStack(spacing: 6) {
                    Button(action: onOpenEditor) {
                        VStack(spacing: 4) {
                            Text("〔 \(group.sealCharacter) · \(group.name) 〕")
                                .font(FuJianTypography.titleFont(10.8, mode: fontMode, weight: .semibold))
                                .foregroundStyle(pigment)

                            Text(note.displayTitle)
                                .font(FuJianTypography.titleFont(fontSize.cardTitleSize + 0.8, mode: fontMode, weight: .bold))
                                .foregroundStyle(palette.inkJiao)
                                .strikethrough(note.isCompleted, color: palette.inkDan)
                                .opacity(note.isCompleted ? 0.5 : 1)
                                .multilineTextAlignment(.center)
                                .lineLimit(bodyCopy.isEmpty ? 2 : 1)

                            if !bodyCopy.isEmpty {
                                Text(bodyCopy)
                                    .font(FuJianTypography.bodyFont(fontSize.cardBodySize - 0.2, mode: fontMode))
                                    .foregroundStyle(palette.inkNong)
                                    .multilineTextAlignment(.center)
                                    .lineSpacing(2.0)
                                    .lineLimit(3)
                                    .opacity(note.isCompleted ? 0.5 : 1)
                                    .padding(.top, 2)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 8) {
                        Text(DateText.relative(note.updatedAt))
                            .font(FuJianTypography.titleFont(10, mode: fontMode))
                            .foregroundStyle(palette.inkQing)
                        CarvedCompleteSealButton(
                            isCompleted: note.isCompleted,
                            sealRed: palette.sealRed,
                            action: onToggleComplete
                        )
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 34)
                .padding(.vertical, 24)
            }
            .frame(width: 254, height: 218)

            // Short Spotted-Bamboo Palace Fan Handle & Cinnabar Knot (湘妃短竹柄与朱砂流苏结)
            VStack(spacing: 0) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x4A3B31), Color(hex: 0x261E18)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 7.5, height: 15)
                Circle()
                    .fill(palette.sealRed)
                    .frame(width: 6.5, height: 6.5)
            }
            .offset(y: -3)
        }
        .padding(.top, 6)
    }

    // MARK: - Form 4: 乌木手卷 (Classical Horizontal Handscroll with Ebony Roller & Song Brocade)

    private var ebonyHandscrollForm: some View {
        let rollerOnRight = (edge == .left)
        let bodyCopy = note.cardBodyText

        return HStack(spacing: 0) {
            if !rollerOnRight {
                ebonyRollerRod
            }

            HStack(spacing: 0) {
                if rollerOnRight {
                    songBrocadeMountingBand(onLeading: true)
                }

                // Unfurled Xuan Handscroll Painting Core
                ZStack(alignment: .topLeading) {
                    LinearGradient(colors: [paperTop, paperBottom], startPoint: .topLeading, endPoint: .bottomTrailing)

                    // Top & bottom silk mounting trims (上下牙头锦边)
                    VStack {
                        Rectangle().fill(pigment.opacity(0.18)).frame(height: 2.5)
                        Spacer()
                        Rectangle().fill(pigment.opacity(0.18)).frame(height: 2.5)
                    }
                    .allowsHitTesting(false)

                    if mountainDensity != .plain {
                        Canvas { context, size in
                            let w = size.width
                            let h = size.height
                            var far = Path()
                            far.move(to: CGPoint(x: 0, y: h))
                            far.addLine(to: CGPoint(x: 0, y: h * 0.68))
                            far.addQuadCurve(
                                to: CGPoint(x: w * 0.56, y: h * 0.62),
                                control: CGPoint(x: w * 0.28, y: h * 0.38)
                            )
                            far.addQuadCurve(
                                to: CGPoint(x: w, y: h * 0.50),
                                control: CGPoint(x: w * 0.78, y: h * 0.80)
                            )
                            far.addLine(to: CGPoint(x: w, y: h))
                            far.closeSubpath()
                            context.fill(
                                far,
                                with: .linearGradient(
                                    Gradient(colors: [pigment.opacity(0.22), pigment.opacity(0.01)]),
                                    startPoint: CGPoint(x: w * 0.5, y: h * 0.42),
                                    endPoint: CGPoint(x: w * 0.5, y: h)
                                )
                            )
                        }
                        .allowsHitTesting(false)
                    }

                    VStack(alignment: .leading, spacing: 5) {
                        HStack(alignment: .top, spacing: 8) {
                            Button(action: onOpenEditor) {
                                titleText(maxLines: bodyCopy.isEmpty ? 2 : 1)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            CarvedCompleteSealButton(
                                isCompleted: note.isCompleted,
                                sealRed: palette.sealRed,
                                action: onToggleComplete
                            )
                        }

                        Button(action: onOpenEditor) {
                            VStack(alignment: .leading, spacing: 4) {
                                if !bodyCopy.isEmpty {
                                    bodyText(bodyCopy, maxLines: 2)
                                }
                                Spacer(minLength: 0)
                                HStack(spacing: 6) {
                                    Text(DateText.relative(note.updatedAt))
                                        .font(FuJianTypography.titleFont(10, mode: fontMode))
                                        .foregroundStyle(palette.inkQing)
                                    if let dueAt = note.dueAt {
                                        Text("· \(DateText.dueShort(dueAt, isCompleted: note.isCompleted))")
                                            .font(FuJianTypography.bodyFont(10, mode: fontMode, weight: note.isOverdue ? .semibold : .regular))
                                            .foregroundStyle(note.isOverdue ? palette.sealRed : palette.inkDan)
                                    }
                                    Spacer()
                                }
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }

                if !rollerOnRight {
                    songBrocadeMountingBand(onLeading: false)
                }
            }
            .frame(height: 126)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: rollerOnRight ? 7 : 0,
                    bottomLeadingRadius: rollerOnRight ? 7 : 0,
                    bottomTrailingRadius: rollerOnRight ? 0 : 7,
                    topTrailingRadius: rollerOnRight ? 0 : 7,
                    style: .continuous
                )
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: rollerOnRight ? 7 : 0,
                    bottomLeadingRadius: rollerOnRight ? 7 : 0,
                    bottomTrailingRadius: rollerOnRight ? 0 : 7,
                    topTrailingRadius: rollerOnRight ? 0 : 7,
                    style: .continuous
                )
                .strokeBorder(palette.boardBorder, lineWidth: 0.9)
            )

            if rollerOnRight {
                ebonyRollerRod
            }
        }
        .padding(.horizontal, 5)
    }

    private var ebonyRollerRod: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x1A1D1F), Color(hex: 0x454C50), Color(hex: 0x16191B)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            VStack {
                RoundedRectangle(cornerRadius: 1)
                    .fill(palette.sealRed)
                    .frame(width: 5.5, height: 3.2)
                Spacer()
                RoundedRectangle(cornerRadius: 1)
                    .fill(palette.sealRed)
                    .frame(width: 5.5, height: 3.2)
            }
            .padding(.vertical, 3.5)
        }
        .frame(width: 9.5, height: 140)
    }

    private func songBrocadeMountingBand(onLeading: Bool) -> some View {
        HStack(spacing: 0) {
            if !onLeading {
                Rectangle().fill(palette.wusilanLine).frame(width: 0.8)
            }
            VStack(spacing: 4) {
                Circle()
                    .fill(pigment)
                    .frame(width: 4.5, height: 4.5)
                ForEach(Array(group.name), id: \.self) { ch in
                    Text(String(ch))
                        .font(FuJianTypography.titleFont(10.5, mode: fontMode, weight: .semibold))
                        .foregroundStyle(pigment)
                }
            }
            .frame(width: 26)
            .frame(maxHeight: .infinity)
            .background(pigment.opacity(palette.isDark ? 0.14 : 0.11))

            if onLeading {
                Rectangle().fill(palette.wusilanLine).frame(width: 0.8)
            }
        }
    }

    // MARK: - Shared Typography Helpers

    private var rubricLine: some View {
        HStack(spacing: 4.5) {
            Text("\(group.sealCharacter) · \(group.name)")
                .font(FuJianTypography.titleFont(10.8, mode: fontMode, weight: .semibold))
                .foregroundStyle(pigment)

            if note.isPinned {
                Text("· 镇纸")
                    .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }

            if let dueAt = note.dueAt {
                Text("· \(DateText.dueShort(dueAt, isCompleted: note.isCompleted))")
                    .font(FuJianTypography.bodyFont(10.0, mode: fontMode, weight: note.isOverdue ? .semibold : .regular))
                    .foregroundStyle(note.isOverdue ? palette.sealRed : palette.inkDan)
            } else if peekStyle == .driftingCloud {
                Text("· \(DateText.relative(note.updatedAt))")
                    .font(FuJianTypography.titleFont(10.0, mode: fontMode))
                    .foregroundStyle(palette.inkQing)
            }
        }
    }

    private func titleText(maxLines: Int) -> some View {
        Text(note.displayTitle)
            .font(FuJianTypography.titleFont(fontSize.cardTitleSize + 0.8, mode: fontMode, weight: .bold))
            .foregroundStyle(palette.inkJiao)
            .strikethrough(note.isCompleted, color: palette.inkDan)
            .opacity(note.isCompleted ? 0.48 : 1.0)
            .lineLimit(maxLines)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bodyText(_ copy: String, maxLines: Int) -> some View {
        Text(copy)
            .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
            .foregroundStyle(palette.inkNong)
            .lineSpacing(2.0)
            .lineLimit(maxLines)
            .opacity(note.isCompleted ? 0.48 : 1.0)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension Shape {
    func insetBy(dx: CGFloat, dy: CGFloat) -> some Shape {
        InsetShapeWrapper(base: self, dx: dx, dy: dy)
    }
}

private struct InsetShapeWrapper<Base: Shape>: Shape {
    let base: Base
    let dx: CGFloat
    let dy: CGFloat

    func path(in rect: CGRect) -> Path {
        base.path(in: rect.insetBy(dx: dx, dy: dy))
    }
}
