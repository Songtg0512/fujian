import FuJianCore
import SwiftUI

/// Renders "宣纸题签耳" (brief note slips with seal + title) and "墨章扣" (compact category seal badges)
/// when docked on any of the four screen edges.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState
    let onSelectGroup: (String) -> Void
    let onOpenNote: (UUID) -> Void
    let onToggleBoard: () -> Void
    let onNewNote: () -> Void

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .titleSlips:
            slipsContent
        case .inkBadges:
            badgesContent
        case .inkStroke:
            EmptyView()
        }
    }

    // MARK: - 宣纸题签耳 (Brief Title Slips)

    @ViewBuilder
    private var slipsContent: some View {
        if state.edge.isVertical {
            VStack(alignment: state.edge == .right ? .trailing : .leading, spacing: SeamMetrics.slipSpacing) {
                if state.slips.isEmpty {
                    emptyVerticalSlip
                } else {
                    ForEach(state.slips) { item in
                        verticalSlipButton(item)
                    }
                }
                verticalFooterBar
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: state.edge == .right ? .trailing : .leading)
        } else {
            HStack(spacing: SeamMetrics.slipSpacing) {
                if state.slips.isEmpty {
                    emptyHorizontalSlip
                } else {
                    ForEach(state.slips) { item in
                        horizontalSlipButton(item)
                    }
                }
                Button(action: onToggleBoard) {
                    Text(state.isBoardOpen ? "收卷" : "展卷")
                        .font(FuJianTypography.titleFont(11, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .padding(.horizontal, 8)
                        .frame(height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(palette.seamBg)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(palette.boardBorder, lineWidth: 0.9)
                                )
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: state.edge == .top ? .top : .bottom)
        }
    }

    private func verticalSlipButton(_ item: EdgeSlipItem) -> some View {
        let wash = palette.cardStyle(for: item.color)
        let spineColor = item.isOverdue ? palette.sealRed : wash.brushStart
        let isRight = state.edge == .right

        return Button {
            onSelectGroup(item.groupID)
        } label: {
            HStack(spacing: 7) {
                if !isRight {
                    Rectangle()
                        .fill(spineColor)
                        .frame(width: 3.5)
                }

                // Category Single-Char Square Seal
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
                            Circle()
                                .fill(palette.sealRed)
                                .frame(width: 5, height: 5)
                        }
                        Text(item.subtitle)
                            .font(FuJianTypography.bodyFont(10, mode: fontMode))
                            .foregroundStyle(item.isOverdue ? palette.sealRed : palette.inkDan)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if isRight {
                    Rectangle()
                        .fill(spineColor)
                        .frame(width: 3.5)
                }
            }
            .padding(.leading, isRight ? 8 : 0)
            .padding(.trailing, isRight ? 0 : 8)
            .frame(width: SeamMetrics.slipCardWidth, height: SeamMetrics.slipCardHeight)
            .background(palette.seamBg)
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: isRight ? 7 : 0,
                    bottomLeadingRadius: isRight ? 7 : 0,
                    bottomTrailingRadius: isRight ? 0 : 7,
                    topTrailingRadius: isRight ? 0 : 7,
                    style: .continuous
                )
            )
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: isRight ? 7 : 0,
                    bottomLeadingRadius: isRight ? 7 : 0,
                    bottomTrailingRadius: isRight ? 0 : 7,
                    topTrailingRadius: isRight ? 0 : 7,
                    style: .continuous
                )
                .strokeBorder(palette.boardBorder, lineWidth: 0.85)
            )
            .shadow(color: palette.shadow.opacity(0.14), radius: 5, y: 2)
        }
        .buttonStyle(.plain)
        .help("\(item.groupName) · \(item.title)\n点击展开该卷")
    }

    private func horizontalSlipButton(_ item: EdgeSlipItem) -> some View {
        let wash = palette.cardStyle(for: item.color)
        let spineColor = item.isOverdue ? palette.sealRed : wash.brushStart

        return Button {
            onSelectGroup(item.groupID)
        } label: {
            VStack(spacing: 0) {
                if state.edge == .top {
                    Rectangle().fill(spineColor).frame(height: 3)
                }
                HStack(spacing: 5) {
                    Text(item.sealCharacter)
                        .font(FuJianTypography.sealFont(10.5))
                        .foregroundStyle(item.isOverdue ? palette.sealRed : palette.inkNong)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(item.isOverdue ? palette.sealRedWash : palette.inkWash)
                        )
                    Text(item.title)
                        .font(FuJianTypography.bodyFont(11.5, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.inkJiao)
                        .lineLimit(1)
                }
                .padding(.horizontal, 8)
                .frame(width: 140, height: 31)
                if state.edge == .bottom {
                    Rectangle().fill(spineColor).frame(height: 3)
                }
            }
            .background(palette.seamBg)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(palette.boardBorder, lineWidth: 0.85)
            )
            .shadow(color: palette.shadow.opacity(0.13), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }

    private var emptyVerticalSlip: some View {
        Button(action: onNewNote) {
            HStack(spacing: 7) {
                Text("浮")
                    .font(FuJianTypography.sealFont(11))
                    .foregroundStyle(Color(hex: 0xF7F6F1))
                    .frame(width: 20, height: 20)
                    .background(RoundedRectangle(cornerRadius: 3).fill(palette.sealRed))
                Text("研墨题新笺…")
                    .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 9)
            .frame(width: SeamMetrics.slipCardWidth, height: SeamMetrics.slipCardHeight)
            .background(palette.seamBg)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(palette.boardBorder, lineWidth: 0.85)
            )
        }
        .buttonStyle(.plain)
    }

    private var emptyHorizontalSlip: some View {
        Button(action: onNewNote) {
            HStack(spacing: 6) {
                Text("浮").font(FuJianTypography.sealFont(10.5)).foregroundStyle(palette.sealRed)
                Text("研墨题新笺").font(FuJianTypography.bodyFont(11.5, mode: fontMode)).foregroundStyle(palette.inkDan)
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(palette.seamBg)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.boardBorder, lineWidth: 0.85))
        }
        .buttonStyle(.plain)
    }

    private var verticalFooterBar: some View {
        let isRight = state.edge == .right
        return HStack(spacing: 6) {
            Button(action: onToggleBoard) {
                Text(state.isBoardOpen ? "收卷 ◂" : "展卷 · 共 \(state.activeNoteCount) 笺")
                    .font(FuJianTypography.titleFont(10.8, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.seamBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: 0.8)
                            )
                    )
            }
            .buttonStyle(.plain)

            Button(action: onNewNote) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.inkNong)
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.seamBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: 0.8)
                            )
                    )
            }
            .buttonStyle(.plain)
            .help("研墨题新笺")
        }
        .frame(width: SeamMetrics.slipCardWidth, alignment: isRight ? .trailing : .leading)
    }

    // MARK: - 墨章扣 (Compact Category Seal Badges)

    @ViewBuilder
    private var badgesContent: some View {
        let items = state.badges
        if state.edge.isVertical {
            VStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    singleSealFallbackButton
                } else {
                    ForEach(items) { badge in
                        badgeButton(badge)
                    }
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    singleSealFallbackButton
                } else {
                    ForEach(items) { badge in
                        badgeButton(badge)
                    }
                }
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func badgeButton(_ badge: EdgeBadgeItem) -> some View {
        Button {
            onSelectGroup(badge.id)
        } label: {
            ZStack(alignment: .bottomTrailing) {
                Text(badge.sealCharacter)
                    .font(FuJianTypography.sealFont(13.5))
                    .foregroundStyle(palette.inkJiao)
                    .frame(width: SeamMetrics.badgeSize, height: SeamMetrics.badgeSize)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(palette.seamBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(badge.hasOverdue ? palette.sealRed : palette.boardBorder, lineWidth: 1)
                    )
                    .shadow(color: palette.shadow.opacity(0.15), radius: 4, y: 2)

                Text("\(badge.count)")
                    .font(FuJianTypography.monoFont(9.5, weight: .bold))
                    .foregroundStyle(Color(hex: 0xF7F6F1))
                    .padding(.horizontal, 4)
                    .frame(minWidth: 15, minHeight: 15)
                    .background(
                        RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                            .fill(badge.hasOverdue ? palette.sealRed : palette.pillActiveBg)
                    )
                    .offset(x: 3, y: 3)
            }
        }
        .buttonStyle(.plain)
        .help("\(badge.name) · \(badge.count) 条待办")
    }

    private var singleSealFallbackButton: some View {
        Button(action: onToggleBoard) {
            Text("浮")
                .font(FuJianTypography.sealFont(14))
                .foregroundStyle(Color(hex: 0xF7F6F1))
                .frame(width: SeamMetrics.badgeSize, height: SeamMetrics.badgeSize)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(palette.sealRed))
                .shadow(color: palette.shadow.opacity(0.16), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .help("展开浮笺")
    }
}
