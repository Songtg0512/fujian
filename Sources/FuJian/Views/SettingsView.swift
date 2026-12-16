import AppKit
import FuJianCore
import ServiceManagement
import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case position = "方位与多屏"
    case seam = "题签与触发"
    case shanshui = "水墨与字体"
    case groupsAndKeys = "卷宗与热键"

    var id: String { rawValue }
    var seal: String {
        switch self {
        case .position: return "位"
        case .seam: return "签"
        case .shanshui: return "墨"
        case .groupsAndKeys: return "卷"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    let onResetPosition: () -> Void
    let onRevealStorage: () -> Void
    let onShowSkillPrompt: () -> Void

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
        ShanshuiPalette.current(for: preferences.themeMode)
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
                sidebar
                Rectangle()
                    .fill(palette.wusilanLine)
                    .frame(width: 1)
                detailPane
            }
        }
        .frame(width: Layout.settingsSize.width, height: Layout.settingsSize.height)
        .onDisappear {
            stopRecording()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                XilingSealStamp(text: "浮笺", variant: .whiteCut, fontSize: 12, sealColor: palette.sealRed)
                VStack(alignment: .leading, spacing: 1) {
                    Text("偏好规制")
                        .font(FuJianTypography.titleFont(15, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    Text("一笺山水 · 顺手合度")
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }
            }
            .padding(.bottom, 10)

            ForEach(SettingsSection.allCases) { section in
                let active = selectedSection == section
                Button {
                    stopRecording()
                    selectedSection = section
                } label: {
                    HStack(spacing: 9) {
                        Text(section.seal)
                            .font(FuJianTypography.sealFont(11.5))
                            .frame(width: 22, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(active ? palette.sealRed : palette.inkWash)
                            )
                            .foregroundStyle(active ? Color(hex: 0xF7F6F1) : palette.inkNong)

                        Text(section.rawValue)
                            .font(FuJianTypography.titleFont(13, mode: fontMode, weight: active ? .bold : .medium))
                            .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(active ? palette.pillActiveBg : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Button(action: onRevealStorage) {
                HStack(spacing: 5) {
                    Image(systemName: "folder")
                        .font(.system(size: 10.5))
                    Text("打开数据卷宗目录")
                        .font(FuJianTypography.bodyFont(11, mode: fontMode))
                }
                .foregroundStyle(palette.inkDan)
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .frame(width: 186)
    }

    // MARK: - Detail Content

    private var detailPane: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch selectedSection {
                case .position:
                    positionSection
                case .seam:
                    seamSection
                case .shanshui:
                    shanshuiSection
                case .groupsAndKeys:
                    groupsAndKeysSection
                }
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - 1. 方位与多屏

    private var positionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("贴边方位与多屏协同", subtitle: "精确指定浮笺在屏幕四边的栖身位置，无需盲拖细线")

            settingCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("贴靠屏幕边缘")
                            .font(FuJianTypography.titleFont(13, mode: fontMode))
                            .foregroundStyle(palette.inkJiao)
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(EdgeSide.allCases, id: \.self) { side in
                                choiceChip(
                                    title: side.displayName,
                                    selected: preferences.anchor.edge == side
                                ) {
                                    preferences.setEdgeSide(side)
                                }
                            }
                        }
                    }

                    Divider().overlay(palette.wusilanLine)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(preferences.anchor.edge.isVertical ? "垂直偏移位置（靠下 ↔ 靠上）" : "水平偏移位置（靠左 ↔ 靠右）")
                                .font(FuJianTypography.bodyFont(12, mode: fontMode))
                                .foregroundStyle(palette.inkNong)
                            Spacer()
                            Text("\(Int((preferences.anchor.fraction * 100).rounded()))%")
                                .font(FuJianTypography.monoFont(11.5))
                                .foregroundStyle(palette.inkDan)
                        }
                        Slider(
                            value: Binding(
                                get: { Double(preferences.anchor.fraction) },
                                set: { preferences.setEdgeFraction(CGFloat($0)) }
                            ),
                            in: 0.10...0.90
                        )
                        .tint(palette.sealRed)

                        HStack(spacing: 8) {
                            ForEach([(0.22, "靠前 22%"), (0.50, "正中 50%"), (0.78, "靠后 78%")], id: \.0) { val, label in
                                Button(label) {
                                    preferences.setEdgeFraction(CGFloat(val))
                                }
                                .buttonStyle(.plain)
                                .font(FuJianTypography.bodyFont(11, mode: fontMode))
                                .foregroundStyle(palette.inkDan)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 4).fill(palette.inkWash))
                            }
                            Spacer()
                            Button("重置回左缘正中", action: onResetPosition)
                                .buttonStyle(.plain)
                                .font(FuJianTypography.bodyFont(11, mode: fontMode))
                                .foregroundStyle(palette.sealRed)
                        }
                    }
                }
            }

            settingCard {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle(isOn: $preferences.isPositionLocked) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("锁定贴边位置（防止鼠标误拖拽换边）")
                                .font(FuJianTypography.titleFont(12.8, mode: fontMode))
                                .foregroundStyle(palette.inkJiao)
                            Text("开启后点击或划过题签不再触发拖拽位移，位置仅由上方规制控制")
                                .font(FuJianTypography.bodyFont(11, mode: fontMode))
                                .foregroundStyle(palette.inkDan)
                        }
                    }
                    .toggleStyle(.switch)

                    Divider().overlay(palette.wusilanLine)

                    HStack {
                        Text("多显示器归属策略")
                            .font(FuJianTypography.titleFont(12.8, mode: fontMode))
                            .foregroundStyle(palette.inkJiao)
                        Spacer()
                        Picker("", selection: $preferences.screenStrategy) {
                            ForEach(ScreenStrategy.allCases, id: \.self) { item in
                                Text(item.title).tag(item)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 190)
                    }
                }
            }
        }
    }

    // MARK: - 2. 题签与触发

    private var seamSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("贴边题签形态与防误触", subtitle: "收在屏幕边缘亦可速览重点待办，告别单调光条造成的信息盲区")

            settingCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("贴边收起时形态")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)

                    HStack(spacing: 8) {
                        ForEach(SeamDisplayMode.allCases, id: \.self) { mode in
                            choiceChip(
                                title: mode.title,
                                selected: preferences.seamDisplayMode == mode
                            ) {
                                preferences.seamDisplayMode = mode
                            }
                        }
                    }

                    if preferences.seamDisplayMode == .titleSlips {
                        Divider().overlay(palette.wusilanLine)
                        HStack {
                            Text("贴边最多露出题签耳数量")
                                .font(FuJianTypography.bodyFont(12, mode: fontMode))
                                .foregroundStyle(palette.inkNong)
                            Spacer()
                            Stepper(
                                "\(preferences.slipMaxCount) 枚",
                                value: $preferences.slipMaxCount,
                                in: SeamSizing.slipCountRange
                            )
                            .font(FuJianTypography.monoFont(12))
                        }
                    } else if preferences.seamDisplayMode == .inkStroke {
                        Divider().overlay(palette.wusilanLine)
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("水墨细锋长度")
                                    .font(FuJianTypography.bodyFont(12, mode: fontMode))
                                Spacer()
                                Text("\(Int(preferences.seamLength)) pt")
                                    .font(FuJianTypography.monoFont(11))
                            }
                            Slider(value: $preferences.seamLength, in: 200...680)
                                .tint(palette.sealRed)

                            HStack {
                                Text("水墨细锋粗细")
                                    .font(FuJianTypography.bodyFont(12, mode: fontMode))
                                Spacer()
                                Text(String(format: "%.1f pt", preferences.seamWidth))
                                    .font(FuJianTypography.monoFont(11))
                            }
                            Slider(value: $preferences.seamWidth, in: SeamSizing.widthRange)
                                .tint(palette.sealRed)
                        }
                    }
                }
            }

            settingCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("笺匣唤出方式")
                            .font(FuJianTypography.titleFont(12.8, mode: fontMode))
                            .foregroundStyle(palette.inkJiao)
                        Spacer()
                        Picker("", selection: $preferences.triggerMode) {
                            ForEach(EdgeTriggerMode.allCases, id: \.self) { mode in
                                Text(mode.title).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 180)
                    }

                    if preferences.triggerMode == .hoverAndClick {
                        Divider().overlay(palette.wusilanLine)
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("悬停展开防误触延迟")
                                    .font(FuJianTypography.bodyFont(12, mode: fontMode))
                                    .foregroundStyle(palette.inkNong)
                                Spacer()
                                Text("\(preferences.hoverOpenDelayMs) ms")
                                    .font(FuJianTypography.monoFont(11.5))
                                    .foregroundStyle(palette.inkDan)
                            }
                            Slider(
                                value: Binding(
                                    get: { Double(preferences.hoverOpenDelayMs) },
                                    set: { preferences.hoverOpenDelayMs = Int($0.rounded()) }
                                ),
                                in: 60...800,
                                step: 20
                            )
                            .tint(palette.sealRed)
                        }
                    }

                    Divider().overlay(palette.wusilanLine)

                    Toggle(isOn: $preferences.hideInFullscreenApps) {
                        Text("全屏观影或演示应用激活时自动隐匿贴边")
                            .font(FuJianTypography.bodyFont(12, mode: fontMode))
                            .foregroundStyle(palette.inkJiao)
                    }
                    .toggleStyle(.switch)
                }
            }
        }
    }

    // MARK: - 3. 水墨与字体

    private var shanshuiSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("水墨山水画境与排版", subtitle: "生宣为底，墨分五色，西泠一点朱砂；原生高清字库绝不残破抽风")

            settingCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("山水画境主题")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    HStack(spacing: 6) {
                        ForEach(ShanshuiThemeMode.allCases, id: \.self) { item in
                            choiceChip(title: item.title, selected: preferences.themeMode == item) {
                                preferences.themeMode = item
                            }
                        }
                    }

                    Divider().overlay(palette.wusilanLine)

                    Text("笺匣远山水墨浓淡")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    HStack(spacing: 6) {
                        ForEach(ShanshuiMountainDensity.allCases, id: \.self) { item in
                            choiceChip(title: item.title, selected: preferences.mountainDensity == item) {
                                preferences.mountainDensity = item
                            }
                        }
                    }
                }
            }

            settingCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("字体排版风骨")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)
                    HStack(spacing: 6) {
                        ForEach(TypographyMode.allCases, id: \.self) { item in
                            choiceChip(title: item.title, selected: preferences.typographyMode == item) {
                                preferences.typographyMode = item
                            }
                        }
                    }

                    Divider().overlay(palette.wusilanLine)

                    HStack {
                        Text("卡片与预览字号")
                            .font(FuJianTypography.bodyFont(12.5, mode: fontMode))
                            .foregroundStyle(palette.inkNong)
                        Spacer()
                        HStack(spacing: 6) {
                            ForEach(NoteFontSize.allCases, id: \.self) { item in
                                choiceChip(title: item.title, selected: preferences.noteFontSize == item) {
                                    preferences.noteFontSize = item
                                }
                            }
                        }
                    }

                    Divider().overlay(palette.wusilanLine)

                    Toggle(isOn: $preferences.hideCompletedOnBoard) {
                        Text("在「全卷」与各分类视图中默认隐去已毕便笺")
                            .font(FuJianTypography.bodyFont(12, mode: fontMode))
                            .foregroundStyle(palette.inkJiao)
                    }
                    .toggleStyle(.switch)
                }
            }
        }
    }

    // MARK: - 4. 卷宗与热键

    private var groupsAndKeysSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("分类卷宗、全局热键与 Agent Skill", subtitle: "自定分类卷宗排序与全局唤出热键")

            settingCard {
                VStack(alignment: .leading, spacing: 9) {
                    Text("分类卷宗管理（无标签便笺自动归入「拾遗」）")
                        .font(FuJianTypography.titleFont(13, mode: fontMode))
                        .foregroundStyle(palette.inkJiao)

                    ForEach(store.orderedGroups) { grp in
                        HStack(spacing: 8) {
                            Text(grp.sealCharacter)
                                .font(FuJianTypography.sealFont(11.5))
                                .frame(width: 22, height: 22)
                                .background(RoundedRectangle(cornerRadius: 4).fill(palette.inkWash))
                                .foregroundStyle(palette.inkJiao)

                            Text(grp.name)
                                .font(FuJianTypography.bodyFont(12.5, mode: fontMode, weight: .medium))
                                .foregroundStyle(palette.inkJiao)

                            Text(grp.defaultColor.displayName)
                                .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                                .foregroundStyle(palette.inkDan)

                            Spacer()

                            Button {
                                store.moveGroup(id: grp.id, offset: -1)
                            } label: {
                                Image(systemName: "arrow.up").font(.system(size: 10))
                            }
                            .buttonStyle(.plain)

                            Button {
                                store.moveGroup(id: grp.id, offset: 1)
                            } label: {
                                Image(systemName: "arrow.down").font(.system(size: 10))
                            }
                            .buttonStyle(.plain)

                            if !grp.isSystemInbox && grp.id != TagGroup.inboxID {
                                Button {
                                    store.deleteGroup(id: grp.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(palette.sealRed)
                                }
                                .buttonStyle(.plain)
                            } else {
                                Text("默认卷")
                                    .font(FuJianTypography.bodyFont(10, mode: fontMode))
                                    .foregroundStyle(palette.inkQing)
                            }
                        }
                        .padding(.vertical, 3)
                    }

                    Divider().overlay(palette.wusilanLine)

                    HStack(spacing: 8) {
                        TextField("新卷宗名", text: $newGroupName)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 120)
                        TextField("单字印", text: $newGroupSeal)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 60)
                        Picker("", selection: $newGroupColor) {
                            ForEach(NoteColor.allCases, id: \.self) { c in
                                Text(c.displayName).tag(c)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 100)

                        Button("新增卷宗") {
                            store.addGroup(name: newGroupName, sealCharacter: newGroupSeal, defaultColor: newGroupColor)
                            newGroupName = ""
                            newGroupSeal = ""
                        }
                        .disabled(newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }

            settingCard {
                VStack(alignment: .leading, spacing: 10) {
                    hotKeyRow(
                        title: "研墨题新笺快捷键",
                        binding: preferences.newNoteHotKey,
                        isRecording: recordingTarget == .newNote,
                        onRecord: { startRecording(.newNote) },
                        onReset: { preferences.newNoteHotKey = .defaultNewNote }
                    )

                    Divider().overlay(palette.wusilanLine)

                    hotKeyRow(
                        title: "展卷 / 收卷快捷键",
                        binding: preferences.toggleBoardHotKey,
                        isRecording: recordingTarget == .toggleBoard,
                        onRecord: { startRecording(.toggleBoard) },
                        onReset: { preferences.toggleBoardHotKey = .defaultToggleBoard }
                    )

                    Divider().overlay(palette.wusilanLine)

                    HStack {
                        Toggle(isOn: Binding(
                            get: { launchAtLoginEnabled },
                            set: { newVal in
                                try? LaunchAtLogin.setEnabled(newVal)
                                launchAtLoginEnabled = LaunchAtLogin.isRegistered
                            }
                        )) {
                            Text("登录 macOS 时自动启动浮笺")
                                .font(FuJianTypography.bodyFont(12, mode: fontMode))
                                .foregroundStyle(palette.inkJiao)
                        }
                        .toggleStyle(.switch)

                        Spacer()

                        Button("安装 Agent Skill…", action: onShowSkillPrompt)
                            .buttonStyle(.plain)
                            .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                            .foregroundStyle(palette.sealRed)
                    }
                }
            }
        }
    }

    // MARK: - Reusable Building Blocks

    private func sectionHeader(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(FuJianTypography.titleFont(17, mode: fontMode))
                .foregroundStyle(palette.inkJiao)
            Text(subtitle)
                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)
        }
    }

    private func settingCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(palette.inkWash)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(palette.boardBorder, lineWidth: 0.85)
            )
    }

    private func choiceChip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(FuJianTypography.bodyFont(11.5, mode: fontMode, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? palette.pillActiveText : palette.inkJiao)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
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
        binding: HotKeyBinding,
        isRecording: Bool,
        onRecord: @escaping () -> Void,
        onReset: @escaping () -> Void
    ) -> some View {
        HStack {
            Text(title)
                .font(FuJianTypography.bodyFont(12.2, mode: fontMode))
                .foregroundStyle(palette.inkNong)
            Spacer()
            Button(action: onRecord) {
                Text(isRecording ? "请按下组合键…" : binding.label)
                    .font(FuJianTypography.monoFont(11.5))
                    .foregroundStyle(isRecording ? palette.sealRed : palette.inkJiao)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(palette.seamBg)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .strokeBorder(isRecording ? palette.sealRed : palette.boardBorder, lineWidth: 0.9)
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
