import FuJianCore
import SwiftUI

/// Renders the edge-docked Shanshui ink indicators:
/// - Default (.capsuleToTabs): Scheme C「枯笔飞白墨锋」— expressive tapered calligraphic dry-brush vertical ink strokes
///   with zero boxy frames, overdue Cinnabar drop, and whisper-quiet 16pt hollow micro-seals (`卷`, `＋`).
/// - Optional (.bookmarkTabs):「立轴层峦墨线」— upright calligraphic mountain contour lines with 1-char cliff glyph.
/// - Optional (.inkBadges):「分类墨章」— carved square category seal tiles.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .capsuleToTabs:
            feibaiBrushStrokesStrip
        case .bookmarkTabs:
            uprightMountainLinesStrip
        case .inkBadges:
            categoryBadgesStrip
        }
    }

    // MARK: - 1. Default Scheme C: Calligraphic Dry-Brush Ink Strokes (枯笔飞白墨锋)

    @ViewBuilder
    private var feibaiBrushStrokesStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.microTabGap) {
                if state.slips.isEmpty {
                    verticalFeibaiBrushStroke(
                        color: .yuanshan,
                        isOverdue: false,
                        isPinned: false,
                        isHovered: state.hoveredTabIndex == 0
                    )
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        verticalFeibaiBrushStroke(
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isPinned: item.isPinned,
                            isHovered: state.hoveredTabIndex == index
                        )
                    }
                }

                Spacer().frame(height: SeamMetrics.footerTopGap - SeamMetrics.microTabGap)
                minimalFooterSeals(vertical: true)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.microTabGap) {
                if state.slips.isEmpty {
                    horizontalFeibaiBrushStroke(
                        color: .yuanshan,
                        isOverdue: false,
                        isPinned: false,
                        isHovered: state.hoveredTabIndex == 0
                    )
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        horizontalFeibaiBrushStroke(
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isPinned: item.isPinned,
                            isHovered: state.hoveredTabIndex == index
                        )
                    }
                }

                Spacer().frame(width: SeamMetrics.footerTopGap - SeamMetrics.microTabGap)
                minimalFooterSeals(vertical: false)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func verticalFeibaiBrushStroke(
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        isHovered: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let strokeColor = resolvedBrushInk(for: color, isOverdue: isOverdue)
        let nudge: CGFloat = isHovered ? (isRight ? -2.8 : 2.8) : 0

        return Canvas { context, size in
            let h = size.height
            let cx: CGFloat = isRight ? (size.width - 5.2) : 5.2
            let feibaiX: CGFloat = isRight ? (size.width - 2.3) : 2.3
            let dotX: CGFloat = isRight ? (cx - 5.2) : (cx + 5.2)

            // Main calligraphic vertical stroke: 藏锋顿笔 -> 行笔微曲 -> 悬针出锋
            var brush = Path()
            brush.move(to: CGPoint(x: cx, y: 3.5))
            brush.addCurve(
                to: CGPoint(x: cx + (isRight ? 0.6 : -0.6), y: h * 0.46),
                control1: CGPoint(x: cx + 2.4, y: 6.0),
                control2: CGPoint(x: cx + 1.9, y: h * 0.25)
            )
            brush.addCurve(
                to: CGPoint(x: cx - (isRight ? 0.4 : -0.4), y: h - 3.0),
                control1: CGPoint(x: cx - 0.5, y: h * 0.68),
                control2: CGPoint(x: cx + 1.4, y: h * 0.86)
            )
            brush.addCurve(
                to: CGPoint(x: cx - (isRight ? 1.1 : -1.1), y: h * 0.44),
                control1: CGPoint(x: cx - 1.7, y: h * 0.84),
                control2: CGPoint(x: cx - 1.5, y: h * 0.64)
            )
            brush.addCurve(
                to: CGPoint(x: cx, y: 3.5),
                control1: CGPoint(x: cx - 0.8, y: h * 0.24),
                control2: CGPoint(x: cx - 2.1, y: 6.2)
            )
            brush.closeSubpath()

            // Subtle Xuan halo so stroke stays visible against both pitch-black terminals and pure-white browsers
            let haloColor = palette.isDark ? Color.black.opacity(0.45) : Color.white.opacity(0.65)
            context.stroke(brush, with: .color(haloColor), lineWidth: 0.9)
            context.fill(brush, with: .color(strokeColor.opacity(isHovered ? 1.0 : 0.84)))

            // Dry-brush feibai parallel hair fiber (枯笔飞白副毫)
            var feibai = Path()
            feibai.move(to: CGPoint(x: feibaiX, y: 9.5))
            feibai.addLine(to: CGPoint(x: feibaiX, y: h - 9.5))
            context.stroke(
                feibai,
                with: .color(strokeColor.opacity(isHovered ? 0.58 : 0.36)),
                style: StrokeStyle(lineWidth: 0.95, lineCap: .round, dash: [7, 3.2, 4.5, 3])
            )

            // Cinnabar drop at brush head for overdue or pinned notes (笔首一点朱砂)
            if isOverdue || isPinned {
                let r: CGFloat = isOverdue ? 2.2 : 1.7
                let dotRect = CGRect(x: dotX - r, y: 6.2, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dotRect), with: .color(palette.sealRed))
            }
        }
        .frame(width: 15, height: SeamMetrics.microTabHeight)
        .offset(x: nudge)
        .opacity(isHovered ? 1.0 : 0.80)
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalFeibaiBrushStroke(
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        isHovered: Bool
    ) -> some View {
        let isTop = state.edge == .top
        let strokeColor = resolvedBrushInk(for: color, isOverdue: isOverdue)
        let nudge: CGFloat = isHovered ? (isTop ? 2.5 : -2.5) : 0

        return Canvas { context, size in
            let w = size.width
            let cy: CGFloat = isTop ? 5.2 : (size.height - 5.2)
            let feibaiY: CGFloat = isTop ? 2.3 : (size.height - 2.3)

            var brush = Path()
            brush.move(to: CGPoint(x: 3.5, y: cy))
            brush.addCurve(
                to: CGPoint(x: w - 3.0, y: cy),
                control1: CGPoint(x: w * 0.25, y: cy + 2.1),
                control2: CGPoint(x: w * 0.75, y: cy + 1.4)
            )
            brush.addCurve(
                to: CGPoint(x: 3.5, y: cy),
                control1: CGPoint(x: w * 0.72, y: cy - 1.5),
                control2: CGPoint(x: w * 0.22, y: cy - 2.0)
            )
            brush.closeSubpath()

            context.fill(brush, with: .color(strokeColor.opacity(isHovered ? 1.0 : 0.84)))

            var feibai = Path()
            feibai.move(to: CGPoint(x: 9.5, y: feibaiY))
            feibai.addLine(to: CGPoint(x: w - 9.5, y: feibaiY))
            context.stroke(
                feibai,
                with: .color(strokeColor.opacity(0.38)),
                style: StrokeStyle(lineWidth: 0.9, lineCap: .round, dash: [7, 3.2, 4.5, 3])
            )

            if isOverdue || isPinned {
                let dotY: CGFloat = isTop ? (cy + 4.8) : (cy - 4.8)
                let dotRect = CGRect(x: 6.5, y: dotY - 2.0, width: 4.0, height: 4.0)
                context.fill(Path(ellipseIn: dotRect), with: .color(palette.sealRed))
            }
        }
        .frame(width: SeamMetrics.microHorizontalWidth, height: 15)
        .offset(y: nudge)
        .opacity(isHovered ? 1.0 : 0.80)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 2. Optional: Upright Shanshui Mountain Brush Contour Lines (立轴层峦墨线)

    @ViewBuilder
    private var uprightMountainLinesStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.ridgeGap) {
                if state.slips.isEmpty {
                    uprightMountainSegment(glyph: "浮", color: .yuanshan, isOverdue: false, isHovered: state.hoveredTabIndex == 0)
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        uprightMountainSegment(
                            glyph: item.microGlyphs.first ?? "笺",
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isHovered: state.hoveredTabIndex == index
                        )
                    }
                }
                Spacer().frame(height: SeamMetrics.footerTopGap - SeamMetrics.ridgeGap)
                minimalFooterSeals(vertical: true)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.ridgeGap) {
                ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                    horizontalFeibaiBrushStroke(
                        color: item.color,
                        isOverdue: item.isOverdue,
                        isPinned: item.isPinned,
                        isHovered: state.hoveredTabIndex == index
                    )
                    .frame(width: SeamMetrics.ridgeHorizontalWidth)
                }
                Spacer().frame(width: SeamMetrics.footerTopGap - SeamMetrics.ridgeGap)
                minimalFooterSeals(vertical: false)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func uprightMountainSegment(
        glyph: String,
        color: NoteColor,
        isOverdue: Bool,
        isHovered: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let strokeColor = resolvedBrushInk(for: color, isOverdue: isOverdue)

        return ZStack {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                let bx: CGFloat = isRight ? w : 0
                let dir: CGFloat = isRight ? -1 : 1

                var ridge = Path()
                ridge.move(to: CGPoint(x: bx + dir * 0.5, y: 5))
                ridge.addCurve(
                    to: CGPoint(x: bx + dir * 11, y: 21),
                    control1: CGPoint(x: bx + dir * 5, y: 11),
                    control2: CGPoint(x: bx + dir * 9, y: 16)
                )
                ridge.addQuadCurve(
                    to: CGPoint(x: bx + dir * 20, y: 42),
                    control: CGPoint(x: bx + dir * 13, y: 32)
                )
                ridge.addQuadCurve(
                    to: CGPoint(x: bx + dir * 0.5, y: h - 5),
                    control: CGPoint(x: bx + dir * 11, y: 49)
                )

                var wash = ridge
                wash.addLine(to: CGPoint(x: bx, y: 5))
                wash.closeSubpath()

                context.fill(
                    wash,
                    with: .linearGradient(
                        Gradient(colors: [strokeColor.opacity(0.26), strokeColor.opacity(0.02)]),
                        startPoint: CGPoint(x: bx + dir * 18, y: 8),
                        endPoint: CGPoint(x: bx, y: h - 4)
                    )
                )
                context.stroke(ridge, with: .color(strokeColor), style: StrokeStyle(lineWidth: 1.55, lineCap: .round, lineJoin: .round))
            }

            Text(glyph)
                .font(FuJianTypography.titleFont(10.8, mode: fontMode, weight: .bold))
                .foregroundStyle(isOverdue ? palette.sealRed : strokeColor)
                .offset(x: isRight ? 3 : -3)
        }
        .frame(width: 24, height: SeamMetrics.ridgeHeight)
        .offset(x: isHovered ? (isRight ? -2.5 : 2.5) : 0)
        .opacity(isHovered ? 1.0 : 0.78)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 3. Category Badges Strip (分类墨章)

    @ViewBuilder
    private var categoryBadgesStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let shape = RoundedRectangle(cornerRadius: 3.5, style: .continuous)

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: 4) {
                if state.badges.isEmpty {
                    categorySealTile(text: "浮", color: .yuanshan, hasOverdue: false, shape: shape)
                } else {
                    ForEach(state.badges) { b in
                        categorySealTile(text: b.sealCharacter, color: b.color, hasOverdue: b.hasOverdue, shape: shape)
                    }
                }
                Spacer().frame(height: 2)
                microHollowSeal(label: "＋", isCinnabar: true)
                    .padding(isRight ? .trailing : .leading, 2)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: 4) {
                if state.badges.isEmpty {
                    categorySealTile(text: "浮", color: .yuanshan, hasOverdue: false, shape: shape)
                } else {
                    ForEach(state.badges) { b in
                        categorySealTile(text: b.sealCharacter, color: b.color, hasOverdue: b.hasOverdue, shape: shape)
                    }
                }
                Spacer().frame(width: 2)
                microHollowSeal(label: "＋", isCinnabar: true)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func categorySealTile(text: String, color: NoteColor, hasOverdue: Bool, shape: RoundedRectangle) -> some View {
        let wash = palette.cardStyle(for: color)
        return Text(text)
            .font(FuJianTypography.sealFont(10.8))
            .foregroundStyle(hasOverdue ? palette.sealRed : palette.inkJiao)
            .frame(width: 21, height: 26)
            .background(wash.tabFill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(hasOverdue ? palette.sealRed : wash.border, lineWidth: 0.85))
    }

    // MARK: - Minimalist Hollow Carved Footer Micro-Seals (卷 / ＋, 15x15pt)

    @ViewBuilder
    private func minimalFooterSeals(vertical: Bool) -> some View {
        let isRight = state.edge == .right
        if vertical {
            VStack(spacing: SeamMetrics.sealButtonGap) {
                if state.overflowCount > 0 {
                    microHollowSeal(label: "+\(state.overflowCount)", isCinnabar: false)
                }
                microHollowSeal(label: state.isBoardOpen ? "收" : "卷", isCinnabar: state.isBoardOpen)
                microHollowSeal(label: "＋", isCinnabar: true)
            }
            .padding(isRight ? .trailing : .leading, 1.5)
            .opacity(state.isHovered || state.isBoardOpen ? 0.98 : 0.58)
            .animation(Theme.quickSpring, value: state.isHovered)
        } else {
            HStack(spacing: SeamMetrics.sealButtonGap) {
                if state.overflowCount > 0 {
                    microHollowSeal(label: "+\(state.overflowCount)", isCinnabar: false)
                }
                microHollowSeal(label: state.isBoardOpen ? "收" : "卷", isCinnabar: state.isBoardOpen)
                microHollowSeal(label: "＋", isCinnabar: true)
            }
            .opacity(state.isHovered || state.isBoardOpen ? 0.98 : 0.58)
            .animation(Theme.quickSpring, value: state.isHovered)
        }
    }

    private func microHollowSeal(label: String, isCinnabar: Bool) -> some View {
        let stroke = isCinnabar ? palette.sealRed : palette.inkDan
        let shape = RoundedRectangle(cornerRadius: 2.4, style: .continuous)
        return Text(label)
            .font(FuJianTypography.sealFont(label.count > 1 ? 8.2 : 9.6))
            .foregroundStyle(isCinnabar ? palette.sealRed : palette.inkNong)
            .frame(width: SeamMetrics.sealButtonExtent - 1, height: SeamMetrics.sealButtonExtent - 1)
            .background(palette.seamBg.opacity(0.75))
            .clipShape(shape)
            .overlay(shape.strokeBorder(stroke.opacity(0.85), lineWidth: 0.9))
    }

    private func resolvedBrushInk(for color: NoteColor, isOverdue: Bool) -> Color {
        if isOverdue { return palette.sealRed }
        let wash = palette.cardStyle(for: color)
        return wash.capsuleColor
    }
}
