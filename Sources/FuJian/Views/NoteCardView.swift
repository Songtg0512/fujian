import AppKit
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
                quickCompleteEnabled: !note.isCompleted,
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
                    note.isCompleted ? palette.copy.uncompleteAction : palette.copy.completeAction,
                    systemImage: note.isCompleted ? "arrow.uturn.backward.circle" : "checkmark.seal"
                )
            }
            Button(action: onOpen) {
                Label(palette.isAnime ? "编辑便签" : "研墨题写", systemImage: "square.and.pencil")
            }
            Button {
                NSPasteboard.general.clearContents()
                let clean = note.plainText
                NSPasteboard.general.setString(clean.isEmpty ? note.content : clean, forType: .string)
            } label: {
                Label("复制内容", systemImage: "doc.on.doc")
            }
            if RichMarkdownCodec.containsMarkdownSyntax(note.content) {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(note.content, forType: .string)
                } label: {
                    Label("复制 Markdown 源码", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }
            Button(action: onTogglePin) {
                Label(note.isPinned ? palette.copy.unpinAction : palette.copy.pinAction, systemImage: "pin")
            }

            Menu {
                ForEach(allGroups) { candidate in
                    let cSeal = palette.groupSeal(candidate)
                    let cName = palette.groupName(candidate)
                    Button {
                        onSelectGroup(candidate.id)
                    } label: {
                        Text("\(cSeal) · \(cName)" + (candidate.id == group.id ? " ✓" : ""))
                    }
                }
            } label: {
                Label(palette.isAnime ? "移动到分类" : "归入卷宗", systemImage: "folder")
            }

            Menu {
                ForEach(NoteColor.allCases, id: \.self) { candidate in
                    let label = candidate.displayName(for: palette.visualStyle, animeMode: palette.animeMode)
                    Button {
                        onSelectColor(candidate)
                    } label: {
                        Text(label + (candidate == note.color ? " ✓" : ""))
                    }
                }
            } label: {
                Label(palette.copy.colorPickerLabel, systemImage: "paintpalette")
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
                Label(palette.copy.dueButtonIdle, systemImage: "clock")
            }

            Divider()
            Button(role: .destructive, action: onDelete) {
                Label("删除", systemImage: "trash")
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
        let corner: CGFloat = palette.isKawaii ? 15 : 8

        ZStack(alignment: .topLeading) {
            if palette.isKawaii {
                KawaiiNotebookBackdrop(dotOpacity: 0.25, showCloudsAndPaw: false)
            } else if palette.isManga {
                MangaHalftoneBackdrop(accentColor: wash.capsuleColor, showSpeedLines: false)
            }

            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: note.isCompleted ? palette.inkQing : wash.brushStart,
                    midColor: note.isCompleted ? palette.inkQing.opacity(0.5) : wash.brushMid,
                    height: 3.5,
                    palette: palette
                )

                VStack(alignment: .leading, spacing: 5) {
                    // Top metadata & 1-click completion control
                    HStack(spacing: 5) {
                        if note.isPinned && !note.isCompleted {
                            Text(palette.copy.pinBadge)
                                .font(FuJianTypography.titleFont(9.8, mode: fontMode))
                                .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : palette.inkNong)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 3, style: .continuous)
                                        .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.inkWash)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 3, style: .continuous)
                                                .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.2 : 0.7)
                                        )
                                )
                        }

                        let gName = palette.groupName(group)
                        let gSeal = palette.groupSeal(group)
                        Text(palette.isKawaii ? "✿ \(gName)" : (palette.isManga ? "#\(gName)" : "\(gSeal)·\(gName)"))
                            .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                            .foregroundStyle(palette.isKawaii ? wash.capsuleColor : (palette.isManga ? Color(hex: 0x111111) : palette.inkDan))
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 7 : 3, style: .continuous)
                                    .fill(palette.isAnime ? wash.tabFill : palette.inkWash)
                            )
                            .overlay {
                                if palette.isManga {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .strokeBorder(Color(hex: 0x111111), lineWidth: 1.1)
                                }
                            }

                        if note.hasImages {
                            HStack(spacing: 2.5) {
                                Image(systemName: "photo")
                                    .font(.system(size: 8.8, weight: .semibold))
                                Text("\(note.imageReferences.count)")
                                    .font(FuJianTypography.monoFont(9.5, weight: .semibold))
                            }
                            .foregroundStyle(palette.inkDan)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 3, style: .continuous)
                                    .fill(palette.inkWash)
                            )
                        }

                        Spacer(minLength: 4)

                        // 1-Click Quick Completion Button (仅对未完成便签展示，避免与右下角已毕印章重复 - 需求 6)
                        if !note.isCompleted {
                            Button {
                                onToggleComplete?()
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "square")
                                        .font(.system(size: 10.2, weight: .medium))
                                    Text(palette.isAnime ? (palette.isManga ? "完结" : "搞定") : "完结")
                                        .font(FuJianTypography.titleFont(10.4, mode: fontMode))
                                }
                                .foregroundStyle(
                                    palette.isManga
                                        ? Color(hex: 0x111111)
                                        : (palette.isKawaii ? palette.sealRed : palette.inkDan)
                                )
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 9 : 4, style: .continuous)
                                        .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.inkWash.opacity(0.6))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 9 : 4, style: .continuous)
                                        .strokeBorder(
                                            palette.isManga ? Color(hex: 0x111111) : palette.boardBorder,
                                            lineWidth: palette.isManga ? 1.4 : 0.8
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                            .help(palette.copy.completeAction)
                        }
                    }

                    // Title & Body Hierarchy
                    if isEmpty {
                        Text(palette.copy.emptyCardPrompt)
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
                            if note.isOverdue {
                                Text("已逾时")
                                    .font(FuJianTypography.titleFont(10.2, mode: fontMode, weight: .semibold))
                                    .foregroundStyle(palette.isManga ? Color.white : palette.sealRed)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 3.5, style: .continuous)
                                            .fill(palette.isManga ? Color(hex: 0xFF2E54) : palette.sealRedWash)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 3.5, style: .continuous)
                                            .strokeBorder(
                                                palette.isManga ? Color(hex: 0x111111) : palette.sealRed.opacity(0.6),
                                                lineWidth: palette.isManga ? 1.2 : 0.8
                                            )
                                    )
                            } else {
                                HStack(spacing: 3) {
                                    Circle()
                                        .fill(palette.inkDan)
                                        .frame(width: 4.5, height: 4.5)
                                    Text(DateText.dueShort(dueAt, isCompleted: note.isCompleted))
                                        .font(FuJianTypography.titleFont(10.2, mode: fontMode, weight: .regular))
                                        .foregroundStyle(palette.inkDan)
                                        .lineLimit(1)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
                .padding(.bottom, 8)
            }
        }
        .frame(width: BoardMetrics.cardWidth, height: BoardMetrics.cardHeight, alignment: .topLeading)
        .background(wash.background)
        .overlay(alignment: .bottomTrailing) {
            if note.isCompleted {
                XilingSealStamp(
                    text: palette.copy.completedLabel,
                    variant: .redCut,
                    fontSize: 10.5,
                    rotation: -6,
                    sealColor: palette.sealRed,
                    palette: palette
                )
                .padding(.trailing, 10)
                .padding(.bottom, 24)
            } else if note.isOverdue {
                XilingSealStamp(
                    text: palette.isManga ? "LATE!" : "逾时",
                    variant: .redCut,
                    fontSize: 10,
                    rotation: -7,
                    sealColor: palette.sealRed,
                    palette: palette
                )
                .padding(.trailing, 10)
                .padding(.bottom, 24)
            }
        }
        .opacity(note.isCompleted ? 0.68 : 1.0)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay {
            if palette.isKawaii {
                ZStack {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .inset(by: 1.2)
                        .strokeBorder(Color.white, lineWidth: 2.0)
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(wash.border, lineWidth: 1.3)
                }
            } else if palette.isManga {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Color(hex: 0x111111), lineWidth: 2.0)
            } else {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(wash.border, lineWidth: 1)
            }
        }
        .background {
            if palette.isManga {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Color(hex: 0x111111))
                    .offset(x: 3.5, y: 3.5)
            }
        }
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
                    text: palette.isManga ? "DROP DEL!" : "放开即删",
                    variant: .redCut,
                    fontSize: 18,
                    rotation: -9,
                    sealColor: palette.sealRed,
                    palette: palette
                )
            }
        }
    }
}
