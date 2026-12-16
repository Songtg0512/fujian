import FuJianCore
import SwiftUI

struct NoteCardView: View {
    let note: StickyNote
    let group: TagGroup
    let allGroups: [TagGroup]
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    let isHovered: Bool

    let onHover: (Bool) -> Void
    let onOpen: () -> Void
    let onToggleComplete: () -> Void
    let onTogglePin: () -> Void
    let onSelectGroup: (String) -> Void
    let onSelectColor: (NoteColor) -> Void
    let onSetDue: (Date?) -> Void
    let onDelete: () -> Void
    let onDragBegan: () -> Void
    let onDragMoved: (CGPoint) -> CardDropTarget
    let onDragEnded: (CGPoint, Bool) -> Void

    var body: some View {
        NoteCardAlbumLeaf(
            note: note,
            group: group,
            palette: palette,
            fontMode: fontMode,
            fontSize: fontSize,
            onToggleComplete: onToggleComplete
        )
        .frame(width: BoardMetrics.cardWidth, height: BoardMetrics.cardHeight)
        .scaleEffect(isHovered ? 1.012 : 1.0)
        .shadow(
            color: palette.shadow.opacity(isHovered ? 0.18 : 0.07),
            radius: isHovered ? 12 : 5,
            y: isHovered ? 5 : 2
        )
        .overlay {
            NoteCardDragSurface(
                noteID: note.id,
                palette: palette,
                fontMode: fontMode,
                image: { armed in
                    ImageRenderer(
                        content: NoteCardDragGhost(
                            note: note,
                            group: group,
                            palette: palette,
                            fontMode: fontMode,
                            fontSize: fontSize,
                            armed: armed
                        )
                    ).nsImage
                },
                onOpen: onOpen,
                onDragBegan: onDragBegan,
                onDragMoved: onDragMoved,
                onDragEnded: onDragEnded
            )
        }
        .onHover(perform: onHover)
        .contextMenu {
            Button(action: onToggleComplete) {
                Label(
                    note.isCompleted ? "撤回为待办" : "落印「已毕」",
                    systemImage: note.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.seal"
                )
            }
            Button(action: onOpen) {
                Label("研墨题写", systemImage: "square.and.pencil")
            }
            Button(action: onTogglePin) {
                Label(note.isPinned ? "撤去镇纸置顶" : "镇纸置顶", systemImage: "pin")
            }

            Menu {
                ForEach(allGroups) { candidate in
                    Button {
                        onSelectGroup(candidate.id)
                    } label: {
                        Text("\(candidate.sealCharacter) · \(candidate.name)" + (candidate.id == group.id ? " ✓" : ""))
                    }
                }
            } label: {
                Label("归入卷宗", systemImage: "folder")
            }

            Menu {
                ForEach(NoteColor.allCases, id: \.self) { candidate in
                    Button {
                        onSelectColor(candidate)
                    } label: {
                        Text(candidate.displayName + (candidate == note.color ? " ✓" : ""))
                    }
                }
            } label: {
                Label("水墨设色", systemImage: "paintpalette")
            }

            Menu {
                Button("1 小时后") {
                    onSetDue(Date().addingTimeInterval(3600))
                }
                Button("明日 9:00") {
                    let cal = Calendar.current
                    let tomorrow = cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                    onSetDue(cal.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow) ?? tomorrow)
                }
                if note.dueAt != nil {
                    Divider()
                    Button("清除提醒") { onSetDue(nil) }
                }
            } label: {
                Label("提醒时辰", systemImage: "clock")
            }

            Divider()
            Button(role: .destructive, action: onDelete) {
                Label("删除便笺", systemImage: "trash")
            }
        }
    }
}

/// Upright Xuan-paper album leaf shared by the board card and drag snapshot.
struct NoteCardAlbumLeaf: View {
    let note: StickyNote
    let group: TagGroup
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    var onToggleComplete: (() -> Void)? = nil

    var body: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText
        let isEmpty = note.title.isEmpty && bodyCopy.isEmpty

