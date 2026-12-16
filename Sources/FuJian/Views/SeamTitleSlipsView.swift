import FuJianCore
import SwiftUI

/// Traditional angled book-ear trapezoid shape with smooth rounded inner corners
/// and a 100% flush bezel edge, matching classic side-bookmark sticky tabs in Shanshui style.
struct ShanshuiBookmarkTabShape: Shape {
    let edge: EdgeSide

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        guard w > 8, h > 8 else {
            p.addRect(rect)
            return p
        }

        switch edge {
        case .right:
            // Flush along right edge (x = w); tapered left profile (top slightly wider than bottom)
            let topInset: CGFloat = 0.5
            let bottomInset: CGFloat = min(4.8, w * 0.16)
            let rTop: CGFloat = 8.5
            let rBot: CGFloat = 7.5
            p.move(to: CGPoint(x: w, y: 0))
            p.addLine(to: CGPoint(x: topInset + rTop, y: 2.2))
            p.addQuadCurve(
                to: CGPoint(x: topInset, y: 2.2 + rTop),
                control: CGPoint(x: topInset, y: 2.2)
            )
            p.addLine(to: CGPoint(x: bottomInset, y: h - rBot - 1.5))
            p.addQuadCurve(
                to: CGPoint(x: bottomInset + rBot, y: h - 0.8),
                control: CGPoint(x: bottomInset, y: h - 1.0)
            )
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()

        case .left:
            // Flush along left edge (x = 0); tapered right profile
            let topEdgeX = w - 0.5
            let bottomEdgeX = w - min(4.8, w * 0.16)
            let rTop: CGFloat = 8.5
            let rBot: CGFloat = 7.5
            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: topEdgeX - rTop, y: 2.2))
            p.addQuadCurve(
                to: CGPoint(x: topEdgeX, y: 2.2 + rTop),
                control: CGPoint(x: topEdgeX, y: 2.2)
            )
            p.addLine(to: CGPoint(x: bottomEdgeX, y: h - rBot - 1.5))
            p.addQuadCurve(
                to: CGPoint(x: bottomEdgeX - rBot, y: h - 0.8),
                control: CGPoint(x: bottomEdgeX, y: h - 1.0)
            )
            p.addLine(to: CGPoint(x: 0, y: h))
            p.closeSubpath()

        case .top:
            // Flush along top edge (y = 0); tapered bottom profile
            let leftY = h - 0.5
            let rightY = h - min(4.2, h * 0.14)
            let r: CGFloat = 7.5
            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: 1.8, y: leftY - r))
            p.addQuadCurve(to: CGPoint(x: 1.8 + r, y: leftY), control: CGPoint(x: 1.8, y: leftY))
            p.addLine(to: CGPoint(x: w - r - 1.5, y: rightY))
            p.addQuadCurve(to: CGPoint(x: w - 1.0, y: rightY - r), control: CGPoint(x: w - 1.2, y: rightY))
            p.addLine(to: CGPoint(x: w, y: 0))
            p.closeSubpath()

        case .bottom:
            // Flush along bottom edge (y = h); tapered top profile
            let leftY: CGFloat = 0.5
            let rightY: CGFloat = min(4.2, h * 0.14)
            let r: CGFloat = 7.5
            p.move(to: CGPoint(x: 0, y: h))
            p.addLine(to: CGPoint(x: 1.8, y: leftY + r))
            p.addQuadCurve(to: CGPoint(x: 1.8 + r, y: leftY), control: CGPoint(x: 1.8, y: leftY))
            p.addLine(to: CGPoint(x: w - r - 1.5, y: rightY))
            p.addQuadCurve(to: CGPoint(x: w - 1.0, y: rightY + r), control: CGPoint(x: w - 1.2, y: rightY))
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()
        }
        return p
    }
}

