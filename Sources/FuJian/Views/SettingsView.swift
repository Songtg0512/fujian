import AppKit
import FuJianCore
import ServiceManagement
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case position = "屏风方位"
    case seam = "贴边唤出"
    case shanshui = "画境字格"
    case groupsAndKeys = "卷宗热键"

    var id: String { rawValue }

    var seal: String {
        switch self {
        case .position: return "位"
        case .seam: return "签"
        case .shanshui: return "墨"
        case .groupsAndKeys: return "卷"
        }
    }

    var caption: String {
        switch self {
        case .position: return "四缘栖止 · 多屏归属"
        case .seam: return "微签形态 · 单笺抽展"
        case .shanshui: return "五色水墨 · 宋楷苹文"
        case .groupsAndKeys: return "分卷名录 · 快捷呼召"
        }
    }

    func displayTitle(for palette: ShanshuiPalette) -> String {
        guard palette.isAnime else { return rawValue }
        switch self {
        case .position: return "贴靠方位"
        case .seam: return "贴边与气泡"
        case .shanshui: return "主题与字体"
        case .groupsAndKeys: return "分类与热键"
        }
    }

    func displayCaption(for palette: ShanshuiPalette) -> String {
        guard palette.isAnime else { return caption }
        switch self {
        case .position: return "四边停靠 · 多屏策略"
        case .seam: return palette.isManga ? "漫格微签 · 台词气泡" : "猫耳贴纸 · 悬停气泡"
        case .shanshui: return palette.isManga ? "波普漫画 · 圆体字格" : "萌宠手账 · 元气圆体"
        case .groupsAndKeys: return "分类贴纸 · 全局热键"
        }
    }

    func displaySeal(for palette: ShanshuiPalette) -> String {
        guard palette.isAnime else { return seal }
        switch self {
        case .position: return "边"
        case .seam: return palette.isManga ? "漫" : "萌"
        case .shanshui: return "风"
        case .groupsAndKeys: return "类"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var updateManager: UpdateManager
    let onResetPosition: () -> Void
    let onRevealStorage: () -> Void
    var onPreviewPeekStyle: () -> Void = {}
    var onPreviewDueAlert: () -> Void = {}
    var onCheckUpdates: () -> Void = {}
    var onCloseWindow: () -> Void = {}
    var onMinimizeWindow: () -> Void = {}
    var onRecenterWindow: () -> Void = {}

    @State private var selectedSection: SettingsSection = .position
    @State private var recordingTarget: RecordingTarget?
    @State private var keyMonitor: Any?
    @State private var newGroupName = ""
    @State private var newGroupSeal = ""
    @State private var newGroupColor: NoteColor = .yuanshan
    @State private var launchAtLoginEnabled = LaunchAtLogin.isRegistered

    private enum RecordingTarget {
        case newNote, toggleBoard
    }

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences)
    }
    private var fontMode: TypographyMode { preferences.typographyMode }

    var body: some View {
        ShanshuiFrostedContainer(
            palette: palette,
            density: preferences.mountainDensity == .plain ? .plain : .mist,
            cornerRadius: 12,
            showCorners: true
        ) {
            HStack(spacing: 0) {
                folioSidebar
                wusilanDoubleSpine
                detailFolio
            }
        }
        .frame(width: Layout.settingsSize.width, height: Layout.settingsSize.height)
        .ignoresSafeArea()
        .onAppear {
            launchAtLoginEnabled = LaunchAtLogin.isRegistered
        }
        .onDisappear {
            stopRecording()
        }
    }

    // MARK: - Song-Dynasty Wusilan Double Vertical Spine (乌丝栏双竖界格)

    private var wusilanDoubleSpine: some View {
        HStack(spacing: 2.5) {
            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.9)
            Rectangle()
                .fill(palette.wusilanLine)
                .frame(width: 0.65)
        }
        .padding(.vertical, 14)
    }

    // MARK: - Left Folio Index Sidebar

    private var folioSidebar: some View {
        ZStack {
            NativeWindowDragArea()

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    InPageWindowControls(
                        onClose: onCloseWindow,
                        onMinimize: onMinimizeWindow,
                        onRecenter: onRecenterWindow
                    )
                    Spacer()
                }
                .padding(.bottom, 14)

                HStack(spacing: 10) {
                    XilingSealStamp(
                        text: palette.copy.brandBadge,
                        variant: .whiteCut,
                        fontSize: 12.0,
                        sealColor: palette.sealRed,
                        palette: palette
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(palette.copy.settingsTitle)
                            .font(FuJianTypography.titleFont(16, mode: fontMode, weight: .bold))
                            .foregroundStyle(palette.inkJiao)
                        Text(palette.copy.settingsSubtitle)
                            .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                            .foregroundStyle(palette.inkDan)
                    }
                }
                .allowsHitTesting(false)
                .padding(.bottom, 12)

                // Quick 1-click Visual World Switcher inside Sidebar
                HStack(spacing: 4) {
                    ForEach(VisualStyle.allCases, id: \.self) { style in
                        let isSel = preferences.visualStyle == style
                        Button {
                            withAnimation(Theme.quickSpring) {
                                preferences.selectVisualStyle(style)
                            }
                        } label: {
                            Text(style == .shanshui ? "宋韵水墨" : "卡通动漫")
                                .font(FuJianTypography.titleFont(10.8, mode: fontMode, weight: isSel ? .bold : .medium))
                                .foregroundStyle(isSel ? palette.pillActiveText : palette.inkNong)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4.5)
                                .background(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 4.5, style: .continuous)
                                        .fill(isSel ? palette.pillActiveBg : palette.seamBg)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 4.5, style: .continuous)
                                        .strokeBorder(
                                            isSel ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder,
                                            lineWidth: palette.isManga ? 1.4 : 0.8
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.bottom, 12)

                WusilanRule(palette: palette, verticalPadding: 0)
                    .padding(.bottom, 10)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(SettingsSection.allCases) { section in
                        sidebarChapterRow(section)
                    }
                }

                Spacer(minLength: 12)

                WusilanRule(palette: palette, verticalPadding: 0)
                    .padding(.bottom, 10)

                VStack(alignment: .leading, spacing: 6) {
                    Text("在办 \(store.activeNotes.count) \(palette.copy.noteUnit) · 共 \(store.orderedGroups.count) \(palette.copy.groupUnit)")
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkQing)
                        .allowsHitTesting(false)

                    Button(action: onRevealStorage) {
                        HStack(spacing: 5) {
                            Text("打开本地数据目录")
                                .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                            Text("▸")
                                .font(FuJianTypography.bodyFont(11, mode: fontMode))
                        }
                        .foregroundStyle(palette.inkNong)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 16)
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .frame(width: 206)
    }

    private func sidebarChapterRow(_ section: SettingsSection) -> some View {
        let active = selectedSection == section
        return Button {
            stopRecording()
            withAnimation(Theme.quickSpring) {
                selectedSection = section
            }
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(active ? palette.sealRed : Color.clear)
                    .frame(width: 2.2, height: 26)

                Text(section.displaySeal(for: palette))
                    .font(FuJianTypography.sealFont(12, style: palette.visualStyle))
                    .frame(width: 24, height: 24)
                    .background(
                        RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 4, style: .continuous)
                            .fill(active ? (palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed) : palette.seamBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 4, style: .continuous)
                            .strokeBorder(active ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.8)
                    )
                    .foregroundStyle(active ? (palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xF7F6F1)) : palette.inkNong)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(section.displayTitle(for: palette))
                        .font(FuJianTypography.titleFont(13.2, mode: fontMode, weight: active ? .bold : .semibold))
                        .foregroundStyle(palette.inkJiao)
                    Text(section.displayCaption(for: palette))
                        .font(FuJianTypography.bodyFont(10, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }

                Spacer(minLength: 0)
            }
            .padding(.vertical, 7)
            .padding(.trailing, 8)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(active ? palette.inkWash : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Right Editorial Folio Pane

    private var activeChapterTitle: (title: String, subtitle: String) {
        if palette.isAnime {
            switch selectedSection {
            case .position:
                return ("屏幕贴边方位与多显示器归属", "点选屏幕四边或拖动滑块，定制贴纸微签的栖身位置")
            case .seam:
                return ("贴边贴纸造型与悬停气泡", "静默贴靠屏幕边缘；鼠标悬停哪一枚，只单独弹出那一张便签气泡")
            case .shanshui:
                return ("主题流派、动漫画风与字体", "一键切换「宋韵水墨」与「卡通动漫（萌宠手账 / 波普漫画）」全套视觉")
            case .groupsAndKeys:
                return ("分类标签与全局快捷键", "管理分类名称、徽章单字与主题配色，定制随手呼出的全局热键")
            }
        }
        switch selectedSection {
        case .position:
            return ("屏风贴靠方位与多屏归属", "点选屏风四缘或拨动墨尺，精准安顿微签栖止之处")
        case .seam:
            return ("贴边微签形态与单笺抽展", "静默齐整贴靠屏缘；悬停哪一枚，仅单独抽出该张水墨便笺")
        case .shanshui:
            return ("水墨山水画境与字格", "生宣为底，墨分五色，西泠一点朱砂；亦可在上方一键切入卡通动漫流派")
        case .groupsAndKeys:
            return ("分类卷宗与全局热键", "整饬分类卷宗名录与矿物设色，定制随手呼召的全局快捷键")
        }
    }

    private var detailFolio: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Draggable sticky top chapter header banner
            ZStack(alignment: .leading) {
                NativeWindowDragArea()
                VStack(alignment: .leading, spacing: 12) {
                    chapterHeading(activeChapterTitle.title, subtitle: activeChapterTitle.subtitle)
                    WusilanRule(palette: palette, verticalPadding: 0)
                }
                .allowsHitTesting(false)
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 10)
            }
            .fixedSize(horizontal: false, vertical: true)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    switch selectedSection {
                    case .position:
                        positionFolio
                    case .seam:
                        seamFolio
                    case .shanshui:
                        shanshuiFolio
                    case .groupsAndKeys:
                        groupsAndKeysFolio
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 8)
                .padding(.bottom, 26)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - 1. 屏风方位

    private var positionFolio: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 12) {
                ScreenAnchorPreview(
                    edge: preferences.anchor.edge,
                    fraction: preferences.anchor.fraction,
                    palette: palette,
                    fontMode: fontMode,
                    onSelectEdge: { side in
                        preferences.setEdgeSide(side)
                    }
                )

                HStack(spacing: 8) {
                    ForEach(EdgeSide.allCases, id: \.self) { side in
                        xuanSegmentChip(
                            title: side.displayName,
                            selected: preferences.anchor.edge == side,
                            expand: true
                        ) {
                            preferences.setEdgeSide(side)
                        }
                    }
                }
            }

            WusilanRule(palette: palette)

            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text(preferences.anchor.edge.isVertical ? "边缘垂直位置（靠下 ↔ 靠上）" : "边缘水平位置（靠左 ↔ 靠右）")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    Spacer()
                    Text("\(Int((preferences.anchor.fraction * 100).rounded()))%")
                        .font(FuJianTypography.monoFont(12))
                        .foregroundStyle(palette.sealRed)
                }

                ShanshuiBrushSlider(
                    value: Binding(
                        get: { Double(preferences.anchor.fraction) },
                        set: { preferences.setEdgeFraction(CGFloat($0)) }
                    ),
                    range: 0.10...0.90,
                    step: 0.01,
                    palette: palette
                )

                HStack(spacing: 8) {
                    ForEach([(0.22, "22% 偏前"), (0.50, "50% 正中"), (0.78, "78% 偏后")], id: \.0) { val, label in
                        let near = abs(Double(preferences.anchor.fraction) - val) < 0.02
                        Button(label) {
                            preferences.setEdgeFraction(CGFloat(val))
                        }
                        .buttonStyle(.plain)
                        .font(FuJianTypography.bodyFont(11, mode: fontMode, weight: near ? .semibold : .regular))
                        .foregroundStyle(near ? palette.inkJiao : palette.inkDan)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                .fill(near ? palette.seamBg : palette.inkWash)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                                .strokeBorder(near ? palette.boardBorder : Color.clear, lineWidth: 0.8)
                        )
                    }
                    Spacer()
                    Button("重置回左缘正中", action: onResetPosition)
                        .buttonStyle(.plain)
                        .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.sealRed)
                }
            }

            WusilanRule(palette: palette)

            folioSwitchRow(
                title: "锁定贴边位置",
                subtitle: "开启后滑过或误按微签不再触发拖拽换边，方位仅由此页调控",
                isOn: $preferences.isPositionLocked
            )

            WusilanRule(palette: palette)

            VStack(alignment: .leading, spacing: 9) {
                Text("多显示器归属策略")
                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)

                HStack(spacing: 8) {
                    ForEach(ScreenStrategy.allCases, id: \.self) { item in
                        xuanSegmentChip(
                            title: item.title,
                            selected: preferences.screenStrategy == item,
                            expand: true
                        ) {
                            preferences.screenStrategy = item
                        }
                    }
                }
            }
        }
    }

    // MARK: - 2. 贴边唤出

    private var seamFolio: some View {
        VStack(alignment: .leading, spacing: 18) {
            if palette.isAnime {
                VStack(alignment: .leading, spacing: 10) {
                    Text("卡通动漫贴边形态（五式可选）")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                        spacing: 10
                    ) {
                        ForEach(AnimeEdgeMode.allCases, id: \.self) { mode in
                            animeEdgeFormCard(mode: mode)
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("贴边收起形态（六式可选）")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)

                    LazyVGrid(
                        columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3),
                        spacing: 10
                    ) {
                        ForEach(SeamDisplayMode.allCases, id: \.self) { mode in
                            edgeFormCard(
                                mode: mode,
                                shortTitle: mode.shortTitle,
                                desc: mode.settingsDesc
                            )
                        }
                    }
                }
            }

            if preferences.supportsCurrentSingleNotePeek {
                WusilanRule(palette: palette)

                if palette.isAnime {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("边缘悬停预览卡片（四式可选）")
                                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                                    .foregroundStyle(palette.inkJiao)
                                Text("鼠标移至屏幕边缘贴边微签时，在旁边单独弹出的便签预览造型（点击下方卡片即可真机试览）")
                                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                                    .foregroundStyle(palette.inkDan)
                            }
                            Spacer()
                            previewTriggerButton(title: "试览悬停效果", action: onPreviewPeekStyle)
                        }

                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(AnimePeekStyle.allCases, id: \.self) { item in
                                animePeekStyleCard(item)
                            }
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("边缘悬停预览卡片（五式可选）")
                                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                                    .foregroundStyle(palette.inkJiao)
                                Text("鼠标移至屏幕边缘贴边微签时，在旁边单独弹出的便签预览造型（点击下方卡片即可真机试览）")
                                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                                    .foregroundStyle(palette.inkDan)
                            }
                            Spacer()
                            previewTriggerButton(title: "试览悬停效果", action: onPreviewPeekStyle)
                        }

                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(NotePeekStyle.allCases, id: \.self) { item in
                                peekStyleCard(item)
                            }
                        }
                    }
                }

                WusilanRule(palette: palette)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("边缘显露微签上限")
                            .font(FuJianTypography.titleFont(13, mode: fontMode))
                            .foregroundStyle(palette.inkJiao)
                        Text("超出此数量的活跃便笺自动折叠为底部 +N 微章")
                            .font(FuJianTypography.bodyFont(11, mode: fontMode))
                            .foregroundStyle(palette.inkDan)
                    }
                    Spacer()
                    ShanshuiCounterStepper(
                        value: $preferences.slipMaxCount,
                        range: SeamSizing.slipCountRange,
                        unit: "枚",
                        palette: palette,
                        fontMode: fontMode
                    )
                }
            }

            WusilanRule(palette: palette)

            VStack(alignment: .leading, spacing: 10) {
                Text("悬停与唤出规制")
                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)

                HStack(spacing: 8) {
                    ForEach(EdgeTriggerMode.allCases, id: \.self) { mode in
                        let concise: String = {
                            switch mode {
                            case .peekTabsClickBoard: return "悬停即展单笺"
                            case .hoverAndClick: return "驻留延迟单展"
                            case .hotkeyOnly: return "仅快捷键唤出"
                            }
                        }()
                        xuanSegmentChip(
                            title: concise,
                            selected: preferences.triggerMode == mode,
                            expand: true
                        ) {
                            preferences.triggerMode = mode
                        }
                    }
                }

                if preferences.triggerMode == .hoverAndClick {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("单笺悬停驻留延迟（防止光标划过边缘误弹）")
                                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                                .foregroundStyle(palette.inkDan)
                            Spacer()
                            Text("\(preferences.hoverOpenDelayMs) ms")
                                .font(FuJianTypography.monoFont(11.5))
                                .foregroundStyle(palette.sealRed)
                        }
                        ShanshuiBrushSlider(
                            value: Binding(
                                get: { Double(preferences.hoverOpenDelayMs) },
                                set: { preferences.hoverOpenDelayMs = Int($0.rounded()) }
                            ),
                            range: 60...800,
                            step: 20,
                            palette: palette
                        )
                    }
                    .padding(.top, 4)
                }
            }

            WusilanRule(palette: palette)

            folioSwitchRow(
                title: palette.isAnime ? "到点主动弹出提醒卡片" : "到点主动弹出「司晨响笺」提醒",
                subtitle: "便签抵达设定提醒时间时主动在屏角弹出卡片，可一键搞定、延后 10 分钟或关闭",
                isOn: $preferences.enableDueAlertPopup
            )

            if preferences.enableDueAlertPopup {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(palette.isAnime ? "定时到点提醒弹窗（三式可选）" : "定时到点提醒弹窗（五式可选）")
                                .font(FuJianTypography.titleFont(13, mode: fontMode))
                                .foregroundStyle(palette.inkJiao)
                            Text("为便签设定提醒时间后，到点时自动在屏幕角落弹出的主动提醒卡片（点击下方卡片即可真机试览）")
                                .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                                .foregroundStyle(palette.inkDan)
                        }

                        Spacer()

                        previewTriggerButton(
                            title: palette.isAnime ? "试览提醒效果" : "试览响笺效果",
                            action: onPreviewDueAlert
                        )
                    }

                    if palette.isAnime {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(AnimeAlertStyle.allCases, id: \.self) { item in
                                animeDueAlertStyleCard(item)
                            }
                        }
                    } else {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            ForEach(DueAlertStyle.allCases, id: \.self) { item in
                                dueAlertStyleCard(item)
                            }
                        }
                    }
                }
                .padding(.top, 2)
            }

            folioSwitchRow(
                title: "司晨清磬提示音",
                subtitle: "便笺到点弹出提醒时伴随一声清越提示音，并同步推送 macOS 通知横幅",
                isOn: $preferences.enableDueSound
            )

            WusilanRule(palette: palette)

            folioSwitchRow(
                title: "全屏应用激活时自动隐匿",
                subtitle: "观影、演示或进入 macOS 全屏空间时暂隐边缘微签，退出全屏自动复现",
                isOn: $preferences.hideInFullscreenApps
            )
        }
    }

    private func edgeFormCard(mode: SeamDisplayMode, shortTitle: String, desc: String) -> some View {
        let selected = preferences.seamDisplayMode == mode
        return Button {
            preferences.seamDisplayMode = mode
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    EdgeFormDiagramIcon(mode: mode, palette: palette, isSelected: selected)
                    Spacer()
                    if selected {
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(palette.sealRed)
                            .frame(width: 7, height: 7)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(shortTitle)
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                    Text(desc)
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(
                        selected ? palette.sealRed : palette.boardBorder,
                        lineWidth: selected ? 1.25 : 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func previewTriggerButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text("试")
                    .font(FuJianTypography.sealFont(9.5, style: palette.visualStyle))
                    .foregroundStyle(Color(hex: 0xFAF7F0))
                    .frame(width: 14, height: 14)
                    .background(
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .fill(palette.sealRed)
                    )
                Text(title)
                    .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.sealRed)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 5, style: .continuous)
                    .fill(palette.sealRedWash)
            )
            .overlay(
                RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 5, style: .continuous)
                    .strokeBorder(palette.sealRed.opacity(0.45), lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func peekStyleCard(_ item: NotePeekStyle) -> some View {
        let selected = preferences.notePeekStyle == item
        return Button {
            preferences.notePeekStyle = item
            DispatchQueue.main.async { onPreviewPeekStyle() }
        } label: {
            HStack(spacing: 10) {
                PeekStyleDiagramIcon(style: item, palette: palette, isSelected: selected)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                    Text(item.subtitle)
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                if selected {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(palette.sealRed)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(
                        selected ? palette.sealRed : palette.boardBorder,
                        lineWidth: selected ? 1.25 : 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func dueAlertStyleCard(_ item: DueAlertStyle) -> some View {
        let selected = preferences.dueAlertStyle == item
        return Button {
            preferences.dueAlertStyle = item
            DispatchQueue.main.async { onPreviewDueAlert() }
        } label: {
            HStack(spacing: 10) {
                DueAlertStyleDiagramIcon(style: item, palette: palette, isSelected: selected)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                    Text(item.subtitle)
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                if selected {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(palette.sealRed)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                    .strokeBorder(
                        selected ? palette.sealRed : palette.boardBorder,
                        lineWidth: selected ? 1.25 : 0.8
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func animeEdgeFormCard(mode: AnimeEdgeMode) -> some View {
        let selected = preferences.animeEdgeMode == mode
        let corner: CGFloat = palette.isKawaii ? 13 : 8
        return Button {
            preferences.animeEdgeMode = mode
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    AnimeEdgeFormDiagramIcon(mode: mode, palette: palette, isSelected: selected)
                    Spacer()
                    if selected {
                        Circle()
                            .fill(palette.sealRed)
                            .frame(width: 8, height: 8)
                    }
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(mode.shortTitle)
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                    Text(mode.settingsDesc)
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(
                        selected ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder,
                        lineWidth: selected ? (palette.isManga ? 2.0 : 1.4) : 0.9
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func animePeekStyleCard(_ item: AnimePeekStyle) -> some View {
        let selected = preferences.animePeekStyle == item
        let corner: CGFloat = palette.isKawaii ? 12 : 8
        return Button {
            preferences.animePeekStyle = item
            DispatchQueue.main.async { onPreviewPeekStyle() }
        } label: {
            HStack(spacing: 10) {
                AnimePeekStyleDiagramIcon(style: item, palette: palette, isSelected: selected)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                    Text(item.subtitle)
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                if selected {
                    Circle()
                        .fill(palette.sealRed)
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(
                        selected ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder,
                        lineWidth: selected ? (palette.isManga ? 2.0 : 1.4) : 0.9
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func animeDueAlertStyleCard(_ item: AnimeAlertStyle) -> some View {
        let selected = preferences.animeAlertStyle == item
        let corner: CGFloat = palette.isKawaii ? 12 : 8
        return Button {
            preferences.animeAlertStyle = item
            DispatchQueue.main.async { onPreviewDueAlert() }
        } label: {
            HStack(spacing: 10) {
                AnimeAlertStyleDiagramIcon(style: item, palette: palette, isSelected: selected)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                    Text(item.subtitle)
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                if selected {
                    Circle()
                        .fill(palette.sealRed)
                        .frame(width: 8, height: 8)
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(
                        selected ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder,
                        lineWidth: selected ? (palette.isManga ? 2.0 : 1.4) : 0.9
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 3. 画境字格 / 主题与字体

    private var shanshuiFolio: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Top-level Master Visual World Switcher
            VStack(alignment: .leading, spacing: 10) {
                Text("主题视觉流派（全套联动切换）")
                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)

                HStack(spacing: 10) {
                    ForEach(VisualStyle.allCases, id: \.self) { style in
                        let selected = preferences.visualStyle == style
                        let corner: CGFloat = palette.isKawaii ? 13 : 8.5
                        Button {
                            withAnimation(Theme.quickSpring) {
                                preferences.selectVisualStyle(style)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: style == .shanshui ? "mountain.2.fill" : "sparkles")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(selected ? palette.sealRed : palette.inkNong)
                                    .frame(width: 30, height: 30)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(selected ? palette.sealRedWash : palette.inkWash)
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(style.title)
                                        .font(FuJianTypography.titleFont(13.5, mode: fontMode, weight: .bold))
                                        .foregroundStyle(palette.inkJiao)
                                    Text(style.subtitle)
                                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                                        .foregroundStyle(palette.inkDan)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 2)
                            }
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.55))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .strokeBorder(
                                        selected ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder,
                                        lineWidth: selected ? (palette.isManga ? 2.1 : 1.4) : 0.85
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            WusilanRule(palette: palette)

            if palette.isAnime {
                VStack(alignment: .leading, spacing: 10) {
                    Text("卡通动漫画风（A 萌宠手账 / B 波普漫画）")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)

                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(AnimeThemeMode.allCases, id: \.self) { item in
                            AnimeThemeSwatchCard(
                                mode: item,
                                selected: preferences.animeThemeMode == item,
                                activePalette: palette,
                                fontMode: fontMode
                            ) {
                                withAnimation(Theme.quickSpring) {
                                    preferences.selectAnimeTheme(item)
                                }
                            }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("山水画境设色")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)

                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(ShanshuiThemeMode.allCases, id: \.self) { item in
                            ThemeSwatchCard(
                                mode: item,
                                selected: preferences.themeMode == item,
                                activePalette: palette,
                                fontMode: fontMode
                            ) {
                                preferences.themeMode = item
                            }
                        }
                    }
                }
            }

            WusilanRule(palette: palette)

            HStack {
                Text(palette.isAnime ? "纸面插画与纹理细节" : "背景远山水墨浓淡")
                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(ShanshuiMountainDensity.allCases, id: \.self) { item in
                        let label: String = {
                            guard palette.isAnime else { return item.title }
                            switch item {
                            case .mist: return palette.isManga ? "轻柔网点" : "柔和点阵"
                            case .layered: return palette.isManga ? "速度网点" : "云朵猫爪"
                            case .plain: return "纯净底纸"
                            }
                        }()
                        xuanSegmentChip(
                            title: label,
                            selected: preferences.mountainDensity == item
                        ) {
                            preferences.mountainDensity = item
                        }
                    }
                }
            }

            WusilanRule(palette: palette)

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("字体排版风骨")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    Spacer()
                    HStack(spacing: 5) {
                        ForEach(NoteFontSize.allCases, id: \.self) { sizeItem in
                            xuanSegmentChip(
                                title: sizeItem.title,
                                selected: preferences.noteFontSize == sizeItem
                            ) {
                                preferences.noteFontSize = sizeItem
                            }
                        }
                    }
                }

                HStack(spacing: 8) {
                    ForEach(TypographyMode.allCases, id: \.self) { modeItem in
                        let selected = preferences.typographyMode == modeItem
                        Button {
                            preferences.typographyMode = modeItem
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(palette.isAnime ? "浮笺好心情" : "溪山行旅")
                                    .font(FuJianTypography.titleFont(13.8, mode: modeItem, weight: .bold))
                                    .foregroundStyle(palette.inkJiao)
                                    .lineLimit(1)
                                Text(modeItem.title)
                                    .font(FuJianTypography.bodyFont(10.5, mode: modeItem))
                                    .foregroundStyle(selected ? palette.sealRed : palette.inkDan)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(selected ? palette.seamBg : palette.inkWash.opacity(0.65))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(
                                        selected ? palette.sealRed : palette.boardBorder,
                                        lineWidth: selected ? 1.2 : 0.8
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            WusilanRule(palette: palette)

            folioSwitchRow(
                title: "总览视图默认隐去「已毕」便笺",
                subtitle: "在「全卷」与各分卷中仅聚焦在办事项，已完结便笺归入「已毕」专卷",
                isOn: $preferences.hideCompletedOnBoard
            )
        }
    }

    // MARK: - 4. 卷宗热键（无任何 Agent Skill 冗余项）

    private var groupsAndKeysFolio: some View {
        let inboxTitle = palette.groupName(store.inboxGroup)
        return VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(palette.isAnime ? (palette.isManga ? "分镜分类列表" : "手账分类列表") : "分类卷宗名录")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    Spacer()
                    Text("未指定分类的随手记自动归入「\(inboxTitle)」")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }

                VStack(spacing: 0) {
                    ForEach(Array(store.orderedGroups.enumerated()), id: \.element.id) { index, grp in
                        groupLedgerRow(grp, isFirst: index == 0, isLast: index == store.orderedGroups.count - 1)
                        if index < store.orderedGroups.count - 1 {
                            Rectangle()
                                .fill(palette.wusilanLine)
                                .frame(height: 0.7)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.seamBg.opacity(0.72))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                )

                newGroupComposerBar
            }

            WusilanRule(palette: palette)

            VStack(alignment: .leading, spacing: 11) {
                Text("全局呼召热键")
                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)

                hotKeyRow(
                    title: palette.isAnime ? palette.copy.newNoteShort : "研墨题新笺",
                    subtitle: palette.isAnime ? "在任意应用中即刻唤出便签编辑窗" : "在任意应用中即刻唤出宣纸题笺窗",
                    binding: preferences.newNoteHotKey,
                    isRecording: recordingTarget == .newNote,
                    onRecord: { startRecording(.newNote) },
                    onReset: { preferences.newNoteHotKey = .defaultNewNote }
                )

                hotKeyRow(
                    title: palette.isAnime ? "打开 / 收起总览" : "展卷 / 收卷",
                    subtitle: palette.isAnime ? "一键展开或收起全局总览面板" : "一键铺开或收拢全局山水笺匣",
                    binding: preferences.toggleBoardHotKey,
                    isRecording: recordingTarget == .toggleBoard,
                    onRecord: { startRecording(.toggleBoard) },
                    onReset: { preferences.toggleBoardHotKey = .defaultToggleBoard }
                )
            }

            WusilanRule(palette: palette)

            folioSwitchRow(
                title: "登录 macOS 时自动启动浮笺",
                subtitle: "开机后静默栖于屏幕边缘与顶部菜单栏，随时待命",
                isOn: Binding(
                    get: { launchAtLoginEnabled },
                    set: { newVal in
                        try? LaunchAtLogin.setEnabled(newVal)
                        launchAtLoginEnabled = LaunchAtLogin.isRegistered
                    }
                )
            )

            WusilanRule(palette: palette)

            updatePushSettingsBlock
        }
    }

    private var updatePushSettingsBlock: some View {
        let btnCorner: CGFloat = palette.isKawaii ? 9 : 5.5
        let hasNew = updateManager.availableUpdate
        return VStack(alignment: .leading, spacing: 11) {
            folioSwitchRow(
                title: "自动检查并推送新版本更新",
                subtitle: "后台静默检测 GitHub Releases 新版本，有更新时自动弹出升级提醒并支持一键替换重启",
                isOn: $preferences.autoCheckUpdates
            )

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text("当前版本 v\(updateManager.currentVersionString)")
                            .font(FuJianTypography.titleFont(12.5, mode: fontMode, weight: .semibold))
                            .foregroundStyle(palette.inkJiao)

                        if let info = hasNew {
                            Text("新版本 \(info.tag) 可更新")
                                .font(FuJianTypography.bodyFont(10.5, mode: fontMode, weight: .semibold))
                                .foregroundStyle(palette.sealRed)
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 1.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(palette.sealRedWash)
                                )
                        }
                    }

                    Text(updateStatusCaption)
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }

                Spacer()

                Button(action: onCheckUpdates) {
                    HStack(spacing: 4.5) {
                        Image(systemName: hasNew != nil ? "arrow.down.circle.fill" : "arrow.triangle.2.circlepath")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(hasNew.map { "查看并升级 \($0.tag)" } ?? "检查更新")
                            .font(FuJianTypography.titleFont(11.4, mode: fontMode, weight: .semibold))
                    }
                    .foregroundStyle(
                        hasNew != nil
                            ? (palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                            : palette.inkJiao
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                            .fill(
                                hasNew != nil
                                    ? (palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                                    : palette.seamBg
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                            .strokeBorder(
                                hasNew != nil
                                    ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed)
                                    : palette.boardBorder,
                                lineWidth: palette.isManga ? 1.4 : 0.85
                            )
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
    }

    private var updateStatusCaption: String {
        switch updateManager.phase {
        case .checking:
            return "正在连接 GitHub Releases 检查更新…"
        case .upToDate(let ver, _):
            return "已是最新版本（v\(ver)）"
        case .updateAvailable(let info):
            return "已发布 \(info.tag)，支持 SHA-256 校验后一键自动替换重启"
        case .downloading(_, let pct, _, _):
            return String(format: "正在下载更新包（%.0f%%）…", pct * 100)
        case .verifying:
            return "正在校验安装包 SHA-256 摘要…"
        case .installing:
            return "正在安装更新并准备重启…"
        case .manualReplaceReady(let info, _):
            return "\(info.tag) 已下载完成，请在访达中拖入应用程序覆盖"
        case .error(let msg, _):
            return msg
        case .idle:
            return "点击右侧「检查更新」可立即向 GitHub 查询最新发行包"
        }
    }

    private func groupLedgerRow(_ grp: TagGroup, isFirst: Bool, isLast: Bool) -> some View {
        let wash = palette.cardStyle(for: grp.defaultColor)
        let activeNotesInGroup = store.activeNotes.filter { store.resolvedGroup(for: $0).id == grp.id }.count
        let gName = palette.groupName(grp)
        let gSeal = palette.groupSeal(grp)
        let inboxTitle = palette.groupName(store.inboxGroup)

        return HStack(spacing: 10) {
            Text(gSeal)
                .font(FuJianTypography.sealFont(11.5, style: palette.visualStyle))
                .frame(width: 23, height: 23)
                .background(
                    RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 4, style: .continuous)
                        .fill(wash.tabFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 4, style: .continuous)
                        .strokeBorder(palette.isManga ? Color(hex: 0x111111) : wash.border, lineWidth: palette.isManga ? 1.3 : 0.85)
                )
                .foregroundStyle(palette.inkJiao)

            Text(gName)
                .font(FuJianTypography.titleFont(12.8, mode: fontMode, weight: .semibold))
                .foregroundStyle(palette.inkJiao)

            HStack(spacing: 4) {
                Circle()
                    .fill(wash.capsuleColor)
                    .frame(width: 6.5, height: 6.5)
                Text(grp.defaultColor.displayName(for: preferences.visualStyle, animeMode: preferences.animeThemeMode))
                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(palette.inkWash)
            )

            if activeNotesInGroup > 0 {
                Text("\(activeNotesInGroup) \(palette.copy.noteUnit)")
                    .font(FuJianTypography.monoFont(10.2))
                    .foregroundStyle(palette.inkQing)
            }

            Spacer()

            HStack(spacing: 4) {
                Button {
                    store.moveGroup(id: grp.id, offset: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isFirst ? palette.inkQing.opacity(0.35) : palette.inkDan)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isFirst)

                Button {
                    store.moveGroup(id: grp.id, offset: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isLast ? palette.inkQing.opacity(0.35) : palette.inkDan)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isLast)

                if !grp.isSystemInbox && grp.id != TagGroup.inboxID {
                    Button {
                        store.deleteGroup(id: grp.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(palette.sealRed)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(palette.isAnime ? "移除此分类（分类内便签将自动归入\(inboxTitle)）" : "移除此卷（卷内便笺将自动归入拾遗）")
                } else {
                    Text(palette.isAnime ? "默认收容" : "收容卷")
                        .font(FuJianTypography.bodyFont(10, mode: fontMode))
                        .foregroundStyle(palette.inkQing)
                        .frame(width: 48, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 7)
    }

    private var newGroupComposerBar: some View {
        let canCreate = !newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(spacing: 8) {
            TextField(palette.isAnime ? "新分类名（如：追番）" : "新卷宗名（如：读书）", text: $newGroupName)
                .textFieldStyle(.plain)
                .font(FuJianTypography.bodyFont(12, mode: fontMode))
                .foregroundStyle(palette.inkJiao)
                .padding(.horizontal, 9)
                .padding(.vertical, 5.5)
                .frame(width: 146)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                )

            TextField(palette.isAnime ? "徽字" : "印字", text: $newGroupSeal)
                .textFieldStyle(.plain)
                .font(FuJianTypography.sealFont(12, style: palette.visualStyle))
                .foregroundStyle(palette.inkJiao)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
                .padding(.vertical, 5.5)
                .frame(width: 50)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                )

            HStack(spacing: 6) {
                ForEach(NoteColor.allCases, id: \.self) { colorItem in
                    let wash = palette.cardStyle(for: colorItem)
                    let active = newGroupColor == colorItem
                    Button {
                        newGroupColor = colorItem
                    } label: {
                        Circle()
                            .fill(wash.capsuleColor)
                            .frame(width: 15, height: 15)
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        active ? palette.sealRed : palette.boardBorder,
                                        lineWidth: active ? 2 : 0.8
                                    )
                                    .padding(-2)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(colorItem.displayName(for: preferences.visualStyle, animeMode: preferences.animeThemeMode))
                }
            }
            .padding(.horizontal, 6)

            Spacer(minLength: 4)

            Button {
                store.addGroup(name: newGroupName, sealCharacter: newGroupSeal, defaultColor: newGroupColor)
                newGroupName = ""
                newGroupSeal = ""
            } label: {
                Text(palette.isAnime ? "＋ 新建分类" : "＋ 添设新卷")
                    .font(FuJianTypography.titleFont(11.8, mode: fontMode, weight: .bold))
                    .foregroundStyle(canCreate ? Color(hex: 0xF7F6F1) : palette.inkQing)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .fill(canCreate ? palette.sealRed : palette.inkWash)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canCreate)
        }
    }

    // MARK: - Editorial Primitives

    private func chapterHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(FuJianTypography.titleFont(18, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.inkJiao)
            Text(subtitle)
                .font(FuJianTypography.bodyFont(11.8, mode: fontMode))
                .foregroundStyle(palette.inkDan)
        }
    }

    private func folioSwitchRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2.5) {
                Text(title)
                    .font(FuJianTypography.titleFont(13, mode: fontMode))
                    .foregroundStyle(palette.inkJiao)
                Text(subtitle)
                    .font(FuJianTypography.bodyFont(11.2, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }
            Spacer()
            ShanshuiInkSwitch(isOn: isOn, palette: palette)
        }
    }

    private func xuanSegmentChip(
        title: String,
        selected: Bool,
        expand: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(FuJianTypography.bodyFont(11.6, mode: fontMode, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? palette.pillActiveText : palette.inkJiao)
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .frame(maxWidth: expand ? .infinity : nil)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(selected ? palette.pillActiveBg : palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .strokeBorder(selected ? palette.pillActiveBg : palette.boardBorder, lineWidth: 0.85)
                )
        }
        .buttonStyle(.plain)
    }

    private func hotKeyRow(
        title: String,
        subtitle: String,
        binding: HotKeyBinding,
        isRecording: Bool,
        onRecord: @escaping () -> Void,
        onReset: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FuJianTypography.titleFont(12.6, mode: fontMode, weight: .semibold))
                    .foregroundStyle(palette.inkJiao)
                Text(subtitle)
                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }

            Spacer()

            Button(action: onRecord) {
                Text(isRecording ? "请按下新组合键…" : binding.label)
                    .font(FuJianTypography.monoFont(11.5))
                    .foregroundStyle(isRecording ? palette.sealRed : palette.inkJiao)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .fill(palette.seamBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .strokeBorder(
                                isRecording ? palette.sealRed : palette.boardBorder,
                                lineWidth: isRecording ? 1.2 : 0.9
                            )
                    )
            }
            .buttonStyle(.plain)

            Button("默认", action: onReset)
                .buttonStyle(.plain)
                .font(FuJianTypography.bodyFont(11, mode: fontMode))
                .foregroundStyle(palette.inkDan)
        }
    }

    private func startRecording(_ target: RecordingTarget) {
        stopRecording()
        recordingTarget = target
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            if let captured = HotKeyRecorderHelper.binding(from: event) {
                switch target {
                case .newNote: preferences.newNoteHotKey = captured
                case .toggleBoard: preferences.toggleBoardHotKey = captured
                }
                stopRecording()
                return nil
            }
            return event
        }
    }

    private func stopRecording() {
        recordingTarget = nil
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}
