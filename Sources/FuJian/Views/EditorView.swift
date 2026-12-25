import AppKit
import FuJianCore
import SwiftUI
import UniformTypeIdentifiers

struct EditorView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var overlayState: EditorOverlayState
    let noteID: UUID
    let isNew: Bool
    let onClose: () -> Void
    let onDelete: () -> Void
    let onDragEnded: () -> Void
    var onSwitchNote: ((StickyNote) -> Void)? = nil

    @State private var text: String
    @State private var dueDraft: Date
    @State private var didCopyFeedback = false

    init(
        store: NoteStore,
        preferences: AppPreferences,
        overlayState: EditorOverlayState,
        note: StickyNote,
        isNew: Bool,
        onClose: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onDragEnded: @escaping () -> Void,
        onSwitchNote: ((StickyNote) -> Void)? = nil
    ) {
        self.store = store
        self.preferences = preferences
        self.overlayState = overlayState
        self.noteID = note.id
        self.isNew = isNew
        self.onClose = onClose
        self.onDelete = onDelete
        self.onDragEnded = onDragEnded
        self.onSwitchNote = onSwitchNote
        _text = State(initialValue: note.content)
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
    private var imageRefs: [NoteImageRef] {
        NoteText.imageReferences(in: text)
    }
    private var visibleCharacterCount: Int {
        NoteText.plainText(from: text).filter { !$0.isNewline }.count
    }
    private var onboardingContext: (steps: [StickyNote], index: Int)? {
        guard note?.effectiveOnboardingStep != nil else { return nil }
        let steps = store.onboardingNotes
        guard steps.count > 1, let idx = steps.firstIndex(where: { $0.id == noteID }) else { return nil }
        return (steps, idx)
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
        let btnCorner: CGFloat = palette.isKawaii ? 9 : 5.5
        let btnHeight: CGFloat = 26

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

            VStack(alignment: .leading, spacing: 0) {
                // Header Chrome (Top Brush Bar + Action Toolbar + 1-Click Inline Group Tag Bar)
                VStack(alignment: .leading, spacing: 0) {
                    InkBrushTopBar(
                        startColor: wash.brushStart,
                        midColor: wash.brushMid,
                        height: 4.5,
                        palette: palette
                    )

                    // 1. Top Action Toolbar (Unified Button Height)
                    HStack(spacing: 6) {
                        Button {
                            store.togglePin(id: noteID)
                        } label: {
                            HStack(spacing: 3.5) {
                                Image(systemName: isPinned ? "pin.fill" : "pin")
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(palette.copy.pinBadge)
                                    .font(FuJianTypography.titleFont(11.0, mode: fontMode))
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(isPinned ? palette.sealRed : palette.inkDan)
                            .padding(.horizontal, 8)
                            .frame(height: btnHeight)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(isPinned ? palette.sealRedWash : palette.inkWash.opacity(0.65))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(
                                        isPinned ? palette.sealRed.opacity(0.65) : palette.boardBorder,
                                        lineWidth: palette.isManga ? 1.4 : 0.8
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help(isPinned ? palette.copy.unpinAction : palette.copy.pinAction)

                        Button(action: pickAndInsertImages) {
                            HStack(spacing: 3.5) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.system(size: 10.5, weight: .medium))
                                Text("插图")
                                    .font(FuJianTypography.titleFont(11.0, mode: fontMode))
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(palette.inkNong)
                            .padding(.horizontal, 8)
                            .frame(height: btnHeight)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(palette.inkWash.opacity(0.65))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.8)
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("插入本地图片（亦可在编辑区直接 ⌘V 粘贴截图）")

                        Spacer(minLength: 4)

                        // One-Click Copy Button (需求 3)
                        Button(action: copyNoteContent) {
                            HStack(spacing: 3.5) {
                                Image(systemName: didCopyFeedback ? "checkmark" : "doc.on.doc")
                                    .font(.system(size: 10.2, weight: .semibold))
                                Text(didCopyFeedback ? "已复制" : "复制")
                                    .font(FuJianTypography.titleFont(11.0, mode: fontMode))
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(didCopyFeedback ? palette.sealRed : palette.inkNong)
                            .padding(.horizontal, 8.5)
                            .frame(height: btnHeight)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(didCopyFeedback ? palette.sealRedWash : palette.inkWash.opacity(0.65))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(
                                        didCopyFeedback ? palette.sealRed.opacity(0.75) : palette.boardBorder,
                                        lineWidth: palette.isManga ? 1.4 : 0.8
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("一键复制内容（按住 ⌥ 点击可复制 Markdown 源码）")

                        Button(action: handleCompleteButtonTap) {
                            HStack(spacing: 3.5) {
                                Image(systemName: isCompleted ? "checkmark.seal.fill" : (palette.isKawaii ? "pawprint.fill" : "checkmark.seal"))
                                    .font(.system(size: 10.5))
                                Text(isCompleted ? palette.copy.completedLabel : palette.copy.completeAction)
                                    .font(FuJianTypography.titleFont(11.0, mode: fontMode))
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(isCompleted ? palette.sealRed : palette.inkNong)
                            .padding(.horizontal, 9)
                            .frame(height: btnHeight)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(isCompleted ? palette.sealRedWash : (palette.isManga ? Color(hex: 0xFFE600, opacity: 0.45) : Color.clear))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                            .strokeBorder(
                                                isCompleted ? palette.sealRed : palette.boardBorder,
                                                lineWidth: palette.isManga ? 1.5 : 0.85
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        Button(action: onDelete) {
                            Image(systemName: "trash")
                                .font(.system(size: 10.8, weight: .medium))
                                .foregroundStyle(palette.inkDan)
                                .frame(width: btnHeight, height: btnHeight)
                                .background(
                                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                        .fill(palette.inkWash.opacity(0.5))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                        .strokeBorder(palette.boardBorder.opacity(0.75), lineWidth: palette.isManga ? 1.3 : 0.75)
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("删除此便签（可撤回）")

                        Button(action: onClose) {
                            Text(palette.copy.closeShort)
                                .font(FuJianTypography.titleFont(11.2, mode: fontMode))
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(palette.pillActiveText)
                                .padding(.horizontal, 10.5)
                                .frame(height: btnHeight)
                                .background(
                                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                        .fill(palette.pillActiveBg)
                                )
                                .overlay {
                                    if palette.isManga {
                                        RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                            .strokeBorder(Color(hex: 0x111111), lineWidth: 1.6)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("收起（Esc）")
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 7)

                    // 2. 1-Click Inline Group Tag Bar (需求 9：单步点击归卷，免去两步下拉)
                    inlineGroupTagBar
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)

                    Divider()
                        .overlay(palette.wusilanLine)
                        .padding(.horizontal, 16)
                }
                .background(WindowDragHandle(showHandCursor: false, onDragEnded: onDragEnded))

                // 3. WYSIWYG Writing & Rich Markdown Surface (100% Drag-to-Select Text, Never Drags Window!)
                ZStack(alignment: .topLeading) {
                    PaperTextEditor(
                        text: $text,
                        palette: palette,
                        fontSize: preferences.noteFontSize.editorPointSize,
                        fontMode: fontMode,
                        autoFocus: true,
                        suppressCursorRects: overlayState.hasOpenOverlay,
                        onSaveImageAttachment: { data, ext in
                            store.saveImageAttachment(data, fileExtension: ext)
                        },
                        onResolveImageURL: { path in
                            store.resolveAttachmentURL(for: path)
                        }
                    )

                    if text.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(palette.copy.editorPlaceholderTitle)
                                .font(FuJianTypography.titleFont(preferences.noteFontSize.editorPointSize + 2, mode: fontMode))
                                .foregroundStyle(palette.inkQing.opacity(0.75))
                            Text("粘贴或输入 Markdown 自动转为富文本排版，支持 ⌘V 直接贴图")
                                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                                .foregroundStyle(palette.inkQing.opacity(0.65))
                        }
                        .padding(.leading, 23)
                        .padding(.top, 16)
                        .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let flow = onboardingContext {
                    onboardingStepperBar(steps: flow.steps, index: flow.index)
                }

                // 4. Bottom Color Swatch Picker & Due Time (Header/Footer draggable)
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
                        .pointingHandCursor()
                        .help(colorLabel)
                    }

                    Text(currentColor.displayName(for: preferences.visualStyle, animeMode: preferences.animeThemeMode))
                        .font(FuJianTypography.titleFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)

                    Spacer(minLength: 6)

                    dueButton

                    Text("\(visibleCharacterCount) 字")
                        .font(FuJianTypography.monoFont(10))
                        .foregroundStyle(palette.inkQing)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    ZStack {
                        palette.inkWash.opacity(0.45)
                        WindowDragHandle(showHandCursor: false, onDragEnded: onDragEnded)
                    }
                )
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
                .allowsHitTesting(false)
            }

            if overlayState.hasOpenOverlay {
                Color.black.opacity(palette.isDark ? 0.30 : 0.08)
                    .contentShape(Rectangle())
                    .arrowCursorSurface()
                    .onTapGesture {
                        withAnimation(Theme.quickSpring) {
                            overlayState.dismissAll()
                        }
                    }
                    .transition(.opacity)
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

    // MARK: - 1-Click Inline Group Tag Bar (需求 9)

    private var inlineGroupTagBar: some View {
        let labelText = palette.isManga ? "分镜" : (palette.isKawaii ? "分类" : "归卷")
        let chipCorner: CGFloat = palette.isKawaii ? 10 : 5

        return HStack(spacing: 6) {
            Text(labelText)
                .font(FuJianTypography.bodyFont(10.6, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5.5) {
                    ForEach(store.orderedGroups) { grp in
                        let isSelected = grp.id == currentGroup.id
                        let grpWash = palette.cardStyle(for: grp.defaultColor)
                        let gName = palette.groupName(grp)
                        let gSeal = palette.groupSeal(grp)

                        Button {
                            store.setGroup(id: noteID, groupID: grp.id)
                        } label: {
                            HStack(spacing: 4) {
                                Text(palette.isManga ? "#" : gSeal)
                                    .font(palette.isAnime ? .system(size: 9.8, weight: .black, design: .rounded) : FuJianTypography.sealFont(9.5))
                                    .foregroundStyle(
                                        isSelected
                                            ? (palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                                            : (palette.isKawaii ? grpWash.capsuleColor : palette.inkNong)
                                    )
                                    .frame(width: 14.5, height: 14.5)
                                    .background(
                                        RoundedRectangle(cornerRadius: palette.isKawaii ? 5 : 2.8, style: .continuous)
                                            .fill(
                                                isSelected
                                                    ? (palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                                                    : grpWash.tabFill
                                            )
                                    )

                                Text(gName)
                                    .font(FuJianTypography.titleFont(11.0, mode: fontMode, weight: isSelected ? .bold : .regular))
                                    .foregroundStyle(isSelected ? palette.inkJiao : palette.inkNong)
                            }
                            .padding(.leading, 4.5)
                            .padding(.trailing, 7.5)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: chipCorner, style: .continuous)
                                    .fill(
                                        isSelected
                                            ? (palette.isManga ? grpWash.tabFill : palette.sealRedWash)
                                            : palette.inkWash.opacity(0.6)
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: chipCorner, style: .continuous)
                                    .strokeBorder(
                                        isSelected
                                            ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed.opacity(0.8))
                                            : palette.boardBorder.opacity(0.85),
                                        lineWidth: isSelected ? (palette.isManga ? 1.5 : 1.05) : 0.75
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
                .padding(.vertical, 1)
            }
        }
    }

    // MARK: - Onboarding In-Place Stepper Bar

    private func onboardingStepperBar(steps: [StickyNote], index: Int) -> some View {
        let total = steps.count
        let isLast = index >= total - 1
        let btnCorner: CGFloat = palette.isKawaii ? 9 : 5.5

        return VStack(spacing: 0) {
            Divider()
                .overlay(palette.wusilanLine)
                .padding(.horizontal, 16)

            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Text("新手引导 \(index + 1)/\(total)")
                        .font(FuJianTypography.titleFont(11.0, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.sealRed)

                    HStack(spacing: 4) {
                        ForEach(0..<total, id: \.self) { dotIdx in
                            Circle()
                                .fill(dotIdx == index ? palette.sealRed : palette.boardBorder)
                                .frame(width: dotIdx == index ? 6 : 4.8, height: dotIdx == index ? 6 : 4.8)
                        }
                    }
                }

                Spacer(minLength: 6)

                if index > 0 {
                    Button {
                        onSwitchNote?(steps[index - 1])
                    } label: {
                        Text("← 上一步")
                            .font(FuJianTypography.bodyFont(11.0, mode: fontMode, weight: .medium))
                            .foregroundStyle(palette.inkNong)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.3 : 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                Button {
                    if isLast {
                        store.completeAllOnboardingNotes()
                        onClose()
                    } else {
                        store.setCompleted(id: noteID, completed: true)
                        onSwitchNote?(steps[index + 1])
                    }
                } label: {
                    Text(isLast ? "✓ 完成引导" : "下一步 (\(index + 2)/\(total)) →")
                        .font(FuJianTypography.titleFont(11.0, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 4.5)
                        .background(
                            RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                        )
                        .overlay {
                            if palette.isManga {
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(Color(hex: 0x111111), lineWidth: 1.5)
                            }
                        }
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 7.5)
            .background(palette.sealRedWash.opacity(0.6))
        }
    }

    private func handleCompleteButtonTap() {
        let wasCompleted = note?.isCompleted == true
        store.toggleComplete(id: noteID)

        // When marking an onboarding note completed, automatically advance in-place to the next unread guide note
        if !wasCompleted, let flow = onboardingContext, let onSwitchNote {
            let remainingAfterCurrent = flow.steps.dropFirst(flow.index + 1).first(where: { !$0.isCompleted })
                ?? flow.steps.first(where: { $0.id != noteID && !$0.isCompleted })
            if let nextGuide = remainingAfterCurrent {
                onSwitchNote(nextGuide)
            } else {
                onClose()
            }
        }
    }

    // MARK: - Copy & Image Actions

    private func copyNoteContent() {
        let pb = NSPasteboard.general
        pb.clearContents()

        let copyRawMarkdown = NSEvent.modifierFlags.contains(.option)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !copyRawMarkdown,
           imageRefs.count == 1,
           trimmed == imageRefs[0].markdownToken,
           let url = store.resolveAttachmentURL(for: imageRefs[0].path),
           let nsImg = NSImage(contentsOf: url) {
            pb.writeObjects([nsImg])
        } else if copyRawMarkdown {
            pb.setString(text, forType: .string)
        } else {
            let style = RichMarkdownStyle(
                palette: palette,
                fontSize: preferences.noteFontSize.editorPointSize,
                fontMode: fontMode
            )
            let rendered = RichMarkdownCodec.attributedString(
                from: text,
                style: style,
                resolveImageURL: { store.resolveAttachmentURL(for: $0) }
            )
            let tempStorage = NSTextStorage(attributedString: rendered)
            let readable = RichMarkdownCodec.plainReadableText(from: tempStorage)
            if let rtf = try? rendered.data(
                from: NSRange(location: 0, length: rendered.length),
                documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
            ) {
                pb.setData(rtf, forType: .rtf)
            }
            pb.setString(readable.isEmpty ? text : readable, forType: .string)
        }

        withAnimation(Theme.quickSpring) {
            didCopyFeedback = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(Theme.quickSpring) {
                didCopyFeedback = false
            }
        }
    }

    private func pickAndInsertImages() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image, .png, .jpeg, .gif, .webP, .heic, .tiff, .bmp]
        panel.prompt = "插入图片"

        guard panel.runModal() == .OK, !panel.urls.isEmpty else { return }
        var tokens: [String] = []
        for url in panel.urls {
            if let data = try? Data(contentsOf: url),
               let rel = store.saveImageAttachment(data, fileExtension: url.pathExtension) {
                let rawName = url.deletingPathExtension().lastPathComponent
                let alt = rawName.isEmpty ? "图片" : rawName
                tokens.append("![\(alt)](\(rel))")
            }
        }
        guard !tokens.isEmpty else { return }
        let addition = tokens.joined(separator: "\n")
        if text.isEmpty {
            text = addition + "\n"
        } else if text.hasSuffix("\n") {
            text += addition + "\n"
        } else {
            text += "\n" + addition + "\n"
        }
    }

    private static func alignedToMinute(_ date: Date) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.second = 0
        return cal.date(from: comps) ?? date
    }

    private var dueButton: some View {
        let dueAt = note?.dueAt
        let overdue = note?.isOverdue == true
        let active = overlayState.showDuePicker || dueAt != nil
        return Button {
            dueDraft = dueAt ?? Self.alignedToMinute(Date().addingTimeInterval(3600))
            withAnimation(Theme.quickSpring) {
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
        .pointingHandCursor()
    }
}
