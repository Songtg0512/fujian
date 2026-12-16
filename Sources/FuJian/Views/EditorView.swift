import FuJianCore
import SwiftUI

struct EditorView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    let noteID: UUID
    let isNew: Bool
    let onClose: () -> Void
    let onDelete: () -> Void
    let onDragEnded: () -> Void

    @State private var text: String
    @State private var showDuePicker = false
    @State private var dueDraft: Date

    init(
        store: NoteStore,
        preferences: AppPreferences,
        note: StickyNote,
        isNew: Bool,
        onClose: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onDragEnded: @escaping () -> Void
    ) {
        self.store = store
        self.preferences = preferences
        self.noteID = note.id
        self.isNew = isNew
        self.onClose = onClose
        self.onDelete = onDelete
        self.onDragEnded = onDragEnded
        _text = State(initialValue: NoteText.plainText(from: note.content))
        _dueDraft = State(initialValue: note.dueAt ?? Date().addingTimeInterval(3600))
    }

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences.themeMode)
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
        .onExitCommand { onClose() }
        .onChange(of: text) { _, value in
            guard value != note?.content else { return }
            store.updateContent(id: noteID, content: value)
        }
    }

    /// Ebony/Inkstone paperweight drag handle (乌木镇纸拖拽把手) replacing gray scotch tape.
    private var ebonyPaperweightHandle: some View {
        ZStack {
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

            WindowDragHandle(onDragEnded: onDragEnded)
                .frame(width: 196, height: 26)
        }
        .frame(height: 15)
        .help("乌木镇纸：按住拖动整张宣笺")
    }

    private var albumLeafPaper: some View {
        let wash = palette.cardStyle(for: currentColor)
        let isCompleted = note?.isCompleted == true
        let isPinned = note?.isPinned == true

        return ZStack(alignment: .topLeading) {
            wash.background
            ShanshuiMountainBackdrop(
                inkColor: palette.mountainInk,
                density: preferences.mountainDensity == .plain ? .plain : .mist
            )

            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: wash.brushStart,
                    midColor: wash.brushMid,
                    height: 4.5
                )

                // Editor Top Toolbar
                HStack(spacing: 8) {
                    Menu {
                        ForEach(store.orderedGroups) { grp in
                            Button {
                                store.setGroup(id: noteID, groupID: grp.id)
                            } label: {
                                Text("\(grp.sealCharacter) · \(grp.name)" + (grp.id == currentGroup.id ? " ✓" : ""))
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(currentGroup.sealCharacter) · \(currentGroup.name)卷")
                                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8.5, weight: .semibold))
                        }
                        .foregroundStyle(palette.inkJiao)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(palette.inkWash)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(palette.boardBorder, lineWidth: 0.8)
                                )
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()

                    Button {
                        store.togglePin(id: noteID)
                    } label: {
                        Image(systemName: isPinned ? "pin.fill" : "pin")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isPinned ? palette.sealRed : palette.inkDan)
                            .frame(width: 26, height: 26)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(isPinned ? palette.sealRedWash : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(isPinned ? "撤去镇纸置顶" : "镇纸置顶")

                    Spacer(minLength: 4)

                    Button {
                        store.toggleComplete(id: noteID)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isCompleted ? "checkmark.seal.fill" : "checkmark.seal")
                                .font(.system(size: 11))
                            Text(isCompleted ? "已毕" : "落印已毕")
                                .font(FuJianTypography.titleFont(11.2, mode: fontMode))
                        }
                        .foregroundStyle(isCompleted ? palette.sealRed : palette.inkNong)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isCompleted ? palette.sealRedWash : Color.clear)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(isCompleted ? palette.sealRed : palette.boardBorder, lineWidth: 0.85)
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
                    .help("删除此笺（可撤回）")

                    Button(action: onClose) {
                        Text("收卷")
                            .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                            .foregroundStyle(palette.pillActiveText)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 4.5)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(palette.pillActiveBg)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("收起宣笺（Esc）")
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
                        autoFocus: true
                    )
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)

                    if text.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("首行题名，落笔生宣…")
                                .font(FuJianTypography.titleFont(preferences.noteFontSize.editorPointSize + 2, mode: fontMode))
                                .foregroundStyle(palette.inkQing.opacity(0.75))
                            Text("支持直接选择上方卷宗，亦可在文中书写 #卷名 归类")
                                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                                .foregroundStyle(palette.inkQing.opacity(0.65))
                        }
                        .padding(.leading, 23)
                        .padding(.top, 16)
                        .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Bottom Mineral Ink Swatch Picker & Due Time
                HStack(spacing: 7) {
                    Text("设色")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)

                    ForEach(NoteColor.allCases, id: \.self) { colorOption in
                        let sw = palette.cardStyle(for: colorOption)
                        Button {
                            store.setColor(id: noteID, color: colorOption)
                        } label: {
                            Circle()
                                .fill(sw.brushStart)
                                .frame(width: 15, height: 15)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            currentColor == colorOption ? palette.sealRed : Color.clear,
                                            lineWidth: 2
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .help(colorOption.displayName)
                    }

                    Text(currentColor.displayName)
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
                    text: "已毕",
                    variant: .redCut,
                    fontSize: 13,
                    rotation: -7,
                    sealColor: palette.sealRed
                )
                .padding(.trailing, 24)
                .padding(.bottom, 52)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
        }
        .frame(width: Layout.paperSize.width, height: Layout.paperSize.height)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(wash.border, lineWidth: 1)
        )
        .shadow(color: palette.shadow.opacity(0.22), radius: 24, y: 12)
    }

    private static func alignedToMinute(_ date: Date) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.second = 0
        return cal.date(from: comps) ?? date
    }

    private var minuteAlignedDueBinding: Binding<Date> {
        Binding(
            get: { dueDraft },
            set: { picked in
                dueDraft = Self.alignedToMinute(picked)
            }
        )
    }

    private var dueButton: some View {
        let dueAt = note?.dueAt
        let overdue = note?.isOverdue == true
        return Button {
            dueDraft = dueAt ?? Self.alignedToMinute(Date().addingTimeInterval(3600))
            showDuePicker = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "clock")
                    .font(.system(size: 10, weight: .medium))
                Text(dueAt.map { DateText.dueShort($0, isCompleted: note?.isCompleted == true) } ?? "提醒时辰")
                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
            }
            .foregroundStyle(overdue ? palette.sealRed : palette.inkDan)
            .padding(.horizontal, 8)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(overdue ? palette.sealRedWash : palette.inkWash)
            )
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showDuePicker, arrowEdge: .bottom) {
            duePickerPopover
        }
    }

    private var duePickerPopover: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("设置提醒时辰")
                    .font(FuJianTypography.titleFont(14, mode: fontMode))
                Spacer()
                if note?.dueAt != nil {
                    Button("清除") {
                        store.setDueDate(id: noteID, dueAt: nil)
                        showDuePicker = false
                    }
                    .foregroundStyle(palette.sealRed)
                    .buttonStyle(.plain)
                }
            }

            DatePicker("", selection: minuteAlignedDueBinding, displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.field)
                .labelsHidden()

            HStack(spacing: 5) {
                Button("1 分钟后") { dueDraft = Date().addingTimeInterval(60) }
                Button("15 分钟后") { dueDraft = Date().addingTimeInterval(900) }
                Button("1 小时后") { dueDraft = Date().addingTimeInterval(3600) }
                Button("明日 9:00") {
                    let cal = Calendar.current
                    let t = cal.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                    dueDraft = cal.date(bySettingHour: 9, minute: 0, second: 0, of: t) ?? t
                }
            }
            .font(.system(size: 11.2))

            HStack {
                Spacer()
                Button("取消") { showDuePicker = false }
                Button("确定") {
                    store.setDueDate(id: noteID, dueAt: dueDraft)
                    showDuePicker = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(width: 288)
    }
}
