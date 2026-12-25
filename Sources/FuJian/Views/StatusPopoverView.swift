import AppKit
import FuJianCore
import SwiftUI

/// Custom Xuan-paper Shanshui menu bar popover replacing the bland macOS system NSMenu.
struct StatusPopoverView: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var preferences: AppPreferences
    @ObservedObject var seamState: SeamState
    @ObservedObject var updateManager: UpdateManager

    let onNewNote: () -> Void
    let onToggleBoard: () -> Void
    let onOpenSettings: () -> Void
    let onRevealStorage: () -> Void
    let onResetPosition: () -> Void
    var onPreviewPeekStyle: () -> Void = {}
    var onPreviewDueAlert: () -> Void = {}
    var onCheckUpdates: () -> Void = {}
    var onOpenUpdateAlert: () -> Void = {}
    let onShowAbout: () -> Void
    let onQuit: () -> Void

    @State private var launchAtLoginEnabled = LaunchAtLogin.isRegistered

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences)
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
                    startColor: palette.isAnime ? palette.sealRed : palette.inkJiao,
                    midColor: palette.inkDan.opacity(0.55),
                    height: 3.5,
                    palette: palette
                )

                VStack(alignment: .leading, spacing: 11) {
                    headerRow
                    if let update = updateManager.availableUpdate {
                        updateAvailableBanner(update)
                    }
                    quickActionRow
                    visualStyleSwitcherSection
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
        let u = palette.copy.noteUnit
        return HStack(alignment: .center, spacing: 9) {
            XilingSealStamp(
                text: palette.copy.brandBadge,
                variant: .whiteCut,
                fontSize: 11.8,
                sealColor: palette.sealRed,
                palette: palette
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("浮笺")
                    .font(FuJianTypography.titleFont(15.5, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.inkJiao)

                if overdueCount > 0 {
                    Text("在办 \(activeCount) \(u) · \(overdueCount) \(u)已逾时")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.sealRed)
                } else if activeCount > 0 {
                    Text("在办 \(activeCount) \(u) · \(palette.copy.completedLabel) \(completedCount) \(u)")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                } else {
                    Text("桌面清净 · 贴于\(preferences.anchor.edge.displayName)")
                        .font(FuJianTypography.bodyFont(10.8, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }
            }

            Spacer(minLength: 4)

            Button(action: onOpenSettings) {
                HStack(spacing: 4) {
                    Text(palette.copy.settingsTitle)
                        .font(FuJianTypography.titleFont(11.5, mode: fontMode, weight: .semibold))
                    Text("⌘,")
                        .font(FuJianTypography.monoFont(10.2))
                        .foregroundStyle(palette.inkDan)
                }
                .foregroundStyle(palette.inkJiao)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 5.5, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 5.5, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.5 : 0.85)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Primary 2-Column Actions

    private var quickActionRow: some View {
        let corner: CGFloat = palette.isKawaii ? 12 : 7
        return HStack(spacing: 8) {
            Button(action: onNewNote) {
                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 4) {
                        Text(palette.copy.newNoteButton)
                            .font(FuJianTypography.titleFont(12.6, mode: fontMode, weight: .bold))
                        Spacer(minLength: 0)
                    }
                    Text(preferences.newNoteHotKey.label)
                        .font(FuJianTypography.monoFont(10))
                        .opacity(0.82)
                }
                .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xF7F6F1))
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                )
                .overlay {
                    if palette.isManga {
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(Color(hex: 0x111111), lineWidth: 1.8)
                    }
                }
            }
            .buttonStyle(.plain)

            Button(action: onToggleBoard) {
                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 4) {
                        Text(seamState.isBoardOpen ? palette.copy.closeBoardButton : palette.copy.openBoardButton)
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
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.8 : 0.9)
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 1-Click Master Visual Style Switcher (宋韵水墨 ⇄ 卡通动漫)

    private var visualStyleSwitcherSection: some View {
        let corner: CGFloat = palette.isKawaii ? 10 : 6
        return HStack(spacing: 6) {
            ForEach(VisualStyle.allCases, id: \.self) { style in
                let active = preferences.visualStyle == style
                Button {
                    withAnimation(Theme.quickSpring) {
                        preferences.selectVisualStyle(style)
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: style == .shanshui ? "mountain.2.fill" : "sparkles")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(style.title)
                            .font(FuJianTypography.titleFont(11.8, mode: fontMode, weight: active ? .bold : .semibold))
                    }
                    .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .fill(active ? palette.pillActiveBg : palette.seamBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .strokeBorder(
                                active ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder,
                                lineWidth: active ? (palette.isManga ? 1.8 : 1.15) : 0.85
                            )
                    )
                }
                .buttonStyle(.plain)
            }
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
        let corner: CGFloat = palette.isKawaii ? 9 : 5.5
        return VStack(alignment: .leading, spacing: 6) {
            Text(palette.isAnime ? "动漫画风" : "山水画境")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            if palette.isAnime {
                HStack(spacing: 6) {
                    ForEach(AnimeThemeMode.allCases, id: \.self) { item in
                        let active = preferences.animeThemeMode == item
                        Button {
                            withAnimation(Theme.quickSpring) {
                                preferences.selectAnimeTheme(item)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(item == .kawaii ? Color(hex: 0xFF758F) : Color(hex: 0xFFE600))
                                    .overlay(Circle().strokeBorder(item == .kawaii ? Color.white : Color(hex: 0x111111), lineWidth: 1.2))
                                    .frame(width: 9.5, height: 9.5)
                                Text(item == .kawaii ? "A · 萌宠手账" : "B · 波普漫画")
                                    .font(FuJianTypography.bodyFont(11.3, mode: fontMode, weight: active ? .bold : .regular))
                            }
                            .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .background(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .fill(active ? palette.pillActiveBg : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .strokeBorder(active ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder, lineWidth: palette.isManga ? 1.5 : 0.9)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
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
        let corner: CGFloat = palette.isKawaii ? 8.5 : 6
        return VStack(alignment: .leading, spacing: 6) {
            Text("贴边形态")
                .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)

            if palette.isAnime {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3),
                    spacing: 6
                ) {
                    ForEach(AnimeEdgeMode.allCases, id: \.self) { mode in
                        let active = preferences.animeEdgeMode == mode
                        Button {
                            preferences.animeEdgeMode = mode
                        } label: {
                            HStack(spacing: 4) {
                                AnimeEdgeFormDiagramIcon(mode: mode, palette: palette, isSelected: active)
                                    .scaleEffect(0.66)
                                    .frame(width: 18, height: 21)
                                Text(mode.shortTitle)
                                    .font(FuJianTypography.bodyFont(11.0, mode: fontMode, weight: active ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .fill(active ? palette.pillActiveBg : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .strokeBorder(active ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.9)
                            )
                        }
                        .buttonStyle(.plain)
                        .help(mode.title)
                    }
                }
            } else {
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
    }

    private var peekStyleSection: some View {
        let corner: CGFloat = palette.isKawaii ? 8 : 5.5
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("边缘悬停卡片")
                    .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                    .foregroundStyle(palette.inkDan)

                Text("· 鼠标移至贴边条弹出")
                    .font(FuJianTypography.bodyFont(10.0, mode: fontMode))
                    .foregroundStyle(palette.inkQing)
                    .lineLimit(1)

                Spacer(minLength: 2)

                Button {
                    onPreviewPeekStyle()
                } label: {
                    Text("试览 ↗")
                        .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.sealRed)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("在屏幕边缘立即弹出一张预览卡片查看当前造型")
            }

            if palette.isAnime {
                HStack(spacing: 5) {
                    ForEach(AnimePeekStyle.allCases, id: \.self) { item in
                        let active = preferences.animePeekStyle == item
                        Button {
                            preferences.animePeekStyle = item
                            DispatchQueue.main.async { onPreviewPeekStyle() }
                        } label: {
                            VStack(spacing: 2.5) {
                                Image(systemName: animePeekSymbol(item))
                                    .font(.system(size: 10.2, weight: .semibold))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkDan)
                                Text(item.shortTitle)
                                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .fill(active ? palette.pillActiveBg : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .strokeBorder(active ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.9)
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("边缘悬停预览：\(item.title) · \(item.subtitle)")
                    }
                }
            } else {
                HStack(spacing: 5) {
                    ForEach(NotePeekStyle.allCases, id: \.self) { item in
                        let active = preferences.notePeekStyle == item
                        Button {
                            preferences.notePeekStyle = item
                            DispatchQueue.main.async { onPreviewPeekStyle() }
                        } label: {
                            VStack(spacing: 2.5) {
                                Image(systemName: shanshuiPeekSymbol(item))
                                    .font(.system(size: 10.2, weight: .medium))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkDan)
                                Text(item.shortTitle)
                                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            }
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
                        .pointingHandCursor()
                        .help("边缘悬停预览：\(item.title) · \(item.subtitle)")
                    }
                }
            }
        }
    }

    private var dueAlertStyleSection: some View {
        let corner: CGFloat = palette.isKawaii ? 8 : 5.5
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("定时到点弹窗")
                    .font(FuJianTypography.titleFont(11.5, mode: fontMode))
                    .foregroundStyle(palette.inkDan)

                Text("· 便签到点时屏角弹出")
                    .font(FuJianTypography.bodyFont(10.0, mode: fontMode))
                    .foregroundStyle(palette.inkQing)
                    .lineLimit(1)

                Spacer(minLength: 2)

                Button {
                    onPreviewDueAlert()
                } label: {
                    Text("试览 ↗")
                        .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.sealRed)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("在屏幕角落立即弹出一张到点提醒卡片查看效果")
            }

            if palette.isAnime {
                HStack(spacing: 5) {
                    ForEach(AnimeAlertStyle.allCases, id: \.self) { item in
                        let active = preferences.animeAlertStyle == item
                        Button {
                            preferences.animeAlertStyle = item
                            DispatchQueue.main.async { onPreviewDueAlert() }
                        } label: {
                            VStack(spacing: 2.5) {
                                Image(systemName: animeAlertSymbol(item))
                                    .font(.system(size: 10.2, weight: .semibold))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkDan)
                                Text(item.shortTitle)
                                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .fill(active ? palette.pillActiveBg : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: corner, style: .continuous)
                                    .strokeBorder(active ? (palette.isManga ? Color(hex: 0x111111) : palette.sealRed) : palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.9)
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("到点提醒弹窗：\(item.title) · \(item.subtitle)")
                    }
                }
            } else {
                HStack(spacing: 5) {
                    ForEach(DueAlertStyle.allCases, id: \.self) { item in
                        let active = preferences.dueAlertStyle == item
                        Button {
                            preferences.dueAlertStyle = item
                            DispatchQueue.main.async { onPreviewDueAlert() }
                        } label: {
                            VStack(spacing: 2.5) {
                                Image(systemName: shanshuiAlertSymbol(item))
                                    .font(.system(size: 10.2, weight: .medium))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkDan)
                                Text(item.shortTitle)
                                    .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: active ? .semibold : .regular))
                                    .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                            }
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
                        .pointingHandCursor()
                        .help("到点提醒弹窗：\(item.title) · \(item.subtitle)")
                    }
                }
            }
        }
    }

    private func shanshuiPeekSymbol(_ style: NotePeekStyle) -> String {
        switch style {
        case .driftingCloud: return "cloud"
        case .hangingScroll: return "scroll"
        case .mountainRange: return "mountain.2"
        case .bambooLeaf: return "leaf"
        case .moonBamboo: return "circle"
        }
    }

    private func animePeekSymbol(_ style: AnimePeekStyle) -> String {
        switch style {
        case .washiSticker: return "note.text"
        case .mangaSpeech: return "bubble.left"
        case .catNotebook: return "pawprint"
        case .comicEpisode: return "rectangle.split.2x1"
        }
    }

    private func shanshuiAlertSymbol(_ style: DueAlertStyle) -> String {
        switch style {
        case .xishanFolio: return "bell"
        case .sundialGnomon: return "dial.medium"
        case .zhusilanLetter: return "doc.plaintext"
        case .sunriseMountain: return "sunrise"
        case .slimBanner: return "rectangle"
        }
    }

    private func animeAlertSymbol(_ style: AnimeAlertStyle) -> String {
        switch style {
        case .kawaiiBell: return "bell.badge"
        case .mangaAction: return "bolt.horizontal"
        case .compactCapsule: return "capsule"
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

            HStack(spacing: 11) {
                Button("数据目录", action: onRevealStorage)
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .font(FuJianTypography.bodyFont(11, mode: fontMode))
                    .foregroundStyle(palette.inkDan)

                Button(action: onCheckUpdates) {
                    HStack(spacing: 3.5) {
                        Text(updateManager.phase == .checking ? "检查中…" : "检查更新")
                            .font(FuJianTypography.bodyFont(11, mode: fontMode, weight: updateManager.hasUpdateBadge ? .semibold : .regular))
                        if updateManager.hasUpdateBadge {
                            Circle()
                                .fill(palette.sealRed)
                                .frame(width: 5.5, height: 5.5)
                        }
                    }
                    .foregroundStyle(updateManager.hasUpdateBadge ? palette.sealRed : palette.inkDan)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Button("关于浮笺", action: onShowAbout)
                    .buttonStyle(.plain)
                    .pointingHandCursor()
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
                .pointingHandCursor()
            }
        }
    }

    private func updateAvailableBanner(_ info: ReleaseUpdateInfo) -> some View {
        let corner: CGFloat = palette.isKawaii ? 10 : 6
        return Button(action: onOpenUpdateAlert) {
            HStack(spacing: 7) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(palette.sealRed)

                Text("发现新版本 \(info.tag)")
                    .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.inkJiao)

                Spacer(minLength: 4)

                Text("一键升级 →")
                    .font(FuJianTypography.bodyFont(11.0, mode: fontMode, weight: .semibold))
                    .foregroundStyle(palette.sealRed)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .background(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(palette.sealRedWash)
            )
            .overlay(
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .strokeBorder(palette.sealRed.opacity(0.65), lineWidth: palette.isManga ? 1.5 : 0.9)
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }
}