        VStack(alignment: .leading, spacing: 0) {
            InkBrushTopBar(
                startColor: note.isCompleted ? palette.inkQing : wash.brushStart,
                midColor: note.isCompleted ? palette.inkQing.opacity(0.5) : wash.brushMid,
                height: 3.5
            )

            VStack(alignment: .leading, spacing: 5) {
                // Top metadata & 1-click completion control
                HStack(spacing: 5) {
                    if note.isPinned && !note.isCompleted {
                        Text("镇纸")
                            .font(FuJianTypography.titleFont(9.8, mode: fontMode))
                            .foregroundStyle(palette.inkNong)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(palette.inkWash)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                                            .strokeBorder(palette.boardBorder, lineWidth: 0.7)
                                    )
                            )
                    }

                    Text("\(group.sealCharacter)·\(group.name)")
                        .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(palette.inkWash)
                        )

                    Spacer(minLength: 4)

                    // 1-Click Quick Completion Button (需求 3)
                    Button {
                        onToggleComplete?()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: note.isCompleted ? "checkmark.square.fill" : "square")
                                .font(.system(size: 10.5, weight: .medium))
                            Text(note.isCompleted ? "已毕" : "完结")
                                .font(FuJianTypography.titleFont(10.5, mode: fontMode))
                        }
                        .foregroundStyle(note.isCompleted ? palette.sealRed : palette.inkDan)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(note.isCompleted ? palette.sealRedWash : palette.inkWash.opacity(0.6))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(
                                    note.isCompleted ? palette.sealRed.opacity(0.65) : palette.boardBorder,
                                    lineWidth: 0.8
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .help(note.isCompleted ? "点击撤回为待办" : "单击落印「已毕」")
                }

                // Title & Body Hierarchy
                if isEmpty {
                    Text("轻点宣笺，研墨题写…")
                        .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
                        .foregroundStyle(palette.inkQing)
                        .padding(.top, 4)
                } else {
                    Text(note.displayTitle)
                        .font(FuJianTypography.titleFont(fontSize.cardTitleSize, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                        .strikethrough(note.isCompleted, color: palette.inkDan)
                        .lineLimit(bodyCopy.isEmpty ? 2 : 1)

                    if !bodyCopy.isEmpty {
                        Text(bodyCopy)
                            .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
                            .foregroundStyle(palette.inkNong)
                            .lineSpacing(1.5)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                // Footer
                HStack(spacing: 5) {
                    Text(DateText.relative(note.updatedAt))
                        .font(FuJianTypography.bodyFont(10, mode: fontMode))
                        .foregroundStyle(palette.inkQing)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    if let dueAt = note.dueAt {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(note.isOverdue ? palette.sealRed : palette.inkDan)
                                .frame(width: 4.5, height: 4.5)
                            Text(DateText.dueShort(dueAt, isCompleted: note.isCompleted))
                                .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: note.isOverdue ? .semibold : .regular))
                                .foregroundStyle(note.isOverdue ? palette.sealRed : palette.inkDan)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 8)
        }
        .frame(width: BoardMetrics.cardWidth, height: BoardMetrics.cardHeight, alignment: .topLeading)
        .background(wash.background)
        .overlay(alignment: .bottomTrailing) {
            if note.isCompleted {
                XilingSealStamp(
                    text: "已毕",
                    variant: .redCut,
                    fontSize: 10.5,
                    rotation: -6,
                    sealColor: palette.sealRed
                )
                .padding(.trailing, 10)
                .padding(.bottom, 24)
            } else if note.isOverdue {
                XilingSealStamp(
                    text: "逾时",
                    variant: .redCut,
                    fontSize: 10,
                    rotation: -7,
                    sealColor: palette.sealRed
                )
                .padding(.trailing, 10)
                .padding(.bottom, 24)
            }
        }
        .opacity(note.isCompleted ? 0.68 : 1.0)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(wash.border, lineWidth: 1)
        )
    }
}

struct NoteCardDragGhost: View {
    let note: StickyNote
    let group: TagGroup
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    var armed: Bool = false

    var body: some View {
        NoteCardAlbumLeaf(
            note: note,
            group: group,
            palette: palette,
            fontMode: fontMode,
            fontSize: fontSize
        )
        .overlay {
            if armed {
                XilingSealStamp(
                    text: "放开即删",
                    variant: .redCut,
                    fontSize: 18,
                    rotation: -9,
                    sealColor: palette.sealRed
                )
            }
        }
    }
}
