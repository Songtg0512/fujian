import FuJianCore
import SwiftUI

/// Renders flush-edge auto-retracting bookmark tabs:
/// - Resting (`!state.isExpandedOnEdge`): tucks into the screen bezel as a slim 20-22pt micro-tab strip
///   showing only the category seal/icon + ink spine + overdue cinnabar dot (never blocks IDE sidebars).
/// - Hovered (`state.isExpandedOnEdge`): slides smoothly out from the edge to reveal brief note titles.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .titleSlips:
            if state.isExpandedOnEdge {
                expandedSlipsContent
            } else {
                retractedSlipsContent
            }
        case .inkBadges:
            if state.isExpandedOnEdge {
                expandedBadgesContent
            } else {
                retractedBadgesContent
            }
        case .inkStroke:
            EmptyView()
        }
    }

    // MARK: - 1A. Retracted Micro-Slips (平时静默贴边缩回态：22pt 极窄书口微签)

    @ViewBuilder
    private var retractedSlipsContent: some View {
        if state.edge.isVertical {
            let isRight = state.edge == .right
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.retractedGap) {
                if state.slips.isEmpty {
                    retractedVerticalMicroTab(
                        seal: "浮",
                        spineColor: palette.sealRed,
                        isOverdue: false,
                        isSealSolid: true
                    )
                } else {
                    ForEach(state.slips) { item in
                        let wash = palette.cardStyle(for: item.color)
                        retractedVerticalMicroTab(
                            seal: item.sealCharacter,
                            spineColor: item.isOverdue ? palette.sealRed : wash.brushStart,
                            isOverdue: item.isOverdue,
                            isSealSolid: false
                        )
                    }
                }
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            let isTop = state.edge == .top
            HStack(spacing: SeamMetrics.retractedGap) {
                if state.slips.isEmpty {
                    retractedHorizontalMicroTab(label: "浮笺", spineColor: palette.sealRed, isOverdue: false)
                } else {
                    ForEach(state.slips) { item in
                        let wash = palette.cardStyle(for: item.color)
                        let short = String(item.title.prefix(3))
                        retractedHorizontalMicroTab(
                            label: "\(item.sealCharacter)·\(short)",
                            spineColor: item.isOverdue ? palette.sealRed : wash.brushStart,
                            isOverdue: item.isOverdue
                        )
                    }
                }
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func retractedVerticalMicroTab(
        seal: String,
        spineColor: Color,
        isOverdue: Bool,
        isSealSolid: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isRight ? 6 : 0,
            bottomLeadingRadius: isRight ? 6 : 0,
            bottomTrailingRadius: isRight ? 0 : 6,
            topTrailingRadius: isRight ? 0 : 6,
            style: .continuous
        )
        return ZStack(alignment: isRight ? .topLeading : .topTrailing) {
            HStack(spacing: 0) {
                if !isRight {
                    Rectangle().fill(spineColor).frame(width: 3)
                }
                Text(seal)
                    .font(FuJianTypography.sealFont(11))
                    .foregroundStyle(isSealSolid ? Color(hex: 0xF7F6F1) : (isOverdue ? palette.sealRed : palette.inkJiao))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if isRight {
                    Rectangle().fill(spineColor).frame(width: 3)
                }
            }
            .frame(width: SeamMetrics.retractedThickness, height: SeamMetrics.retractedSlipSpan)
            .background(isSealSolid ? palette.sealRed.opacity(0.90) : palette.seamBg.opacity(0.84))
            .clipShape(shape)
            .overlay(shape.strokeBorder(palette.boardBorder, lineWidth: 0.8))

            if isOverdue {
                Circle()
                    .fill(palette.sealRed)
                    .frame(width: 5.5, height: 5.5)
                    .offset(x: isRight ? 2 : -2, y: 2)
            }
        }
    }

    private func retractedHorizontalMicroTab(
        label: String,
        spineColor: Color,
        isOverdue: Bool
    ) -> some View {
        let isTop = state.edge == .top
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isTop ? 0 : 6,
            bottomLeadingRadius: isTop ? 6 : 0,
            bottomTrailingRadius: isTop ? 6 : 0,
            topTrailingRadius: isTop ? 0 : 6,
            style: .continuous
        )
        return VStack(spacing: 0) {
            if isTop { Rectangle().fill(spineColor).frame(height: 2.5) }
            HStack(spacing: 3) {
                if isOverdue {
                    Circle().fill(palette.sealRed).frame(width: 5, height: 5)
                }
                Text(label)
                    .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                    .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                    .lineLimit(1)
            }
            .frame(width: SeamMetrics.retractedHorizontalSpan, height: SeamMetrics.retractedThickness - 2.5)
            if !isTop { Rectangle().fill(spineColor).frame(height: 2.5) }
        }
        .background(palette.seamBg.opacity(0.84))
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.boardBorder, lineWidth: 0.8))
    }

    // MARK: - 1B. Expanded Slips Drawer (鼠标触边滑出预览态)

    @ViewBuilder
    private var expandedSlipsContent: some View {
        if state.edge.isVertical {
            let isRight = state.edge == .right
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.slipSpacing) {
                if state.slips.isEmpty {
                    expandedEmptyVerticalSlip
                } else {
                    ForEach(state.slips) { item in
                        expandedVerticalSlipCard(item)
                    }
                }
                expandedVerticalFooter
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            let isTop = state.edge == .top
            HStack(spacing: SeamMetrics.slipSpacing) {
                if state.slips.isEmpty {
                    expandedEmptyHorizontalSlip
                } else {
                    ForEach(state.slips) { item in
                        expandedHorizontalSlipCard(item)
                    }
                }
                Text(state.isBoardOpen ? "收卷" : "展卷")
                    .font(FuJianTypography.titleFont(11, mode: fontMode))
                    .foregroundStyle(palette.inkNong)
                    .frame(width: 56, height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.seamBg)
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(palette.boardBorder, lineWidth: 0.85))
                    )
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func expandedVerticalSlipCard(_ item: EdgeSlipItem) -> some View {
        let wash = palette.cardStyle(for: item.color)
        let spineColor = item.isOverdue ? palette.sealRed : wash.brushStart
        let isRight = state.edge == .right
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isRight ? 7 : 0,
            bottomLeadingRadius: isRight ? 7 : 0,
            bottomTrailingRadius: isRight ? 0 : 7,
            topTrailingRadius: isRight ? 0 : 7,
            style: .continuous
        )

        return HStack(spacing: 6) {
            if !isRight {
                Rectangle().fill(spineColor).frame(width: 3.5)
            }
            if isRight {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkQing)
                    .frame(width: 22)
            }

            Text(item.sealCharacter)
                .font(FuJianTypography.sealFont(11))
                .foregroundStyle(item.isOverdue ? palette.sealRed : palette.inkNong)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(item.isOverdue ? palette.sealRedWash : palette.inkWash)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .strokeBorder(item.isOverdue ? palette.sealRed.opacity(0.65) : palette.boardBorder, lineWidth: 0.8)
                )

            VStack(alignment: .leading, spacing: 1.5) {
                Text(item.title)
                    .font(FuJianTypography.bodyFont(11.5, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.inkJiao)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    if item.isOverdue {
                        Circle().fill(palette.sealRed).frame(width: 5, height: 5)
                    }
                    Text(item.subtitle)
                        .font(FuJianTypography.bodyFont(10, mode: fontMode))
                        .foregroundStyle(item.isOverdue ? palette.sealRed : palette.inkDan)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if !isRight {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.inkQing)
                    .frame(width: 22)
            }
            if isRight {
                Rectangle().fill(spineColor).frame(width: 3.5)
            }
        }
        .padding(.leading, isRight ? 4 : 0)
        .padding(.trailing, isRight ? 0 : 4)
        .frame(width: SeamMetrics.slipCardWidth, height: SeamMetrics.slipCardHeight)
        .background(palette.seamBg)
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.boardBorder, lineWidth: 0.85))
        .shadow(color: palette.shadow.opacity(0.16), radius: 5, y: 2)
    }

    private func expandedHorizontalSlipCard(_ item: EdgeSlipItem) -> some View {
        let wash = palette.cardStyle(for: item.color)
        let spineColor = item.isOverdue ? palette.sealRed : wash.brushStart
        return VStack(spacing: 0) {
            if state.edge == .top { Rectangle().fill(spineColor).frame(height: 3) }
            HStack(spacing: 5) {
                Text(item.sealCharacter)
                    .font(FuJianTypography.sealFont(10.5))
                    .foregroundStyle(item.isOverdue ? palette.sealRed : palette.inkNong)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(RoundedRectangle(cornerRadius: 2.5).fill(palette.inkWash))
                Text(item.title)
                    .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.inkJiao)
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
            .frame(width: SeamMetrics.slipHorizontalWidth, height: 27)
            if state.edge == .bottom { Rectangle().fill(spineColor).frame(height: 3) }
        }
        .background(palette.seamBg)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.boardBorder, lineWidth: 0.85))
    }

    private var expandedEmptyVerticalSlip: some View {
        HStack(spacing: 7) {
            Text("浮")
                .font(FuJianTypography.sealFont(11))
                .foregroundStyle(Color(hex: 0xF7F6F1))
                .frame(width: 20, height: 20)
                .background(RoundedRectangle(cornerRadius: 3).fill(palette.sealRed))
            Text("点击题写新笺…")
                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 9)
        .frame(width: SeamMetrics.slipCardWidth, height: SeamMetrics.slipCardHeight)
        .background(palette.seamBg)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.boardBorder, lineWidth: 0.85))
    }

    private var expandedEmptyHorizontalSlip: some View {
        HStack(spacing: 6) {
            Text("浮").font(FuJianTypography.sealFont(10.5)).foregroundStyle(palette.sealRed)
            Text("研墨题新笺").font(FuJianTypography.bodyFont(11.2, mode: fontMode)).foregroundStyle(palette.inkDan)
        }
        .frame(width: SeamMetrics.slipHorizontalWidth, height: 30)
        .background(palette.seamBg)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.boardBorder, lineWidth: 0.85))
    }

    private var expandedVerticalFooter: some View {
        let isRight = state.edge == .right
        return HStack(spacing: 6) {
            if isRight {
                plusPill
                togglePill
            } else {
                togglePill
                plusPill
            }
        }
        .frame(width: SeamMetrics.slipCardWidth, height: SeamMetrics.footerHeight, alignment: isRight ? .trailing : .leading)
    }

    private var togglePill: some View {
        Text(state.isBoardOpen ? "收卷 ◂" : "展卷 · 共 \(state.activeNoteCount) 笺")
            .font(FuJianTypography.titleFont(10.8, mode: fontMode))
            .foregroundStyle(palette.inkDan)
            .frame(maxWidth: .infinity)
            .frame(height: SeamMetrics.footerHeight)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(palette.seamBg)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(palette.boardBorder, lineWidth: 0.8))
            )
    }

    private var plusPill: some View {
        Image(systemName: "plus")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(palette.inkNong)
            .frame(width: 28, height: SeamMetrics.footerHeight)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(palette.seamBg)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(palette.boardBorder, lineWidth: 0.8))
            )
    }

    // MARK: - 2. 墨章扣 (Retracted 20pt Flush Seal vs Expanded 34pt Badge)

    @ViewBuilder
    private var retractedBadgesContent: some View {
        let items = state.badges
        if state.edge.isVertical {
            let isRight = state.edge == .right
            VStack(spacing: SeamMetrics.retractedGap) {
                if items.isEmpty {
                    retractedVerticalMicroTab(seal: "浮", spineColor: palette.sealRed, isOverdue: false, isSealSolid: true)
                } else {
                    ForEach(items) { b in
                        let shape = UnevenRoundedRectangle(
                            topLeadingRadius: isRight ? 5 : 0,
                            bottomLeadingRadius: isRight ? 5 : 0,
                            bottomTrailingRadius: isRight ? 0 : 5,
                            topTrailingRadius: isRight ? 0 : 5,
                            style: .continuous
                        )
                        ZStack(alignment: isRight ? .topLeading : .topTrailing) {
                            Text(b.sealCharacter)
                                .font(FuJianTypography.sealFont(10.5))
                                .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                                .frame(width: 20, height: 28)
                                .background(palette.seamBg.opacity(0.84))
                                .clipShape(shape)
                                .overlay(shape.strokeBorder(palette.boardBorder, lineWidth: 0.8))
                            if b.hasOverdue {
                                Circle().fill(palette.sealRed).frame(width: 5, height: 5).offset(x: isRight ? 1.5 : -1.5, y: 1.5)
                            }
                        }
                    }
                }
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            let isTop = state.edge == .top
            HStack(spacing: SeamMetrics.retractedGap) {
                if items.isEmpty {
                    Text("浮").font(FuJianTypography.sealFont(10.5)).foregroundStyle(palette.sealRed)
                        .frame(width: 28, height: 20).background(palette.seamBg.opacity(0.85)).clipShape(RoundedRectangle(cornerRadius: 4))
                } else {
                    ForEach(items) { b in
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(10.5))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 28, height: 20)
                            .background(palette.seamBg.opacity(0.84))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(palette.boardBorder, lineWidth: 0.8))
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
                    ForEach(items) { badge in
                        expandedBadgeTile(badge)
                    }
                }
            }
            .padding(SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    expandedSingleSealBadge
                } else {
                    ForEach(items) { badge in
                        expandedBadgeTile(badge)
                    }
                }
            }
            .padding(SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func expandedBadgeTile(_ badge: EdgeBadgeItem) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Text(badge.sealCharacter)
                .font(FuJianTypography.sealFont(13))
                .foregroundStyle(palette.inkJiao)
                .frame(width: SeamMetrics.badgeSize, height: SeamMetrics.badgeSize)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(palette.seamBg))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(badge.hasOverdue ? palette.sealRed : palette.boardBorder, lineWidth: 1)
                )
                .shadow(color: palette.shadow.opacity(0.16), radius: 4, y: 2)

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
