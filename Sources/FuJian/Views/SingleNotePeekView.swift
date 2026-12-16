import FuJianCore
import SwiftUI

/// Single-note Shanshui Xuan-paper slip pulled seamlessly out from 0px of the screen bezel
/// right over the hovered slip's slot, while all other slips stay quietly tucked at the edge.
struct SingleNotePeekView: View {
    let note: StickyNote
    let group: TagGroup
    let edge: EdgeSide
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    let mountainDensity: ShanshuiMountainDensity
    let onHover: (Bool) -> Void
    let onOpenEditor: () -> Void
    let onToggleComplete: () -> Void

    private var flushShape: UnevenRoundedRectangle {
        let r: CGFloat = 11
        switch edge {
        case .left:
            return UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 0, bottomTrailingRadius: r, topTrailingRadius: r, style: .continuous)
        case .right:
            return UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: r, bottomTrailingRadius: 0, topTrailingRadius: 0, style: .continuous)
        case .top:
            return UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: r, bottomTrailingRadius: r, topTrailingRadius: 0, style: .continuous)
        case .bottom:
            return UnevenRoundedRectangle(topLeadingRadius: r, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: r, style: .continuous)
        }
    }

    var body: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText

        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [wash.background, wash.tabFill.opacity(0.65)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            ShanshuiMountainBackdrop(
                inkColor: palette.mountainInk,
                density: mountainDensity == .plain ? .plain : .layered
            )

            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: note.isOverdue ? palette.sealRed : wash.brushStart,
                    midColor: note.isOverdue ? palette.sealRed.opacity(0.45) : wash.brushMid,
                    height: 3.2
                )

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        if note.isPinned {
                            Text("镇纸")
                                .font(FuJianTypography.titleFont(9.5, mode: fontMode))
                                .foregroundStyle(palette.inkNong)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(RoundedRectangle(cornerRadius: 3).fill(palette.inkWash))
                        }

                        Text("\(group.sealCharacter)·\(group.name)")
                            .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                            .foregroundStyle(palette.inkDan)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(RoundedRectangle(cornerRadius: 3).fill(palette.inkWash))

                        Spacer(minLength: 4)

                        Button(action: onToggleComplete) {
                            Text(note.isCompleted ? "已毕" : "完结")
                                .font(FuJianTypography.sealFont(10))
                                .tracking(1)
                                .foregroundStyle(note.isCompleted ? Color(hex: 0xF7F6F1) : palette.sealRed)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.2)
                                .background(
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(note.isCompleted ? palette.sealRed : palette.sealRedWash)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .strokeBorder(palette.sealRed.opacity(0.75), lineWidth: 0.85)
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 3.5) {
                            Text(note.displayTitle)
                                .font(FuJianTypography.titleFont(fontSize.cardTitleSize, mode: fontMode))
                                .foregroundStyle(palette.inkJiao)
                                .lineLimit(bodyCopy.isEmpty ? 2 : 1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            if !bodyCopy.isEmpty {
                                Text(bodyCopy)
                                    .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
                                    .foregroundStyle(palette.inkNong)
                                    .lineSpacing(1.4)
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Spacer(minLength: 0)

                            HStack(spacing: 5) {
                                Text(DateText.relative(note.updatedAt))
                                    .font(FuJianTypography.bodyFont(9.8, mode: fontMode))
                                    .foregroundStyle(palette.inkQing)
                                Spacer()
                                if let dueAt = note.dueAt {
                                    Text(DateText.dueShort(dueAt, isCompleted: note.isCompleted))
                                        .font(FuJianTypography.bodyFont(10, mode: fontMode, weight: note.isOverdue ? .semibold : .regular))
                                        .foregroundStyle(note.isOverdue ? palette.sealRed : palette.inkDan)
                                } else {
                                    Text("点笺研墨 ▸")
                                        .font(FuJianTypography.bodyFont(9.8, mode: fontMode))
                                        .foregroundStyle(palette.inkDan)
                                }
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.top, 7)
                .padding(.bottom, 8)
            }
        }
        .frame(width: SeamMetrics.singlePeekSize.width, height: SeamMetrics.singlePeekSize.height)
        .clipShape(flushShape)
        .overlay(
            flushShape
                .strokeBorder(note.isOverdue ? palette.sealRed.opacity(0.65) : wash.border, lineWidth: 0.95)
        )
        .overlay(
            flushShape
                .strokeBorder(palette.wusilanLine, lineWidth: 0.6)
                .padding(2.5)
                .allowsHitTesting(false)
        )
        .onHover(perform: onHover)
    }
}
