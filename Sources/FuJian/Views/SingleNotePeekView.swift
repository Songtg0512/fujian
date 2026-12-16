import FuJianCore
import SwiftUI

/// Floating single-note Shanshui album leaf that slides out right beside the ONE hovered edge tab,
/// while all other edge tabs stay quietly tucked at the screen bezel.
struct SingleNotePeekView: View {
    let note: StickyNote
    let group: TagGroup
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    let mountainDensity: ShanshuiMountainDensity
    let onHover: (Bool) -> Void
    let onOpenEditor: () -> Void
    let onToggleComplete: () -> Void

    var body: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText

        ZStack(alignment: .topLeading) {
            wash.background
            ShanshuiMountainBackdrop(
                inkColor: palette.mountainInk,
                density: mountainDensity == .plain ? .plain : .layered
            )

            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: note.isOverdue ? palette.sealRed : wash.brushStart,
                    midColor: note.isOverdue ? palette.sealRed.opacity(0.45) : wash.brushMid,
                    height: 3.5
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        if note.isPinned {
                            Text("镇纸")
                                .font(FuJianTypography.titleFont(9.8, mode: fontMode))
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
                            HStack(spacing: 3) {
                                Image(systemName: note.isCompleted ? "checkmark.square.fill" : "square")
                                    .font(.system(size: 10.5, weight: .medium))
                                Text(note.isCompleted ? "已毕" : "完结")
                                    .font(FuJianTypography.titleFont(10.5, mode: fontMode))
                            }
                            .foregroundStyle(note.isCompleted ? palette.sealRed : palette.inkNong)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(note.isCompleted ? palette.sealRedWash : palette.seamBg.opacity(0.85))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(
                                        note.isCompleted ? palette.sealRed.opacity(0.7) : palette.boardBorder,
                                        lineWidth: 0.8
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(note.displayTitle)
                                .font(FuJianTypography.titleFont(fontSize.cardTitleSize, mode: fontMode))
                                .foregroundStyle(palette.inkJiao)
                                .lineLimit(bodyCopy.isEmpty ? 2 : 1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            if !bodyCopy.isEmpty {
                                Text(bodyCopy)
                                    .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
                                    .foregroundStyle(palette.inkNong)
                                    .lineSpacing(1.5)
                                    .lineLimit(2)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Spacer(minLength: 0)

                            HStack(spacing: 5) {
                                Text(DateText.relative(note.updatedAt))
                                    .font(FuJianTypography.bodyFont(10, mode: fontMode))
                                    .foregroundStyle(palette.inkQing)
                                Spacer()
                                if let dueAt = note.dueAt {
                                    Text(DateText.dueShort(dueAt, isCompleted: note.isCompleted))
                                        .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: note.isOverdue ? .semibold : .regular))
                                        .foregroundStyle(note.isOverdue ? palette.sealRed : palette.inkDan)
                                } else {
                                    Text("点击研墨编辑 ▸")
                                        .font(FuJianTypography.bodyFont(10, mode: fontMode))
                                        .foregroundStyle(palette.inkDan)
                                }
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 9)
            }
        }
        .frame(width: SeamMetrics.singlePeekSize.width, height: SeamMetrics.singlePeekSize.height)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(note.isOverdue ? palette.sealRed.opacity(0.65) : wash.border, lineWidth: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(palette.wusilanLine, lineWidth: 0.65)
                .padding(2.5)
                .allowsHitTesting(false)
        )
        .onHover(perform: onHover)
    }
}
