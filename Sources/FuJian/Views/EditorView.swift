import FuJianCore
import SwiftUI

struct EditorView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var overlayState: EditorOverlayState
    let noteID: UUID
    let isNew: Bool
    let onClose: () -> Void
    let onDelete: () -> Void
    let onDragEnded: () -> Void

    @State private var text: String
    @State private var dueDraft: Date

    init(
        store: NoteStore,
        preferences: AppPreferences,
        overlayState: EditorOverlayState,
        note: StickyNote,
        isNew: Bool,
        onClose: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onDragEnded: @escaping () -> Void
    ) {
        self.store = store
        self.preferences = preferences
        self.overlayState = overlayState
        self.noteID = note.id
        self.isNew = isNew
        self.onClose = onClose
        self.onDelete = onDelete
        self.onDragEnded = onDragEnded
        _text = State(initialValue: NoteText.plainText(from: note.content))
        _dueDraft = State(initialValue: note.dueAt ?? Date().addingTimeInterval(3600))
    }

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences)
    }
    private var fontMode: TypographyMode { preferences.typographyMode }
    private var note: StickyNote? { store.note(with: noteID) }
    private var currentColor: NoteColor { note?.color ?? .yuanshan }
    private var currentGroup: TagGroup {
        note.map { store.resolvedGroup(for: $0) } ?? store.inboxGroup
    }

    var body: some View {
        VStack(spacing: 0) {
            ebonyPaperweightHandle
            albumLeafPaper
        }
        .padding(34)
        .frame(width: Layout.editorSize.width, height: Layout.editorSize.height)
        .onExitCommand {
            if overlayState.hasOpenOverlay {
                withAnimation(Theme.quickSpring) { overlayState.dismissAll() }
            } else {
                onClose()
            }
        }
        .onChange(of: text) { _, value in
            guard value != note?.content else { return }
            store.updateContent(id: noteID, content: value)
        }
    }

    /// Multi-world top drag handle: Ebony paperweight (Shanshui), Strawberry Washi Tape (Kawaii), or Manga Clapper Bar (Manga).
    private var ebonyPaperweightHandle: some View {
        ZStack {
            if palette.isKawaii {
                Canvas { context, size in
                    let rect = CGRect(origin: .zero, size: size)
                    let wash = palette.cardStyle(for: currentColor)
                    context.fill(Path(roundedRect: rect, cornerSize: CGSize(width: 3, height: 3)), with: .color(wash.tabFill))
                    var x: CGFloat = -size.height
                    while x < size.width + size.height {
                        var s = Path()
                        s.move(to: CGPoint(x: x, y: size.height))
                        s.addLine(to: CGPoint(x: x + 7, y: size.height))
                        s.addLine(to: CGPoint(x: x + size.height + 7, y: 0))
                        s.addLine(to: CGPoint(x: x + size.height, y: 0))
                        s.closeSubpath()
                        context.fill(s, with: .color(wash.capsuleColor.opacity(0.45)))
                        x += 14
                    }
                }
                .frame(width: 148, height: 16)
                .rotationEffect(.degrees(-1.2))
                .offset(y: 4)
                .allowsHitTesting(false)
            } else if palette.isManga {
                HStack(spacing: 6) {
                    Circle().fill(Color(hex: 0xFFE600)).frame(width: 6, height: 6)
                    Text("MANGA EPISODE")
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(Color(hex: 0xFFE600))
                }
                .padding(.horizontal, 16)
                .frame(width: 172, height: 17)
                .background(Color(hex: 0x111111))
                .allowsHitTesting(false)
            } else {
                UnevenRoundedRectangle(
                    topLeadingRadius: 7,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 7,
                    style: .continuous
                )
                .fill(palette.pillActiveBg)
                .frame(width: 176, height: 15)
                .overlay {
                    Capsule()
                        .fill(palette.pillActiveText.opacity(0.42))
                        .frame(width: 42, height: 2)
                }
                .allowsHitTesting(false)
            }

            WindowDragHandle(onDragEnded: onDragEnded)
                .frame(width: 196, height: 26)
        }
        .frame(height: 16)
        .zIndex(5)
        .help(palette.isAnime ? "按住拖动整张便签（推至屏幕边缘自动贴边收起）" : "乌木镇纸：按住拖动整张宣笺")
    }

    private var albumLeafPaper: some View {
        let wash = palette.cardStyle(for: currentColor)
        let isCompleted = note?.isCompleted == true
        let isPinned = note?.isPinned == true
        let corner = palette.cardCornerRadius

        return ZStack(alignment: .topLeading) {
            wash.background

            if palette.isKawaii {
                KawaiiNotebookBackdrop(
                    dotOpacity: preferences.mountainDensity == .plain ? 0.16 : 0.36,
                    showCloudsAndPaw: preferences.mountainDensity != .plain
                )
                .allowsHitTesting(false)
            } else if palette.isManga {
                MangaHalftoneBackdrop(
                    accentColor: wash.capsuleColor,
                    showSpeedLines: preferences.mountainDensity != .plain
                )
                .allowsHitTesting(false)
            } else {
                ShanshuiMountainBackdrop(
                    inkColor: palette.mountainInk,
                    density: preferences.mountainDensity == .plain ? .plain : .mist
                )
                .allowsHitTesting(false)
            }

            // Full-paper background drag surface (toolbar, margins, and footer all drag smoothly)
            WindowDragHandle(showHandCursor: false, onDragEnded: onDragEnded)

            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: wash.brushStart,
                    midColor: wash.brushMid,
                    height: 4.5,
                    palette: palette
                )

                // Editor Top Toolbar
                HStack(spacing: 8) {
                    groupSelectorButton

                    Button {
                        store.togglePin(id: noteID)
                    } label: {
                        Image(systemName: isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isPinned ? palette.sealRed : palette.inkDan)
                            .frame(width: 26, height: 26)
                            .background(
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 5, style: .continuous)
                                    .fill(isPinned ? palette.sealRedWash : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(isPinned ? palette.copy.unpinAction : palette.copy.pinAction)

                    Spacer(minLength: 4)

                    Button {
                        store.toggleComplete(id: noteID)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isCompleted ? "checkmark.seal.fill" : (palette.isKawaii ? "pawprint.fill" : "checkmark.seal"))
                                .font(.system(size: 11))
                            Text(isCompleted ? palette.copy.completedLabel : palette.copy.completeAction)
                                .font(FuJianTypography.titleFont(11.2, mode: fontMode))
                        }
                        .foregroundStyle(isCompleted ? palette.sealRed : palette.inkNong)
                        .padding(.horizontal, 9.5)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 5, style: .continuous)
                                .fill(isCompleted ? palette.sealRedWash : (palette.isManga ? Color(hex: 0xFFE600, opacity: 0.45) : Color.clear))
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 5, style: .continuous)
                                        .strokeBorder(
                                            isCompleted ? palette.sealRed : palette.boardBorder,
                                            lineWidth: palette.isManga ? 1.6 : 0.85
                                        )
                                )
                        )
                    }
                    .buttonStyle(.plain)

                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.inkDan)
                            .frame(width: 26, height: 26)
                    }
                    .buttonStyle(.plain)
                    .help("删除此便签（可撤回）")

                    Button(action: onClose) {
                        Text(palette.copy.closeShort)
                            .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                            .foregroundStyle(palette.pillActiveText)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 5, style: .continuous)
                                    .fill(palette.pillActiveBg)
                            )
                            .overlay {
                                if palette.isManga {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(Color(hex: 0x111111), lineWidth: 1.6)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help("收起（Esc）")
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 10)

                Divider()
                    .overlay(palette.wusilanLine)
                    .padding(.horizontal, 18)

                // Writing Surface
                ZStack(alignment: .topLeading) {
                    PaperTextEditor(
                        text: $text,
                        fontSize: preferences.noteFontSize.editorPointSize,
                        fontMode: fontMode,
                        titleColor: palette.nsInkJiao,
                        bodyColor: palette.nsInkNong,
                        tagColor: palette.nsInkDan,
                        insertionColor: palette.nsSealRed,
                        autoFocus: true,
                        onWindowDragEnded: onDragEnded
                    )
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)

                    if text.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(palette.copy.editorPlaceholderTitle)
                                .font(FuJianTypography.titleFont(preferences.noteFontSize.editorPointSize + 2, mode: fontMode))
                                .foregroundStyle(palette.inkQing.opacity(0.75))
                            Text(palette.copy.editorPlaceholderHint)
                                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                                .foregroundStyle(palette.inkQing.opacity(0.65))
                        }
                        .padding(.leading, 23)
                        .padding(.top, 16)
                        .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Bottom Swatch Picker & Due Time
                HStack(spacing: 7) {
                    Text(palette.copy.colorPickerLabel)
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)

                    ForEach(NoteColor.allCases, id: \.self) { colorOption in
                        let sw = palette.cardStyle(for: colorOption)
                        let colorLabel = colorOption.displayName(for: preferences.visualStyle, animeMode: preferences.animeThemeMode)
                        Button {
                            store.setColor(id: noteID, color: colorOption)
                        } label: {
                            Circle()
                                .fill(sw.brushStart)
                                .frame(width: 15, height: 15)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            currentColor == colorOption
                                                ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed)
                                                : (palette.isManga ? Color(hex: 0x111111, opacity: 0.35) : Color.clear),
                                            lineWidth: currentColor == colorOption ? 2.1 : 0.8
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help(colorLabel)
                    }

                    Text(currentColor.displayName(for: preferences.visualStyle, animeMode: preferences.animeThemeMode))
                        .font(FuJianTypography.titleFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)

                    Spacer(minLength: 6)

                    dueButton

                    Text("\(text.count) 字")
                        .font(FuJianTypography.monoFont(10))
                        .foregroundStyle(palette.inkQing)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 11)
                .background(palette.inkWash.opacity(0.45))
            }

            if isCompleted {
                XilingSealStamp(
                    text: palette.copy.completedLabel,
                    variant: .redCut,
                    fontSize: 13,
                    rotation: -7,
                    sealColor: palette.sealRed,
                    palette: palette
                )
                .padding(.trailing, 24)
                .padding(.bottom, 52)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }

            if overlayState.hasOpenOverlay {
                Color.black.opacity(palette.isDark ? 0.30 : 0.08)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(Theme.quickSpring) {
                            overlayState.dismissAll()
                        }
                    }
                    .transition(.opacity)
            }

            if overlayState.showGroupPicker {
                groupPickerDropdown
                    .padding(.leading, 18)
                    .padding(.top, 46)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }

            if overlayState.showDuePicker {
                ShanshuiDuePickerCard(
                    draftDate: $dueDraft,
                    hasExistingDue: note?.dueAt != nil,
                    palette: palette,
                    fontMode: fontMode,
                    onConfirm: { chosen in
                        store.setDueDate(id: noteID, dueAt: chosen)
                        withAnimation(Theme.quickSpring) {
                            overlayState.showDuePicker = false
                        }
                    },
                    onClear: {
                        store.setDueDate(id: noteID, dueAt: nil)
                        withAnimation(Theme.quickSpring) {
                            overlayState.showDuePicker = false
                        }
                    },
                    onCancel: {
                        withAnimation(Theme.quickSpring) {
                            overlayState.showDuePicker = false
                        }
                    }
                )
                .padding(.trailing, 14)
                .padding(.bottom, 44)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .frame(width: Layout.paperSize.width, height: Layout.paperSize.height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay {
            if palette.isKawaii {
                ZStack {
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .inset(by: 1.5)
                        .strokeBorder(Color.white, lineWidth: 2.8)
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(wash.border, lineWidth: 1.6)
                }
                .allowsHitTesting(false)
            } else if palette.isManga {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(Color(hex: 0x111111), lineWidth: 2.5)
                    .allowsHitTesting(false)
            } else {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(wash.border, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .background {
            if palette.isManga {
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(Color(hex: 0x111111))
                    .offset(x: 6, y: 6)
            }
        }
        .shadow(color: palette.isManga ? .clear : palette.shadow.opacity(0.22), radius: 24, y: 12)
    }

    private static func alignedToMinute(_ date: Date) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.second = 0
        return cal.date(from: comps) ?? date
    }

    private var groupSelectorButton: some View {
        let groupWash = palette.cardStyle(for: currentGroup.defaultColor)
        let expanded = overlayState.showGroupPicker

        return Button {
            withAnimation(Theme.quickSpring) {
                overlayState.showDuePicker = false
                overlayState.showGroupPicker.toggle()
            }
        } label: {
            HStack(spacing: 5.5) {
                Text(currentGroup.sealCharacter)
                    .font(FuJianTypography.sealFont(10.0))
                    .foregroundStyle(palette.inkJiao)
                    .frame(width: 16, height: 16)
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(groupWash.tabFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .strokeBorder(groupWash.border, lineWidth: 0.8)
                    )

                Text("\(currentGroup.name)\(palette.copy.groupSuffix)")
                    .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .semibold))
                    .foregroundStyle(palette.inkJiao)

                Image(systemName: "chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(expanded ? palette.sealRed : palette.inkDan)
                    .rotationEffect(.degrees(expanded ? 180 : 0))
            }
            .padding(.horizontal, 8.5)
            .padding(.vertical, 4.5)
            .background(
                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                    .fill(expanded ? palette.seamBg : palette.inkWash)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                    .strokeBorder(expanded ? palette.sealRed : palette.boardBorder, lineWidth: 0.85)
            )
        }
        .buttonStyle(.plain)
        .help("切换此笺所属卷宗")
    }

    private var groupPickerDropdown: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return ShanshuiFrostedContainer(
            palette: palette,
            density: .plain,
            cornerRadius: 9,
            showCorners: false
        ) {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(store.orderedGroups) { grp in
                    let isSelected = grp.id == currentGroup.id
                    let grpWash = palette.cardStyle(for: grp.defaultColor)
                    Button {
                        store.setGroup(id: noteID, groupID: grp.id)
                        withAnimation(Theme.quickSpring) {
                            overlayState.showGroupPicker = false
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text(grp.sealCharacter)
                                .font(FuJianTypography.sealFont(10.2))
                                .foregroundStyle(isSelected ? Color(hex: 0xFAF7F0) : palette.inkJiao)
                                .frame(width: 18, height: 18)
                                .background(
                                    RoundedRectangle(cornerRadius: 3.2, style: .continuous)
                                        .fill(isSelected ? palette.sealRed : grpWash.tabFill)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 3.2, style: .continuous)
                                        .strokeBorder(isSelected ? palette.sealRed : grpWash.border, lineWidth: 0.8)
                                )

                            Text("\(grp.name)\(palette.copy.groupSuffix)")
                                .font(FuJianTypography.titleFont(12.0, mode: fontMode, weight: isSelected ? .bold : .regular))
                                .foregroundStyle(isSelected ? palette.inkJiao : palette.inkNong)

                            Spacer(minLength: 8)

                            if isSelected {
                                RoundedRectangle(cornerRadius: 1.8, style: .continuous)
                                    .fill(palette.sealRed)
                                    .frame(width: 6, height: 6)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(isSelected ? palette.sealRedWash : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
        }
        .frame(width: 158)
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.boardBorder, lineWidth: 1.0))
        .shadow(color: palette.shadow.opacity(palette.isDark ? 0.42 : 0.22), radius: 14, y: 6)
    }

    private var dueButton: some View {
        let dueAt = note?.dueAt
        let overdue = note?.isOverdue == true
        let active = overlayState.showDuePicker || dueAt != nil
        return Button {
            dueDraft = dueAt ?? Self.alignedToMinute(Date().addingTimeInterval(3600))
            withAnimation(Theme.quickSpring) {
                overlayState.showGroupPicker = false
                overlayState.showDuePicker.toggle()
            }
        } label: {
            HStack(spacing: 4.5) {
                Text(overdue ? "逾" : "辰")
                    .font(FuJianTypography.sealFont(9.6))
                    .foregroundStyle(overdue ? Color(hex: 0xFAF7F0) : (active ? palette.sealRed : palette.inkDan))
                    .frame(width: 14.5, height: 14.5)
                    .background(
                        RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                            .fill(overdue ? palette.sealRed : (active ? palette.sealRedWash : Color.clear))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                            .strokeBorder(
                                overdue ? palette.sealRed : (active ? palette.sealRed.opacity(0.65) : palette.boardBorder),
                                lineWidth: 0.8
                            )
                    )

                Text(dueAt.map { DateText.dueShort($0, isCompleted: note?.isCompleted == true) } ?? palette.copy.dueButtonIdle)
                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: active ? .medium : .regular))
            }
            .foregroundStyle(overdue ? palette.sealRed : (active ? palette.inkJiao : palette.inkDan))
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(overdue ? palette.sealRedWash : (overlayState.showDuePicker ? palette.seamBg : palette.inkWash))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(
                        overdue ? palette.sealRed.opacity(0.6) : (overlayState.showDuePicker ? palette.sealRed : palette.boardBorder.opacity(0.75)),
                        lineWidth: 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }
}