/// Renders the three Shanshui screen-edge docked presentations:
/// 1. `capsuleToTabs` (retracted): Ultra-slim ink-capsule strip (Image 2 style, mineral Shanshui colors).
/// 2. `capsuleToTabs` (expanded) / `bookmarkTabs` (always): Cascading vertical 3-char bookmark tabs + `+N` + `匣` + `+` (Image 3 style in Shanshui Xuan-paper aesthetic).
/// 3. `inkBadges`: Category seal badges.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .capsuleToTabs:
            if state.isExpandedOnEdge {
                cascadingBookmarkTabsView
            } else {
                inkCapsuleStripView
            }
        case .bookmarkTabs:
            cascadingBookmarkTabsView
        case .inkBadges:
            if state.isExpandedOnEdge {
                expandedBadgesContent
            } else {
                retractedBadgesContent
            }
        }
    }

    // MARK: - Image 2 Style: Slim Shanshui Ink-Capsule Strip (水墨玉筹细条)

    @ViewBuilder
    private var inkCapsuleStripView: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let trackFill = palette.isDark
            ? Color(hex: 0x161B1E, opacity: 0.82)
            : Color(hex: 0x283136, opacity: 0.24)
        let dots = Array(state.capsules.prefix(14))

        if state.edge.isVertical {
            let trackShape = UnevenRoundedRectangle(
                topLeadingRadius: isRight ? 6.5 : 0,
                bottomLeadingRadius: isRight ? 6.5 : 0,
                bottomTrailingRadius: isRight ? 0 : 6.5,
                topTrailingRadius: isRight ? 0 : 6.5,
                style: .continuous
            )
            VStack(spacing: SeamMetrics.capsuleGap) {
                if dots.isEmpty {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(palette.sealRed)
                        .frame(width: SeamMetrics.capsuleDotThickness, height: SeamMetrics.capsuleDotLength + 4)
                } else {
                    ForEach(dots) { dot in
                        let fill = dot.isOverdue
                            ? palette.sealRed
                            : palette.cardStyle(for: dot.color).capsuleColor
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(fill)
                            .frame(width: SeamMetrics.capsuleDotThickness, height: SeamMetrics.capsuleDotLength)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(Color.white.opacity(palette.isDark ? 0.14 : 0.35), lineWidth: 0.45)
                            )
                    }
                }
            }
            .padding(.vertical, SeamMetrics.capsulePad)
            .frame(width: SeamMetrics.capsuleTrackThickness)
            .background(trackFill)
            .clipShape(trackShape)
            .overlay(trackShape.strokeBorder(palette.boardBorder.opacity(0.45), lineWidth: 0.7))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            let trackShape = UnevenRoundedRectangle(
                topLeadingRadius: isTop ? 0 : 6.5,
                bottomLeadingRadius: isTop ? 6.5 : 0,
                bottomTrailingRadius: isTop ? 6.5 : 0,
                topTrailingRadius: isTop ? 0 : 6.5,
                style: .continuous
            )
            HStack(spacing: SeamMetrics.capsuleGap) {
                if dots.isEmpty {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(palette.sealRed)
                        .frame(width: SeamMetrics.capsuleDotLength + 4, height: SeamMetrics.capsuleDotThickness)
                } else {
                    ForEach(dots) { dot in
                        let fill = dot.isOverdue
                            ? palette.sealRed
                            : palette.cardStyle(for: dot.color).capsuleColor
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(fill)
                            .frame(width: SeamMetrics.capsuleDotLength, height: SeamMetrics.capsuleDotThickness)
                    }
                }
            }
            .padding(.horizontal, SeamMetrics.capsulePad)
            .frame(height: SeamMetrics.capsuleTrackThickness)
            .background(trackFill)
            .clipShape(trackShape)
            .overlay(trackShape.strokeBorder(palette.boardBorder.opacity(0.45), lineWidth: 0.7))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    // MARK: - Image 3 Style: Cascading Shanshui Bookmark Tabs (古籍层叠竖排书耳)

    @ViewBuilder
    private var cascadingBookmarkTabsView: some View {
        if state.edge.isVertical {
            let isRight = state.edge == .right
            let edgeAlign: HorizontalAlignment = isRight ? .trailing : .leading
            let frameAlign: Alignment = isRight ? .trailing : .leading

            VStack(alignment: edgeAlign, spacing: SeamMetrics.controlGap) {
                // Cascading overlapping bookmark tabs
                VStack(alignment: edgeAlign, spacing: -SeamMetrics.tabOverlap) {
                    if state.slips.isEmpty {
                        verticalBookmarkTab(
                            glyphs: ["题", "新", "笺"],
                            hasEllipsis: false,
                            color: .yuanshan,
                            isOverdue: false,
                            isPinned: false,
                            index: 0,
                            isHovered: state.hoveredTabIndex == 0
                        )
                    } else {
                        ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                            verticalBookmarkTab(
                                glyphs: item.verticalGlyphs,
                                hasEllipsis: item.hasEllipsis,
                                color: item.color,
                                isOverdue: item.isOverdue,
                                isPinned: item.isPinned,
                                index: index,
                                isHovered: state.hoveredTabIndex == index
                            )
                        }
                    }
                }

                // +N overflow tab (when more active notes exist beyond visible tabs)
                if state.overflowCount > 0 {
                    verticalEdgePill(
                        text: "+\(state.overflowCount)",
                        isMono: true,
                        isAccent: false,
                        height: SeamMetrics.overflowPillExtent
                    )
                }

                // "匣" all-notes board toggle seal pill
                verticalEdgePill(
                    text: state.isBoardOpen ? "收" : "匣",
                    isMono: false,
                    isAccent: state.isBoardOpen,
                    height: SeamMetrics.boardPillExtent
                )

                // Circular "+" quick new-note button (matching bottom of Image 3)
                plusCircleButton
                    .padding(isRight ? .trailing : .leading, 1)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlign)
        } else {
            let isTop = state.edge == .top
            let vAlign: VerticalAlignment = isTop ? .top : .bottom
            let frameAlign: Alignment = isTop ? .top : .bottom

            HStack(alignment: vAlign, spacing: SeamMetrics.controlGap) {
                HStack(alignment: vAlign, spacing: -SeamMetrics.horizontalTabOverlap) {
                    if state.slips.isEmpty {
                        horizontalBookmarkTab(
                            label: "题新笺",
                            color: .yuanshan,
                            isOverdue: false,
                            index: 0,
                            isHovered: state.hoveredTabIndex == 0
                        )
                    } else {
                        ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                            let label = item.verticalGlyphs.joined() + (item.hasEllipsis ? "…" : "")
                            horizontalBookmarkTab(
                                label: label,
                                color: item.color,
                                isOverdue: item.isOverdue,
                                index: index,
                                isHovered: state.hoveredTabIndex == index
                            )
                        }
                    }
                }

                if state.overflowCount > 0 {
                    horizontalEdgePill(text: "+\(state.overflowCount)", isMono: true, isAccent: false)
                }

                horizontalEdgePill(text: state.isBoardOpen ? "收" : "匣", isMono: false, isAccent: state.isBoardOpen)

                plusCircleButton
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlign)
        }
    }

    private func verticalBookmarkTab(
        glyphs: [String],
        hasEllipsis: Bool,
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        index: Int,
        isHovered: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let wash = palette.cardStyle(for: color)
        let tabShape = ShanshuiBookmarkTabShape(edge: state.edge)
        let activeWidth = SeamMetrics.tabRestingWidth + (isHovered ? SeamMetrics.tabHoverOutset : 0)
        let strokeColor = isOverdue
            ? palette.sealRed.opacity(0.75)
            : (isHovered ? wash.capsuleColor.opacity(0.85) : wash.border)

        return ZStack {
            tabShape
                .fill(
                    LinearGradient(
                        colors: [wash.tabFill, wash.background],
                        startPoint: isRight ? .leading : .trailing,
                        endPoint: isRight ? .trailing : .leading
                    )
                )

            // Subtle Shanshui mineral pigment rim along the outer curved fold
            tabShape
                .stroke(strokeColor, lineWidth: isHovered ? 1.2 : 0.95)

            // Vertical 3-character Songti / chosen calligraphy stack
            VStack(spacing: 2) {
                if isOverdue {
                    Circle()
                        .fill(palette.sealRed)
                        .frame(width: 4.5, height: 4.5)
                        .padding(.bottom, 1)
                } else if isPinned {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(wash.capsuleColor)
                        .frame(width: 7, height: 2)
                        .padding(.bottom, 1)
                }

                ForEach(Array(glyphs.enumerated()), id: \.offset) { _, ch in
                    Text(ch)
                        .font(FuJianTypography.titleFont(12.2, mode: fontMode, weight: .semibold))
                        .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                        .frame(height: 15)
                }

                if hasEllipsis {
                    Text("⋯")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(palette.inkDan)
                        .frame(height: 8)
                }
            }
            .padding(isRight ? .leading : .trailing, 2)
        }
        .frame(width: activeWidth, height: SeamMetrics.tabHeight)
        .shadow(
            color: palette.shadow.opacity(isHovered ? 0.24 : 0.13),
            radius: isHovered ? 5 : 2.5,
            x: isRight ? -1 : 1,
            y: -1.5
        )
        .zIndex(isHovered ? 200 : Double(index + 1))
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalBookmarkTab(
        label: String,
        color: NoteColor,
        isOverdue: Bool,
        index: Int,
        isHovered: Bool
    ) -> some View {
        let isTop = state.edge == .top
        let wash = palette.cardStyle(for: color)
        let tabShape = ShanshuiBookmarkTabShape(edge: state.edge)
        let activeHeight: CGFloat = 28 + (isHovered ? 4 : 0)

        return ZStack {
            tabShape.fill(wash.tabFill)
            tabShape.stroke(isOverdue ? palette.sealRed.opacity(0.75) : wash.border, lineWidth: 0.95)

            HStack(spacing: 3) {
                if isOverdue {
                    Circle().fill(palette.sealRed).frame(width: 4.5, height: 4.5)
                }
                Text(label)
                    .font(FuJianTypography.titleFont(11.2, mode: fontMode, weight: .semibold))
                    .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
        }
        .frame(width: SeamMetrics.horizontalTabWidth, height: activeHeight)
        .shadow(color: palette.shadow.opacity(0.14), radius: 3, x: -1, y: isTop ? 1 : -1)
        .zIndex(isHovered ? 200 : Double(index + 1))
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func verticalEdgePill(
        text: String,
        isMono: Bool,
        isAccent: Bool,
        height: CGFloat
    ) -> some View {
        let isRight = state.edge == .right
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isRight ? 6.5 : 0,
            bottomLeadingRadius: isRight ? 6.5 : 0,
            bottomTrailingRadius: isRight ? 0 : 6.5,
            topTrailingRadius: isRight ? 0 : 6.5,
            style: .continuous
        )
        return Text(text)
            .font(isMono ? FuJianTypography.monoFont(10.5, weight: .bold) : FuJianTypography.sealFont(11.5))
            .foregroundStyle(isAccent ? Color(hex: 0xF7F6F1) : palette.inkJiao)
            .frame(width: SeamMetrics.tabRestingWidth - 1, height: height)
            .background(isAccent ? palette.sealRed : palette.seamBg)
            .clipShape(shape)
            .overlay(shape.strokeBorder(isAccent ? palette.sealRed : palette.boardBorder, lineWidth: 0.9))
            .shadow(color: palette.shadow.opacity(0.14), radius: 3, y: 1)
    }

    private func horizontalEdgePill(text: String, isMono: Bool, isAccent: Bool) -> some View {
        let isTop = state.edge == .top
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isTop ? 0 : 6.5,
            bottomLeadingRadius: isTop ? 6.5 : 0,
            bottomTrailingRadius: isTop ? 6.5 : 0,
            topTrailingRadius: isTop ? 0 : 6.5,
            style: .continuous
        )
        return Text(text)
            .font(isMono ? FuJianTypography.monoFont(10.5, weight: .bold) : FuJianTypography.sealFont(11.5))
            .foregroundStyle(isAccent ? Color(hex: 0xF7F6F1) : palette.inkJiao)
            .frame(width: 26, height: 27)
            .background(isAccent ? palette.sealRed : palette.seamBg)
            .clipShape(shape)
            .overlay(shape.strokeBorder(isAccent ? palette.sealRed : palette.boardBorder, lineWidth: 0.9))
            .shadow(color: palette.shadow.opacity(0.14), radius: 3, y: 1)
    }

    private var plusCircleButton: some View {
        ZStack {
            Circle()
                .fill(palette.seamBg)
            Circle()
                .strokeBorder(palette.boardBorder, lineWidth: 0.95)
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.inkJiao)
        }
        .frame(width: SeamMetrics.plusCircleSize, height: SeamMetrics.plusCircleSize)
        .shadow(color: palette.shadow.opacity(0.16), radius: 3.5, y: 1.5)
    }

    // MARK: - Mode 3: Category Seal Badges (分类墨章扣)

    @ViewBuilder
    private var retractedBadgesContent: some View {
        let items = state.badges
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        if state.edge.isVertical {
            VStack(spacing: 4) {
                if items.isEmpty {
                    verticalEdgePill(text: "浮", isMono: false, isAccent: true, height: 28)
                } else {
                    ForEach(items) { b in
                        let shape = UnevenRoundedRectangle(
                            topLeadingRadius: isRight ? 5.5 : 0,
                            bottomLeadingRadius: isRight ? 5.5 : 0,
                            bottomTrailingRadius: isRight ? 0 : 5.5,
                            topTrailingRadius: isRight ? 0 : 5.5,
                            style: .continuous
                        )
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(11))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 22, height: 28)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.strokeBorder(b.hasOverdue ? palette.sealRed : wash.border, lineWidth: 0.85))
                    }
                }
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(spacing: 4) {
                if items.isEmpty {
                    horizontalEdgePill(text: "浮", isMono: false, isAccent: true)
                } else {
                    ForEach(items) { b in
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(11))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 28, height: 22)
                            .background(wash.tabFill)
                            .clipShape(RoundedRectangle(cornerRadius: 4.5))
                            .overlay(RoundedRectangle(cornerRadius: 4.5).strokeBorder(wash.border, lineWidth: 0.85))
                    }
                }
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    @ViewBuilder
    private var expandedBadgesContent: some View {
        let items = state.badges
        if state.edge.isVertical {
            VStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    expandedSingleSealBadge
                } else {
                    ForEach(items) { badge in expandedBadgeTile(badge) }
                }
            }
            .padding(SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    expandedSingleSealBadge
                } else {
                    ForEach(items) { badge in expandedBadgeTile(badge) }
                }
            }
            .padding(SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func expandedBadgeTile(_ badge: EdgeBadgeItem) -> some View {
        let wash = palette.cardStyle(for: badge.color)
        return ZStack(alignment: .bottomTrailing) {
            Text(badge.sealCharacter)
                .font(FuJianTypography.sealFont(13))
                .foregroundStyle(palette.inkJiao)
                .frame(width: SeamMetrics.badgeSize, height: SeamMetrics.badgeSize)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(wash.tabFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(badge.hasOverdue ? palette.sealRed : wash.border, lineWidth: 1)
                )
                .shadow(color: palette.shadow.opacity(0.16), radius: 3.5, y: 1.5)

            Text("\(badge.count)")
                .font(FuJianTypography.monoFont(9.5, weight: .bold))
                .foregroundStyle(Color(hex: 0xF7F6F1))
                .padding(.horizontal, 3.5)
                .frame(minWidth: 14, minHeight: 14)
                .background(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(badge.hasOverdue ? palette.sealRed : palette.pillActiveBg)
                )
                .offset(x: 2, y: 2)
        }
    }

    private var expandedSingleSealBadge: some View {
        Text("浮")
            .font(FuJianTypography.sealFont(13.5))
            .foregroundStyle(Color(hex: 0xF7F6F1))
            .frame(width: SeamMetrics.badgeSize, height: SeamMetrics.badgeSize)
            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(palette.sealRed))
    }
}
