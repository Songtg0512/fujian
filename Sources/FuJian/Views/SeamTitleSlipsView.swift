import FuJianCore
import SwiftUI

/// Asymmetric hand-tucked Xuan-paper bookmark silhouette (斜倚叠翠花笺形):
/// Flush 0px against the physical screen bezel, with a graceful diagonal paper shoulder and subtle inward taper.
struct FloatingXuanSlipShape: Shape {
    let edge: EdgeSide

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height

        switch edge {
        case .right:
            let topDrop: CGFloat = 5.0
            let bottomRise: CGFloat = 2.8
            let taper: CGFloat = 1.8
            let rTop: CGFloat = 6.5
            let rBot: CGFloat = 5.5

            p.move(to: CGPoint(x: w, y: 0))
            p.addLine(to: CGPoint(x: rTop, y: topDrop))
            p.addQuadCurve(
                to: CGPoint(x: 0.4, y: topDrop + rTop),
                control: CGPoint(x: 0.2, y: topDrop + 0.4)
            )
            p.addLine(to: CGPoint(x: taper, y: h - bottomRise - rBot))
            p.addQuadCurve(
                to: CGPoint(x: taper + rBot, y: h - bottomRise),
                control: CGPoint(x: taper + 0.3, y: h - bottomRise - 0.3)
            )
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()

        case .left:
            let topDrop: CGFloat = 5.0
            let bottomRise: CGFloat = 2.8
            let taper: CGFloat = 1.8
            let rTop: CGFloat = 6.5
            let rBot: CGFloat = 5.5

            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: w - rTop, y: topDrop))
            p.addQuadCurve(
                to: CGPoint(x: w - 0.4, y: topDrop + rTop),
                control: CGPoint(x: w - 0.2, y: topDrop + 0.4)
            )
            p.addLine(to: CGPoint(x: w - taper, y: h - bottomRise - rBot))
            p.addQuadCurve(
                to: CGPoint(x: w - taper - rBot, y: h - bottomRise),
                control: CGPoint(x: w - taper - 0.3, y: h - bottomRise - 0.3)
            )
            p.addLine(to: CGPoint(x: 0, y: h))
            p.closeSubpath()

        case .top:
            let leftSlant: CGFloat = 4.5
            let rightSlant: CGFloat = 2.5
            let r: CGFloat = 6.0

            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: leftSlant, y: h - r))
            p.addQuadCurve(
                to: CGPoint(x: leftSlant + r, y: h - 0.4),
                control: CGPoint(x: leftSlant + 0.4, y: h - 0.4)
            )
            p.addLine(to: CGPoint(x: w - rightSlant - r, y: h - 1.5))
            p.addQuadCurve(
                to: CGPoint(x: w - rightSlant, y: h - 1.5 - r),
                control: CGPoint(x: w - rightSlant - 0.3, y: h - 1.5)
            )
            p.addLine(to: CGPoint(x: w, y: 0))
            p.closeSubpath()

        case .bottom:
            let leftSlant: CGFloat = 4.5
            let rightSlant: CGFloat = 2.5
            let r: CGFloat = 6.0

            p.move(to: CGPoint(x: 0, y: h))
            p.addLine(to: CGPoint(x: leftSlant, y: r))
            p.addQuadCurve(
                to: CGPoint(x: leftSlant + r, y: 0.4),
                control: CGPoint(x: leftSlant + 0.4, y: 0.4)
            )
            p.addLine(to: CGPoint(x: w - rightSlant - r, y: 1.5))
            p.addQuadCurve(
                to: CGPoint(x: w - rightSlant, y: 1.5 + r),
                control: CGPoint(x: w - rightSlant - 0.3, y: 1.5)
            )
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()
        }

        return p
    }
}

