import FuJianCore
import SwiftUI

/// Clean, equal-width architectural Xuan micro-tabs flush against the physical screen edge.
/// No sideways mountain bumps, no uneven protrusions, and hovering a single micro-tab
/// highlights ONLY that micro-tab while its single Shanshui note card slides out beside it.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .capsuleToTabs:
            microTabsStrip
        case .bookmarkTabs:
            slimInkSegmentsStrip
        case .inkBadges:
            categoryBadgesStrip
        }
    }

    // MARK: - 1. Default: Equal-Width 20pt Xuan Micro-Tabs (宣纸二字微签列)

    @ViewBuilder
    private var microTabsStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.microTabGap) {
                if state.slips.isEmpty {
                    verticalMicroTab(
                        glyphs: ["浮", "笺"],
                        color: .yuanshan,
                        isOverdue: false,
                        isHovered: state.hoveredTabIndex == 0
                    )
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        verticalMicroTab(
                            glyphs: item.microGlyphs,
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isHovered: state.hoveredTabIndex == index
                        )
                    }
                }

                if state.overflowCount > 0 {
                    verticalEqualActionTile(
                        label: "+\(state.overflowCount)",
                        height: SeamMetrics.overflowButtonExtent,
                        style: .muted
                    )
                }

                verticalEqualActionTile(
                    label: state.isBoardOpen ? "收" : "匣",
                    height: SeamMetrics.boardButtonExtent,
                    style: state.isBoardOpen ? .cinnabar : .inkstone
                )

                verticalEqualActionTile(
                    label: "＋",
                    height: SeamMetrics.plusButtonExtent,
                    style: .cinnabar
                )
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.microTabGap) {
                if state.slips.isEmpty {
                    horizontalMicroTab(
                        label: "浮笺",
                        color: .yuanshan,
                        isOverdue: false,
                        isHovered: state.hoveredTabIndex == 0
                    )
                } else {
                    ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                        horizontalMicroTab(
                            label: item.microGlyphs.joined(),
                            color: item.color,
                            isOverdue: item.isOverdue,
                            isHovered: state.hoveredTabIndex == index
                        )
                    }
                }

                if state.overflowCount > 0 {
                    horizontalEqualActionTile(
                        label: "+\(state.overflowCount)",
                        width: SeamMetrics.overflowButtonExtent,
                        style: .muted
                    )
                }
                horizontalEqualActionTile(
                    label: state.isBoardOpen ? "收" : "匣",
                    width: SeamMetrics.boardButtonExtent,
                    style: state.isBoardOpen ? .cinnabar : .inkstone
                )
                horizontalEqualActionTile(
                    label: "＋",
                    width: SeamMetrics.plusButtonExtent,
                    style: .cinnabar
                )
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func verticalMicroTab(
        glyphs: [String],
        color: NoteColor,
        isOverdue: Bool,
        isHovered: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let wash = palette.cardStyle(for: color)
        let accent = isOverdue ? palette.sealRed : wash.capsuleColor
        let width: CGFloat = isHovered ? SeamMetrics.microTabThickness : (SeamMetrics.microTabThickness - 2)
        let shape = flushEdgeRect(radius: 4.5)

        return HStack(spacing: 0) {
            if !isRight {
                Rectangle().fill(accent).frame(width: 2.8)
            }

            VStack(spacing: 2) {
                if isOverdue {
                    Circle().fill(palette.sealRed).frame(width: 4, height: 4)
                }
                ForEach(Array(glyphs.enumerated()), id: \.offset) { _, ch in
                    Text(ch)
                        .font(FuJianTypography.titleFont(10.6, mode: fontMode, weight: isHovered ? .bold : .semibold))
                        .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            if isRight {
                Rectangle().fill(accent).frame(width: 2.8)
            }
        }
        .frame(width: width, height: SeamMetrics.microTabHeight)
        .background(isHovered ? wash.tabFill : wash.background.opacity(0.92))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                isOverdue ? palette.sealRed.opacity(0.75) : (isHovered ? accent : wash.border),
                lineWidth: isHovered ? 1.15 : 0.85
            )
        )
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalMicroTab(
        label: String,
        color: NoteColor,
        isOverdue: Bool,
        isHovered: Bool
    ) -> some View {
        let isTop = state.edge == .top
        let wash = palette.cardStyle(for: color)
        let accent = isOverdue ? palette.sealRed : wash.capsuleColor
        let height: CGFloat = isHovered ? SeamMetrics.microTabThickness : (SeamMetrics.microTabThickness - 2)
        let shape = flushEdgeRect(radius: 4.5)

        return VStack(spacing: 0) {
            if isTop { Rectangle().fill(accent).frame(height: 2.8) }
            Text(label)
                .font(FuJianTypography.titleFont(10.5, mode: fontMode, weight: .semibold))
                .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !isTop { Rectangle().fill(accent).frame(height: 2.8) }
        }
        .frame(width: SeamMetrics.microHorizontalWidth, height: height)
        .background(isHovered ? wash.tabFill : wash.background.opacity(0.92))
        .clipShape(shape)
        .overlay(shape.strokeBorder(isHovered ? accent : wash.border, lineWidth: isHovered ? 1.1 : 0.85))
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 2. Ultra-Slim Ink-Segment Strip (10pt 极简竹节窄条 · 悬停哪段单展哪张)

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
                    slimActionDot(label: "·", style: .muted, vertical: true, extent: 16)
                }
                slimActionDot(label: "匣", style: state.isBoardOpen ? .cinnabar : .inkstone, vertical: true, extent: 18)
                slimActionDot(label: "＋", style: .cinnabar, vertical: true, extent: 18)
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
                    slimActionDot(label: "·", style: .muted, vertical: false, extent: 16)
                }
                slimActionDot(label: "匣", style: state.isBoardOpen ? .cinnabar : .inkstone, vertical: false, extent: 18)
                slimActionDot(label: "＋", style: .cinnabar, vertical: false, extent: 18)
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

    private func slimActionDot(label: String, style: ActionTileStyle, vertical: Bool, extent: CGFloat) -> some View {
        let shape = flushEdgeRect(radius: 3)
        let bg: Color = (style == .cinnabar) ? palette.sealRed : (style == .inkstone ? palette.pillActiveBg : palette.seamBg)
        let fg: Color = (style == .muted) ? palette.inkDan : Color(hex: 0xF7F6F1)
        return Text(label)
            .font(FuJianTypography.sealFont(8.5))
            .foregroundStyle(fg)
            .frame(
                width: vertical ? SeamMetrics.slimTickThickness : extent,
                height: vertical ? extent : SeamMetrics.slimTickThickness
            )
            .background(bg)
            .clipShape(shape)
    }

    // MARK: - 3. Category Badges Strip (分类单字印)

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
                        .frame(width: SeamMetrics.microTabThickness - 2, height: 26)
                        .background(wash.tabFill)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(wash.border, lineWidth: 0.85))
                } else {
                    ForEach(state.badges) { b in
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(10.8))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: SeamMetrics.microTabThickness - 2, height: 26)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(b.hasOverdue ? palette.sealRed : wash.border, lineWidth: 0.85))
                    }
                }
                verticalEqualActionTile(label: "＋", height: 22, style: .cinnabar)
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
                        .frame(width: 26, height: SeamMetrics.microTabThickness - 2)
                        .background(wash.tabFill)
                        .clipShape(shape)
                        .overlay(shape.strokeBorder(wash.border, lineWidth: 0.85))
                } else {
                    ForEach(state.badges) { b in
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(10.8))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 26, height: SeamMetrics.microTabThickness - 2)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(wash.border, lineWidth: 0.85))
                    }
                }
                horizontalEqualActionTile(label: "＋", width: 22, style: .cinnabar)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    // MARK: - Equal-Width Action Tiles (与微签严格等宽齐整，无任何突兀错位)

    private enum ActionTileStyle {
        case muted, inkstone, cinnabar
    }

    private func verticalEqualActionTile(label: String, height: CGFloat, style: ActionTileStyle) -> some View {
        let shape = flushEdgeRect(radius: 4)
        let bg: Color
        let fg: Color
        let border: Color
        switch style {
        case .muted:
            bg = palette.seamBg
            fg = palette.inkDan
            border = palette.boardBorder
        case .inkstone:
            bg = palette.pillActiveBg
            fg = palette.pillActiveText
            border = palette.boardBorder
        case .cinnabar:
            bg = palette.sealRed
            fg = Color(hex: 0xF7F6F1)
            border = palette.sealRed
        }
        return Text(label)
            .font(FuJianTypography.sealFont(10.2))
            .foregroundStyle(fg)
            .frame(width: SeamMetrics.microTabThickness - 2, height: height)
            .background(bg)
            .clipShape(shape)
            .overlay(shape.strokeBorder(border, lineWidth: 0.85))
    }

    private func horizontalEqualActionTile(label: String, width: CGFloat, style: ActionTileStyle) -> some View {
        let shape = flushEdgeRect(radius: 4)
        let bg: Color = (style == .cinnabar) ? palette.sealRed : (style == .inkstone ? palette.pillActiveBg : palette.seamBg)
        let fg: Color = (style == .muted) ? palette.inkDan : ((style == .inkstone) ? palette.pillActiveText : Color(hex: 0xF7F6F1))
        let border: Color = (style == .cinnabar) ? palette.sealRed : palette.boardBorder
        return Text(label)
            .font(FuJianTypography.sealFont(10.2))
            .foregroundStyle(fg)
            .frame(width: width, height: SeamMetrics.microTabThickness - 2)
            .background(bg)
            .clipShape(shape)
            .overlay(shape.strokeBorder(border, lineWidth: 0.85))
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
