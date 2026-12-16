import AppKit
import FuJianCore
import SwiftUI

/// Custom Xuan-paper Shanshui menu bar popover replacing the bland macOS system NSMenu.
struct StatusPopoverView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var seamState: SeamState

    let onNewNote: () -> Void
    let onToggleBoard: () -> Void
    let onOpenSettings: () -> Void
    let onRevealStorage: () -> Void
    let onResetPosition: () -> Void
    let onShowAbout: () -> Void
    let onQuit: () -> Void

    @State private var launchAtLoginEnabled = LaunchAtLogin.isRegistered

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences.themeMode)
    }
    private var fontMode: TypographyMode { preferences.typographyMode }

    private var activeCount: Int { store.activeNotes.count }
    private var completedCount: Int { store.notes.filter(\.isCompleted).count }
    private var overdueCount: Int { store.overdueNotes.count }

    var body: some View {
        ShanshuiFrostedContainer(
            palette: palette,
            density: preferences.mountainDensity == .plain ? .plain : .mist,
            cornerRadius: 13,
            showCorners: true
        ) {
            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: palette.inkJiao,
                    midColor: palette.inkDan.opacity(0.55),
                    height: 3.5
                )

                VStack(alignment: .leading, spacing: 12) {
                    headerRow
                    quickActionRow
                    WusilanRule(palette: palette, verticalPadding: 1)
                    edgeSideSection
                    themeSection
                    edgeFormSection
                    peekStyleSection
                    dueAlertStyleSection
                    WusilanRule(palette: palette, verticalPadding: 1)
                    footerSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 13)
                .padding(.bottom, 14)
            }
        }
        .frame(width: Layout.statusPopoverSize.width)
        .onAppear {
            launchAtLoginEnabled = LaunchAtLogin.isRegistered
        }
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 9) {
            XilingSealStamp(
                text: "浮笺",
                variant: .whiteCut,
                fontSize: 12.2,
                sealColor: palette.sealRed
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("浮笺")
                    .font(FuJianTypography.titleFont(15.5, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.inkJiao)

                if overdueCount > 0 {
                    Text("案头 \(activeCount) 笺 · \(overdueCount) 笺已逾时")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.sealRed)
                } else if activeCount > 0 {
                    Text("案头在办 \(activeCount) 笺 · 已毕 \(completedCount) 笺")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                } else {
                    Text("案头清净 · 藏于\(preferences.anchor.edge.displayName)")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }
            }

            Spacer(minLength: 4)

            Button(action: onOpenSettings) {
                HStack(spacing: 4) {
                    Text("偏好规制")
                        .font(FuJianTypography.titleFont(11.5, mode: fontMode, weight: .semibold))
                    Text("⌘,")
                        .font(FuJianTypography.monoFont(10.2))
                        .foregroundStyle(palette.inkDan)
                }
                .foregroundStyle(palette.inkJiao)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Primary 2-Column Actions

    private var quickActionRow: some View {
        HStack(spacing: 8) {
            Button(action: onNewNote) {
                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 4) {
                        Text("＋ 研墨题新笺")
                            .font(FuJianTypography.titleFont(12.6, mode: fontMode, weight: .bold))
                        Spacer(minLength: 0)
                    }
                    Text(preferences.newNoteHotKey.label)
                        .font(FuJianTypography.monoFont(10))
                        .opacity(0.82)
                }
                .foregroundStyle(Color(hex: 0xF7F6F1))
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(palette.sealRed)
                )
            }
            .buttonStyle(.plain)

            Button(action: onToggleBoard) {
                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 4) {
                        Text(seamState.isBoardOpen ? "收起山水笺匣" : "展卷总览全匣")
                            .font(FuJianTypography.titleFont(12.6, mode: fontMode, weight: .bold))
                        Spacer(minLength: 0)
                    }
                    Text(preferences.toggleBoardHotKey.label)
                        .font(FuJianTypography.monoFont(10))
                        .foregroundStyle(palette.inkDan)
                }
                .foregroundStyle(palette.inkJiao)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.9)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Quick Controls (Replacing Clunky '>' Submenus)

    private var edgeSideSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("贴靠屏缘")
                    .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
                Spacer()
                Button("归位左中", action: onResetPosition)
                    .buttonStyle(.plain)
                    .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }

            HStack(spacing: 6) {
                ForEach(EdgeSide.allCases, id: \.self) { side in
                    let active = preferences.anchor.edge == side
                    Button {
                        preferences.setEdgeSide(side)
                    } label: {
                        HStack(spacing: 4) {
                            edgeMiniGlyph(side: side, active: active)
                            Text(side.displayName)
                                .font(FuJianTypography.bodyFont(11.3, mode: fontMode, weight: active ? .semibold : .regular))
                        }
                        .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .fill(active ? palette.pillActiveBg : palette.seamBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .strokeBorder(active ? palette.pillActiveBg : palette.boardBorder, lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func edgeMiniGlyph(side: EdgeSide, active: Bool) -> some View {
        let stroke = active ? palette.pillActiveText : palette.inkDan
        let accent = active ? palette.sealRed : palette.inkJiao
        return Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.6, dy: 0.6)
            context.stroke(
                Path(roundedRect: rect, cornerSize: CGSize(width: 1.8, height: 1.8)),
                with: .color(stroke.opacity(0.55)),
                lineWidth: 0.9
            )
            let bar: CGRect
            switch side {
            case .left: bar = CGRect(x: 1, y: 2.5, width: 2.2, height: size.height - 5)
            case .right: bar = CGRect(x: size.width - 3.2, y: 2.5, width: 2.2, height: size.height - 5)
            case .top: bar = CGRect(x: 2.5, y: 1, width: size.width - 5, height: 2.2)
            case .bottom: bar = CGRect(x: 2.5, y: size.height - 3.2, width: size.width - 5, height: 2.2)
            }
            context.fill(Path(bar), with: .color(accent))
        }
        .frame(width: 11, height: 10)
    }

    private var themeSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("山水画境")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            HStack(spacing: 6) {
                ForEach(ShanshuiThemeMode.allCases, id: \.self) { item in
                    let active = preferences.themeMode == item
                    let shortTitle: String = {
                        switch item {
                        case .xishan: return "溪山"
                        case .yanyu: return "烟雨"
                        case .xiaoxiang: return "潇湘"
                        case .followSystem: return "随昼夜"
                        }
                    }()
                    Button {
                        preferences.themeMode = item
                    } label: {
                        HStack(spacing: 4.5) {
                            themeMiniDot(item)
                            Text(shortTitle)
                                .font(FuJianTypography.bodyFont(11.3, mode: fontMode, weight: active ? .semibold : .regular))
                        }
                        .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .fill(active ? palette.pillActiveBg : palette.seamBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .strokeBorder(active ? palette.pillActiveBg : palette.boardBorder, lineWidth: 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private func themeMiniDot(_ mode: ShanshuiThemeMode) -> some View {
        switch mode {
        case .xishan:
            Circle()
                .fill(Color(hex: 0xF7F6F1))
                .overlay(Circle().strokeBorder(Color(hex: 0x2E3336), lineWidth: 1.1))
                .frame(width: 9, height: 9)
        case .yanyu:
            Circle()
                .fill(Color(hex: 0xD7E6E4))
                .overlay(Circle().strokeBorder(Color(hex: 0x2A4446), lineWidth: 1.1))
                .frame(width: 9, height: 9)
        case .xiaoxiang:
            Circle()
                .fill(Color(hex: 0x181D1F))
                .overlay(Circle().strokeBorder(Color(hex: 0xA5B4B8), lineWidth: 1))
                .frame(width: 9, height: 9)
        case .followSystem:
            ZStack {
                Circle().fill(Color(hex: 0xF7F6F1))
                Path { p in
                    p.move(to: CGPoint(x: 4.5, y: 0))
                    p.addArc(center: CGPoint(x: 4.5, y: 4.5), radius: 4.5, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: false)
                    p.closeSubpath()
                }
                .fill(Color(hex: 0x181D1F))
            }
            .overlay(Circle().strokeBorder(palette.inkDan, lineWidth: 0.9))
            .frame(width: 9, height: 9)
        }
    }

    private var edgeFormSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("贴边形态")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3),
                spacing: 6
            ) {
                ForEach(SeamDisplayMode.allCases, id: \.self) { mode in
                    let active = preferences.seamDisplayMode == mode
                    Button {
                        preferences.seamDisplayMode = mode
                    } label: {
                        HStack(spacing: 4.5) {
                            EdgeFormDiagramIcon(mode: mode, palette: palette, isSelected: active)
                                .scaleEffect(0.66)
                                .frame(width: 18, height: 21)
                            Text(mode.shortTitle)
                                .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: active ? .semibold : .regular))
                                .lineLimit(1)
                        }
                        .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(active ? palette.pillActiveBg : palette.seamBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(active ? palette.sealRed : palette.boardBorder, lineWidth: active ? 1.1 : 0.8)
                        )
                    }
                    .buttonStyle(.plain)
                    .help(mode.title)
                }
            }
        }
    }

    private var peekStyleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("单笺展式")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            HStack(spacing: 5) {
                ForEach(NotePeekStyle.allCases, id: \.self) { item in
                    let active = preferences.notePeekStyle == item
                    Button {
                        preferences.notePeekStyle = item
                    } label: {
                        Text(item.shortTitle)
                            .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .fill(active ? palette.pillActiveBg : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .strokeBorder(active ? palette.sealRed : palette.boardBorder, lineWidth: active ? 1.1 : 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("\(item.title) · \(item.subtitle)")
                }
            }
        }
    }

    private var dueAlertStyleSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("司晨响式")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            HStack(spacing: 5) {
                ForEach(DueAlertStyle.allCases, id: \.self) { item in
                    let active = preferences.dueAlertStyle == item
                    Button {
                        preferences.dueAlertStyle = item
                    } label: {
                        Text(item.shortTitle)
                            .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: active ? .semibold : .regular))
                            .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .fill(active ? palette.pillActiveBg : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                    .strokeBorder(active ? palette.sealRed : palette.boardBorder, lineWidth: active ? 1.1 : 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("\(item.title) · \(item.subtitle)")
                }
            }
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        VStack(spacing: 9) {
            HStack {
                Text("登录 macOS 时自动启动")
                    .font(FuJianTypography.bodyFont(11.6, mode: fontMode))
                    .foregroundStyle(palette.inkNong)
                Spacer()
                ShanshuiInkSwitch(
                    isOn: Binding(
                        get: { launchAtLoginEnabled },
                        set: { newVal in
                            try? LaunchAtLogin.setEnabled(newVal)
                            launchAtLoginEnabled = LaunchAtLogin.isRegistered
                        }
                    ),
                    palette: palette
                )
            }

            HStack(spacing: 12) {
                Button("数据卷宗目录", action: onRevealStorage)
                    .buttonStyle(.plain)
                    .font(FuJianTypography.bodyFont(11, mode: fontMode))
                    .foregroundStyle(palette.inkDan)

                Button("关于浮笺", action: onShowAbout)
                    .buttonStyle(.plain)
                    .font(FuJianTypography.bodyFont(11, mode: fontMode))
                    .foregroundStyle(palette.inkDan)

                Spacer()

                Button(action: onQuit) {
                    HStack(spacing: 3) {
                        Text("退出浮笺")
                            .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                        Text("⌘Q")
                            .font(FuJianTypography.monoFont(10))
                            .opacity(0.75)
                    }
                    .foregroundStyle(palette.sealRed)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