/// Cascading Shanshui floral Xuan-paper slips (山水叠翠花笺耳) tucked into the screen bezel,
/// paired with a whisper-light hollow carved colophon seal at the foot.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .capsuleToTabs:
            cascadingFloralSlipsStrip
        case .bookmarkTabs:
            slimInkSegmentsStrip
        case .inkBadges:
            categoryBadgesStrip
        }
    }

    // MARK: - 1. Default: Cascading Shanshui Floral Paper Slips (叠翠山水花笺耳)

    @ViewBuilder
    private var cascadingFloralSlipsStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: 0) {
                ZStack(alignment: isRight ? .topTrailing : .topLeading) {
                    if state.slips.isEmpty {
                        verticalFloralSlip(
                            index: 0,
                            totalCount: 1,
                            glyphs: ["浮", "笺"],
                            color: .yuanshan,
                            isOverdue: false,
                            isPinned: false,
                            isHovered: state.hoveredTabIndex == 0
                        )
                    } else {
                        ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                            verticalFloralSlip(
                                index: index,
                                totalCount: state.slips.count,
                                glyphs: item.microGlyphs,
                                color: item.color,
                                isOverdue: item.isOverdue,
                                isPinned: item.isPinned,
                                isHovered: state.hoveredTabIndex == index
                            )
                            .offset(y: CGFloat(index) * SeamMetrics.microTabStride)
                            .zIndex(state.hoveredTabIndex == index ? 50 : Double(state.slips.count - index))
                        }
                    }
                }
                .frame(
                    height: SeamMetrics.itemsStackSpan(
                        mode: .capsuleToTabs,
                        count: state.slips.count,
                        isVertical: true
                    ),
                    alignment: .top
                )

                Spacer().frame(height: SeamMetrics.colophonGap)

                verticalColophonSeal
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: 0) {
                ZStack(alignment: isTop ? .topLeading : .bottomLeading) {
                    if state.slips.isEmpty {
                        horizontalFloralSlip(
                            index: 0,
                            label: "浮笺",
                            color: .yuanshan,
                            isOverdue: false,
                            isHovered: state.hoveredTabIndex == 0
                        )
                    } else {
                        ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                            horizontalFloralSlip(
                                index: index,
                                label: item.microGlyphs.joined(),
                                color: item.color,
                                isOverdue: item.isOverdue,
                                isHovered: state.hoveredTabIndex == index
                            )
                            .offset(x: CGFloat(index) * SeamMetrics.microHorizontalStride)
                            .zIndex(state.hoveredTabIndex == index ? 50 : Double(state.slips.count - index))
                        }
                    }
                }
                .frame(
                    width: SeamMetrics.itemsStackSpan(
                        mode: .capsuleToTabs,
                        count: state.slips.count,
                        isVertical: false
                    ),
                    alignment: .leading
                )

                Spacer().frame(width: SeamMetrics.colophonGap)

                horizontalColophonSeal
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func verticalFloralSlip(
        index: Int,
        totalCount: Int,
        glyphs: [String],
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        isHovered: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let wash = palette.cardStyle(for: color)
        let pigment = isOverdue ? palette.sealRed : wash.capsuleColor
        // Organic staggered bookmark protrusion (错落进深：像真书签夹在古籍册页间的自然参差感)
        let staggerOffsets: [CGFloat] = [0, 2.2, 0.8, 2.6, 1.2]
        let stagger = totalCount > 1 ? staggerOffsets[index % staggerOffsets.count] : 0
        let baseWidth: CGFloat = SeamMetrics.microTabThickness - 5.2 - stagger
        let width: CGFloat = isHovered ? (SeamMetrics.microTabThickness - 2.5) : baseWidth
        let shape = FloatingXuanSlipShape(edge: state.edge)

        return ZStack {
            // 1. Hand-dyed Shanshui floral Xuan paper gradient (薛涛水墨设色花笺底)
            LinearGradient(
                stops: [
                    .init(color: wash.background, location: 0.0),
                    .init(color: wash.background, location: 0.52),
                    .init(color: wash.tabFill, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            // 2. Soft watercolor brush bleed at the upper shoulder (笺首破墨淡染)
            LinearGradient(
                colors: [
                    pigment.opacity(palette.isDark ? 0.24 : 0.16),
                    pigment.opacity(0.0)
                ],
                startPoint: isRight ? .topLeading : .topTrailing,
                endPoint: .center
            )

            // 3. Miniature two-layer Shanshui distant peaks painted at the foot of every slip (笺尾双层远山墨影)
            Canvas { context, size in
                let w = size.width
                let h = size.height

                var far = Path()
                far.move(to: CGPoint(x: 0, y: h))
                far.addLine(to: CGPoint(x: 0, y: h - 18))
                far.addQuadCurve(
                    to: CGPoint(x: w, y: h - 23),
                    control: CGPoint(x: w * 0.42, y: h - 29)
                )
                far.addLine(to: CGPoint(x: w, y: h))
                far.closeSubpath()
                context.fill(far, with: .color(pigment.opacity(palette.isDark ? 0.22 : 0.18)))

                var near = Path()
                near.move(to: CGPoint(x: 0, y: h))
                near.addLine(to: CGPoint(x: 0, y: h - 12))
                near.addQuadCurve(
                    to: CGPoint(x: w, y: h - 9),
                    control: CGPoint(x: w * 0.64, y: h - 19)
                )
                near.addLine(to: CGPoint(x: w, y: h))
                near.closeSubpath()
                context.fill(near, with: .color(pigment.opacity(palette.isDark ? 0.38 : 0.30)))
            }

            // 4. Tiny Cinnabar / mineral seal dot + crisp vertical Songti calligraphy
            VStack(spacing: glyphs.count >= 3 ? 1.5 : 3.0) {
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill((isOverdue || isPinned) ? palette.sealRed : pigment.opacity(0.72))
                    .frame(width: 3.8, height: 3.8)
                    .padding(.bottom, 1)

                ForEach(Array(glyphs.enumerated()), id: \.offset) { _, ch in
                    Text(ch)
                        .font(FuJianTypography.titleFont(glyphs.count >= 3 ? 10.6 : 11.4, mode: fontMode, weight: .bold))
                        .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                        .lineLimit(1)
                }

                Spacer(minLength: 9)
            }
            .padding(.top, index == 0 ? 9.5 : 12.0)
            .padding(isRight ? .trailing : .leading, 1.5)
        }
        .frame(width: width, height: SeamMetrics.microTabHeight)
        .clipShape(shape)
        .overlay(
            shape.stroke(
                isOverdue ? palette.sealRed.opacity(0.75) : (isHovered ? pigment : wash.border.opacity(0.85)),
                lineWidth: isHovered ? 1.1 : 0.75
            )
        )
        .shadow(
            color: palette.shadow.opacity(palette.isDark ? 0.42 : 0.14),
            radius: 2.6,
            x: isRight ? -1.2 : 1.2,
            y: 1.8
        )
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalFloralSlip(
        index: Int,
        label: String,
        color: NoteColor,
        isOverdue: Bool,
        isHovered: Bool
    ) -> some View {
        let wash = palette.cardStyle(for: color)
        let pigment = isOverdue ? palette.sealRed : wash.capsuleColor
        let height: CGFloat = isHovered ? (SeamMetrics.microTabThickness - 0.5) : (SeamMetrics.microTabThickness - 3.0)
        let shape = FloatingXuanSlipShape(edge: state.edge)

        return ZStack {
            LinearGradient(
                colors: [wash.background, wash.tabFill],
                startPoint: .leading,
                endPoint: .trailing
            )

            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 1)
                    .fill(isOverdue ? palette.sealRed : pigment.opacity(0.75))
                    .frame(width: 3.8, height: 3.8)
                Text(label)
                    .font(FuJianTypography.titleFont(11.0, mode: fontMode, weight: .bold))
                    .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
        }
        .frame(width: SeamMetrics.microHorizontalWidth, height: height)
        .clipShape(shape)
        .overlay(shape.stroke(isHovered ? pigment : wash.border.opacity(0.85), lineWidth: 0.8))
        .shadow(color: palette.shadow.opacity(0.13), radius: 2.2, x: 1.2, y: 1.2)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - Whisper-Light Hollow Carved Colophon Seal (押角朱文小联章 · 取代笨重黑/红方块)

    private var verticalColophonSeal: some View {
        let shape = flushEdgeRect(radius: 4.5)
        let sealStroke = palette.sealRed.opacity(palette.isDark ? 0.72 : 0.58)

        return VStack(spacing: 0) {
            if state.overflowCount > 0 {
                Text("+\(state.overflowCount)")
                    .font(FuJianTypography.monoFont(8.5, weight: .semibold))
                    .foregroundStyle(palette.inkDan)
                    .frame(width: 19, height: SeamMetrics.overflowButtonExtent)
                Rectangle()
                    .fill(sealStroke.opacity(0.45))
                    .frame(width: 11, height: 0.65)
            }

            Text(state.isBoardOpen ? "收" : "卷")
                .font(FuJianTypography.sealFont(9.6))
                .foregroundStyle(state.isBoardOpen ? palette.sealRed : palette.inkNong.opacity(0.82))
                .frame(width: 19, height: SeamMetrics.boardButtonExtent)

            Rectangle()
                .fill(sealStroke.opacity(0.5))
                .frame(width: 11, height: 0.65)

            Text("＋")
                .font(FuJianTypography.sealFont(10.5))
                .foregroundStyle(palette.sealRed)
                .frame(width: 19, height: SeamMetrics.plusButtonExtent)
        }
        .background(palette.seamBg.opacity(0.86))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(sealStroke, lineWidth: 0.85)
        )
        .opacity(state.isHovered || state.isBoardOpen ? 0.98 : 0.72)
        .animation(Theme.quickSpring, value: state.isHovered)
    }

    private var horizontalColophonSeal: some View {
        let shape = flushEdgeRect(radius: 4.5)
        let sealStroke = palette.sealRed.opacity(0.58)

        return HStack(spacing: 0) {
            if state.overflowCount > 0 {
                Text("+\(state.overflowCount)")
                    .font(FuJianTypography.monoFont(8.5, weight: .semibold))
                    .foregroundStyle(palette.inkDan)
                    .frame(width: SeamMetrics.overflowButtonExtent, height: 19)
                Rectangle().fill(sealStroke.opacity(0.45)).frame(width: 0.65, height: 11)
            }

            Text(state.isBoardOpen ? "收" : "卷")
                .font(FuJianTypography.sealFont(9.6))
                .foregroundStyle(state.isBoardOpen ? palette.sealRed : palette.inkNong.opacity(0.82))
                .frame(width: SeamMetrics.boardButtonExtent, height: 19)

            Rectangle().fill(sealStroke.opacity(0.5)).frame(width: 0.65, height: 11)

            Text("＋")
                .font(FuJianTypography.sealFont(10.5))
                .foregroundStyle(palette.sealRed)
                .frame(width: SeamMetrics.plusButtonExtent, height: 19)
        }
        .background(palette.seamBg.opacity(0.86))
        .clipShape(shape)
        .overlay(shape.strokeBorder(sealStroke, lineWidth: 0.85))
        .opacity(state.isHovered || state.isBoardOpen ? 0.98 : 0.72)
    }

    // MARK: - 2. Ultra-Slim Ink-Segment Strip (10pt 极简竹节窄条)

    @ViewBuilder
    private var slimInkSegmentsStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.slimTickGap) {
                if state.slips.isEmpty {
                    slimSegmentTile(color: .yuanshan, isOverdue: false, isHovered: state.hoveredTabIndex == 0, vertical: true)
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        slimSegmentTile(
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isHovered: state.hoveredTabIndex == index,
                            vertical: true
                        )
                    }
                }
                if state.overflowCount > 0 {
                    slimActionDot(label: "·", isCinnabar: false, vertical: true, extent: 16)
                }
                slimActionDot(label: "卷", isCinnabar: state.isBoardOpen, vertical: true, extent: 18)
                slimActionDot(label: "＋", isCinnabar: true, vertical: true, extent: 18)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.slimTickGap) {
                if state.slips.isEmpty {
                    slimSegmentTile(color: .yuanshan, isOverdue: false, isHovered: state.hoveredTabIndex == 0, vertical: false)
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        slimSegmentTile(
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isHovered: state.hoveredTabIndex == index,
                            vertical: false
                        )
                    }
                }
                if state.overflowCount > 0 {
                    slimActionDot(label: "·", isCinnabar: false, vertical: false, extent: 16)
                }
                slimActionDot(label: "卷", isCinnabar: state.isBoardOpen, vertical: false, extent: 18)
                slimActionDot(label: "＋", isCinnabar: true, vertical: false, extent: 18)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func slimSegmentTile(color: NoteColor, isOverdue: Bool, isHovered: Bool, vertical: Bool) -> some View {
        let wash = palette.cardStyle(for: color)
        let fill = isOverdue ? palette.sealRed : wash.capsuleColor
        let thickness: CGFloat = isHovered ? (SeamMetrics.slimTickThickness + 1.5) : (SeamMetrics.slimTickThickness - 1.5)
        let shape = flushEdgeRect(radius: 3.5)

        return shape
            .fill(fill.opacity(isHovered ? 1.0 : 0.82))
            .overlay(shape.strokeBorder(Color.white.opacity(palette.isDark ? 0.16 : 0.35), lineWidth: 0.5))
            .frame(
                width: vertical ? thickness : SeamMetrics.slimHorizontalWidth,
                height: vertical ? SeamMetrics.slimTickHeight : thickness
            )
            .animation(Theme.quickSpring, value: isHovered)
    }

    private func slimActionDot(label: String, isCinnabar: Bool, vertical: Bool, extent: CGFloat) -> some View {
        let shape = flushEdgeRect(radius: 3)
        return Text(label)
            .font(FuJianTypography.sealFont(8.5))
            .foregroundStyle(isCinnabar ? palette.sealRed : palette.inkDan)
            .frame(
                width: vertical ? SeamMetrics.slimTickThickness : extent,
                height: vertical ? extent : SeamMetrics.slimTickThickness
            )
            .background(palette.seamBg.opacity(0.88))
            .clipShape(shape)
            .overlay(shape.strokeBorder(isCinnabar ? palette.sealRed.opacity(0.6) : palette.boardBorder, lineWidth: 0.75))
    }

    // MARK: - 3. Category Badges Strip (分类朱文方印)

    @ViewBuilder
    private var categoryBadgesStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let shape = flushEdgeRect(radius: 4.5)

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: 4) {
                if state.badges.isEmpty {
                    let wash = palette.cardStyle(for: .yuanshan)
                    Text("浮")
                        .font(FuJianTypography.sealFont(10.8))
                        .foregroundStyle(palette.inkJiao)
                        .frame(width: 22, height: 26)
                        .background(wash.tabFill)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(wash.border, lineWidth: 0.85))
                } else {
                    ForEach(state.badges) { b in
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(10.8))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 22, height: 26)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(b.hasOverdue ? palette.sealRed : wash.border, lineWidth: 0.85))
                    }
                }
                Text("＋")
                    .font(FuJianTypography.sealFont(10.5))
                    .foregroundStyle(palette.sealRed)
                    .frame(width: 19, height: 22)
                    .background(palette.seamBg.opacity(0.88))
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(palette.sealRed.opacity(0.6), lineWidth: 0.85))
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: 4) {
                if state.badges.isEmpty {
                    let wash = palette.cardStyle(for: .yuanshan)
                    Text("浮")
                        .font(FuJianTypography.sealFont(10.8))
                        .foregroundStyle(palette.inkJiao)
                        .frame(width: 26, height: 22)
                        .background(wash.tabFill)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(wash.border, lineWidth: 0.85))
                } else {
                    ForEach(state.badges) { b in
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(10.8))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 26, height: 22)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(wash.border, lineWidth: 0.85))
                    }
                }
                Text("＋")
                    .font(FuJianTypography.sealFont(10.5))
                    .foregroundStyle(palette.sealRed)
                    .frame(width: 22, height: 19)
                    .background(palette.seamBg.opacity(0.88))
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(palette.sealRed.opacity(0.6), lineWidth: 0.85))
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func flushEdgeRect(radius: CGFloat) -> UnevenRoundedRectangle {
        switch state.edge {
        case .left:
            return UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: radius,
                topTrailingRadius: radius,
                style: .continuous
            )
        case .right:
            return UnevenRoundedRectangle(
                topLeadingRadius: radius,
                bottomLeadingRadius: radius,
                bottomTrailingRadius: 0,
                topTrailingRadius: 0,
                style: .continuous
            )
        case .top:
            return UnevenRoundedRectangle(
                topLeadingRadius: 0,
                bottomLeadingRadius: radius,
                bottomTrailingRadius: radius,
                topTrailingRadius: 0,
                style: .continuous
            )
        case .bottom:
            return UnevenRoundedRectangle(
                topLeadingRadius: radius,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: radius,
                style: .continuous
            )
        }
    }
}
