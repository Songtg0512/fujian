import AppKit
import FuJianCore
import SwiftUI
import UserNotifications

struct DueReminderItem: Identifiable, Equatable {
    let id: UUID
    let title: String
    let bodyPreview: String
    let groupName: String
    let sealCharacter: String
    let dueAt: Date
}

@MainActor
final class DueReminderViewModel: ObservableObject {
    @Published var items: [DueReminderItem] = []
    @Published var selectedIndex: Int = 0
    @Published var palette: ShanshuiPalette = .xishan
    @Published var fontMode: TypographyMode = .songTitlePingBody
    @Published var visualStyle: VisualStyle = .shanshui
    @Published var alertStyle: DueAlertStyle = .xishanFolio
    @Published var animeAlertStyle: AnimeAlertStyle = .kawaiiBell
    @Published var isPreviewSample: Bool = false

    var currentItem: DueReminderItem? {
        guard !items.isEmpty else { return nil }
        let idx = min(max(0, selectedIndex), items.count - 1)
        return items[idx]
    }
}

/// Bridges macOS `UNUserNotificationCenterDelegate` callbacks back onto `@MainActor`.
final class SystemNotificationBridge: NSObject, UNUserNotificationCenterDelegate {
    var onOpenNote: ((UUID) -> Void)?
    var onOpenUpdateAlert: (() -> Void)?
    private var didRequestAuth = false

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    func installIfPossible() {
        guard isBundledApp else { return }
        UNUserNotificationCenter.current().delegate = self
    }

    func postDueNotification(for item: DueReminderItem) {
        guard isBundledApp else { return }
        let center = UNUserNotificationCenter.current()
        if !didRequestAuth {
            didRequestAuth = true
            center.requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
        }

        let content = UNMutableNotificationContent()
        content.title = "浮笺 · 时辰已至"
        content.subtitle = item.title
        content.body = item.bodyPreview.isEmpty
            ? "\(item.sealCharacter)·\(item.groupName) · 原定 \(DateText.dueFull(item.dueAt))"
            : item.bodyPreview
        content.userInfo = ["noteID": item.id.uuidString]

        let identifier = "fujian.due.\(item.id.uuidString).\(Int(item.dueAt.timeIntervalSince1970))"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        center.add(request, withCompletionHandler: nil)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let req = response.notification.request
        if req.identifier.hasPrefix("fujian.update.") || req.content.userInfo["updateTag"] != nil {
            completionHandler()
            DispatchQueue.main.async { [weak self] in
                self?.onOpenUpdateAlert?()
            }
            return
        }
        let rawID = req.content.userInfo["noteID"] as? String
        completionHandler()
        guard let rawID, let uuid = UUID(uuidString: rawID) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onOpenNote?(uuid)
        }
    }
}

/// Manages proactive Shanshui due-time alerts across 5 user-selectable Xuan-paper styles (`DueAlertStyle`),
/// paired with crisp acoustic chime (`NSSound`) and native macOS Notification Center integration.
@MainActor
final class DueReminderController {
    static func cardSize(for style: DueAlertStyle) -> CGSize {
        switch style {
        case .xishanFolio: return CGSize(width: 356, height: 174)
        case .sundialGnomon: return CGSize(width: 356, height: 178)
        case .zhusilanLetter: return CGSize(width: 356, height: 174)
        case .sunriseMountain: return CGSize(width: 356, height: 176)
        case .slimBanner: return CGSize(width: 364, height: 108)
        }
    }

    static func animeCardSize(for style: AnimeAlertStyle) -> CGSize {
        switch style {
        case .kawaiiBell: return CGSize(width: 356, height: 178)
        case .mangaAction: return CGSize(width: 362, height: 182)
        case .compactCapsule: return CGSize(width: 364, height: 108)
        }
    }

    private var panel: NSPanel?
    private var host: FirstMouseHostingView<DueReminderView>?
    private let viewModel = DueReminderViewModel()
    private let notificationBridge = SystemNotificationBridge()
    private var announcedSignatures = Set<String>()
    private var samplePreviewItem: DueReminderItem?
    private var previewAutoDismissWork: DispatchWorkItem?

    var onOpenNote: ((UUID) -> Void)? {
        didSet { notificationBridge.onOpenNote = onOpenNote }
    }
    var onOpenUpdateAlert: (() -> Void)? {
        didSet { notificationBridge.onOpenUpdateAlert = onOpenUpdateAlert }
    }
    var onCompleteNote: ((UUID) -> Void)?
    var onSnoozeNote: ((UUID, TimeInterval) -> Void)?
    var onAcknowledgeNote: ((UUID) -> Void)?

    init() {
        notificationBridge.installIfPossible()
    }

    var isVisible: Bool {
        panel?.isVisible == true
    }

    var isShowingPreviewSample: Bool {
        viewModel.isPreviewSample
    }

    func orderFrontIfVisible() {
        if let panel, !viewModel.items.isEmpty {
            panel.orderFrontRegardless()
        }
    }

    /// Triggers an interactive live preview of the currently selected `DueAlertStyle` from Preferences or Quick Popover.
    func showPreview(
        store: NoteStore,
        palette: ShanshuiPalette,
        fontMode: TypographyMode,
        visualStyle: VisualStyle = .shanshui,
        alertStyle: DueAlertStyle,
        animeAlertStyle: AnimeAlertStyle = .kawaiiBell,
        enableSound: Bool,
        edge: EdgeSide,
        seamFrame: CGRect,
        screen: NSScreen,
        autoDismissAfter: TimeInterval? = 3.8
    ) {
        previewAutoDismissWork?.cancel()
        previewAutoDismissWork = nil

        if enableSound {
            playGentleChime()
        }

        let styleTitle = visualStyle == .anime ? animeAlertStyle.title : alertStyle.title
        let todoGroup = store.group(withID: "todo") ?? store.inboxGroup
        samplePreviewItem = DueReminderItem(
            id: UUID(),
            title: "定时到点弹窗示意 · \(styleTitle)",
            bodyPreview: "当便签抵达设定的提醒时间时，将在屏幕角落弹出此提醒卡片，支持一键完结或延后。",
            groupName: palette.groupName(todoGroup),
            sealCharacter: palette.groupSeal(todoGroup),
            dueAt: Date()
        )

        sync(
            dueNotes: store.unacknowledgedOverdueNotes,
            store: store,
            palette: palette,
            fontMode: fontMode,
            visualStyle: visualStyle,
            alertStyle: alertStyle,
            animeAlertStyle: animeAlertStyle,
            enablePopup: true,
            enableSound: false,
            silentMode: false,
            edge: edge,
            seamFrame: seamFrame,
            screen: screen
        )

        if let delay = autoDismissAfter {
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.previewAutoDismissWork = nil
                if self.viewModel.isPreviewSample {
                    self.hide(immediately: false)
                }
            }
            previewAutoDismissWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
    }

    func sync(
        dueNotes: [StickyNote],
        store: NoteStore,
        palette: ShanshuiPalette,
        fontMode: TypographyMode,
        visualStyle: VisualStyle = .shanshui,
        alertStyle: DueAlertStyle,
        animeAlertStyle: AnimeAlertStyle = .kawaiiBell,
        enablePopup: Bool,
        enableSound: Bool,
        silentMode: Bool,
        edge: EdgeSide,
        seamFrame: CGRect,
        screen: NSScreen
    ) {
        let realMapped: [DueReminderItem] = dueNotes.compactMap { note in
            guard let dueAt = note.dueAt else { return nil }
            let grp = store.resolvedGroup(for: note)
            return DueReminderItem(
                id: note.id,
                title: note.displayTitle,
                bodyPreview: note.cardBodyText,
                groupName: palette.groupName(grp),
                sealCharacter: palette.groupSeal(grp),
                dueAt: dueAt
            )
        }

        if !realMapped.isEmpty {
            samplePreviewItem = nil
        }

        var hasNewTrigger = false
        for item in realMapped {
            let sig = signature(for: item)
            if !announcedSignatures.contains(sig) {
                announcedSignatures.insert(sig)
                hasNewTrigger = true
                if !silentMode {
                    notificationBridge.postDueNotification(for: item)
                }
            }
        }

        if hasNewTrigger, enableSound, !silentMode {
            playGentleChime()
        }

        let effectiveItems: [DueReminderItem]
        let isSample: Bool
        if !realMapped.isEmpty {
            effectiveItems = realMapped
            isSample = false
        } else if let sample = samplePreviewItem {
            effectiveItems = [sample]
            isSample = true
        } else {
            effectiveItems = []
            isSample = false
        }

        guard (enablePopup || isSample), !silentMode, !effectiveItems.isEmpty else {
            hide(immediately: silentMode)
            return
        }

        if viewModel.items != effectiveItems {
            viewModel.items = effectiveItems
            if viewModel.selectedIndex >= effectiveItems.count {
                viewModel.selectedIndex = max(0, effectiveItems.count - 1)
            }
        }
        if viewModel.isPreviewSample != isSample {
            viewModel.isPreviewSample = isSample
        }
        if viewModel.palette != palette {
            viewModel.palette = palette
        }
        if viewModel.fontMode != fontMode {
            viewModel.fontMode = fontMode
        }
        if viewModel.visualStyle != visualStyle {
            viewModel.visualStyle = visualStyle
        }
        if viewModel.alertStyle != alertStyle {
            viewModel.alertStyle = alertStyle
        }
        if viewModel.animeAlertStyle != animeAlertStyle {
            viewModel.animeAlertStyle = animeAlertStyle
        }

        let size = visualStyle == .anime
            ? Self.animeCardSize(for: animeAlertStyle)
            : Self.cardSize(for: alertStyle)
        let targetFrame = targetPanelFrame(size: size, edge: edge, seamFrame: seamFrame, screen: screen)
        if let existing = panel {
            host?.frame = NSRect(origin: .zero, size: size)
            if existing.frame != targetFrame {
                existing.setFrame(targetFrame, display: true, animate: true)
            }
            if !existing.isVisible {
                existing.alphaValue = 1
                existing.orderFrontRegardless()
            }
            return
        }

        presentPanel(size: size, at: targetFrame, edge: edge)
    }

    func hide(immediately: Bool = false) {
        previewAutoDismissWork?.cancel()
        previewAutoDismissWork = nil
        samplePreviewItem = nil
        viewModel.items = []
        viewModel.selectedIndex = 0
        viewModel.isPreviewSample = false
        guard let panel else { return }
        self.panel = nil
        self.host = nil

        if immediately {
            panel.orderOut(nil)
            return
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        } completionHandler: {
            panel.orderOut(nil)
            panel.alphaValue = 1
        }
    }

    private func presentPanel(size: CGSize, at destination: CGRect, edge: EdgeSide) {
        var startFrame = destination
        switch edge {
        case .right: startFrame.origin.x += 16
        case .left: startFrame.origin.x -= 16
        case .top: startFrame.origin.y += 14
        case .bottom: startFrame.origin.y -= 14
        }

        let newPanel = PanelFactory.make(frame: startFrame, keyable: false)
        newPanel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 2)
        newPanel.hasShadow = true
        newPanel.alphaValue = 0

        let rootView = DueReminderView(
            viewModel: viewModel,
            onOpen: { [weak self] id in
                guard let self else { return }
                if self.viewModel.isPreviewSample {
                    self.hide()
                } else {
                    self.onOpenNote?(id)
                }
            },
            onComplete: { [weak self] id in
                guard let self else { return }
                if self.viewModel.isPreviewSample {
                    self.hide()
                } else {
                    self.onCompleteNote?(id)
                }
            },
            onSnooze: { [weak self] id, seconds in
                guard let self else { return }
                if self.viewModel.isPreviewSample {
                    self.hide()
                } else {
                    self.onSnoozeNote?(id, seconds)
                }
            },
            onAcknowledge: { [weak self] id in
                guard let self else { return }
                if self.viewModel.isPreviewSample {
                    self.hide()
                } else {
                    self.onAcknowledgeNote?(id)
                }
            }
        )
        let hosting = FirstMouseHostingView(rootView: rootView)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        newPanel.contentView = hosting
        newPanel.orderFrontRegardless()
        self.panel = newPanel
        self.host = hosting

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            newPanel.animator().alphaValue = 1
            newPanel.animator().setFrame(destination, display: true)
        }
    }

    private func targetPanelFrame(size: CGSize, edge: EdgeSide, seamFrame: CGRect, screen: NSScreen) -> CGRect {
        let visible = screen.visibleFrame
        var x: CGFloat
        var y: CGFloat

        switch edge {
        case .right:
            x = min(visible.maxX - size.width - 18, seamFrame.minX - size.width - 12)
            y = visible.maxY - size.height - 20
        case .left:
            x = max(visible.minX + 18, seamFrame.maxX + 12)
            y = visible.maxY - size.height - 20
        case .top:
            x = visible.maxX - size.width - 18
            y = min(visible.maxY - size.height - 18, seamFrame.minY - size.height - 12)
        case .bottom:
            x = visible.maxX - size.width - 18
            y = max(visible.minY + 18, seamFrame.maxY + 12)
        }

        x = EdgeGeometry.clamp(x, lower: visible.minX + 12, upper: visible.maxX - size.width - 12)
        y = EdgeGeometry.clamp(y, lower: visible.minY + 12, upper: visible.maxY - size.height - 12)
        return CGRect(x: x, y: y, width: size.width, height: size.height).integral
    }

    private func signature(for item: DueReminderItem) -> String {
        "\(item.id.uuidString):\(Int(item.dueAt.timeIntervalSince1970))"
    }

    private func playGentleChime() {
        let sound = NSSound(named: NSSound.Name("Glass"))
            ?? NSSound(named: NSSound.Name("Ping"))
        sound?.play()
    }
}

struct DueReminderView: View {
    @ObservedObject var viewModel: DueReminderViewModel
    let onOpen: (UUID) -> Void
    let onComplete: (UUID) -> Void
    let onSnooze: (UUID, TimeInterval) -> Void
    let onAcknowledge: (UUID) -> Void

    private var palette: ShanshuiPalette { viewModel.palette }
    private var fontMode: TypographyMode { viewModel.fontMode }

    private static let sundialShichenRing = ["午", "未", "申", "酉", "戌", "亥", "子", "丑", "寅", "卯", "辰", "巳"]
    private static let chronologicalShichen = ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]

    var body: some View {
        if let item = viewModel.currentItem {
            if viewModel.visualStyle == .anime {
                switch viewModel.animeAlertStyle {
                case .kawaiiBell:
                    animeKawaiiBellCard(for: item)
                case .mangaAction:
                    animeMangaActionCard(for: item)
                case .compactCapsule:
                    animeCompactCapsuleCard(for: item)
                }
            } else {
                switch viewModel.alertStyle {
                case .xishanFolio:
                    xishanFolioCard(for: item)
                case .sundialGnomon:
                    sundialGnomonCard(for: item)
                case .zhusilanLetter:
                    zhusilanLetterCard(for: item)
                case .sunriseMountain:
                    sunriseMountainCard(for: item)
                case .slimBanner:
                    slimBannerCard(for: item)
                }
            }
        }
    }

    // MARK: - Cartoon/Anime Due Reminder Cards (3 Forms)

    private func animeKawaiiBellCard(for item: DueReminderItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Color(hex: 0xFFFDF9)
            KawaiiNotebookBackdrop(dotOpacity: 0.36, showCloudsAndPaw: true)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    HStack(spacing: 3.5) {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("叮当提醒!")
                            .font(.system(size: 11.2, weight: .heavy, design: .rounded))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(palette.sealRed))

                    Text("✿ \(item.groupName) · \(DateText.dueFull(item.dueAt))")
                        .font(.system(size: 11.0, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.inkDan)
                        .lineLimit(1)

                    if viewModel.items.count > 1 {
                        queuePagerBadge
                    }
                    Spacer(minLength: 2)
                    dismissCircleButton(id: item.id)
                }

                noteContentArea(for: item, trailingPad: 0)
                Spacer(minLength: 0)
                actionRow(for: item)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 13)
        }
        .clipShape(shape)
        .overlay(
            ZStack {
                shape.inset(by: 1.5).strokeBorder(Color.white, lineWidth: 2.5)
                shape.strokeBorder(palette.sealRed.opacity(0.65), lineWidth: 1.7)
            }
        )
    }

    private func animeMangaActionCard(for item: DueReminderItem) -> some View {
        let black = Color(hex: 0x111111)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

        return ZStack(alignment: .topLeading) {
            shape.fill(black).offset(x: 5, y: 5)

            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text("ALERT!")
                        .font(.system(size: 10.2, weight: .black, design: .rounded))
                        .foregroundStyle(black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color(hex: 0xFFE600))

                    Text("#\(item.groupName) · \(DateText.dueFull(item.dueAt))")
                        .font(.system(size: 10.8, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)

                    if viewModel.items.count > 1 {
                        queuePagerBadge
                    }
                    Spacer()
                    dismissCircleButton(id: item.id)
                }
                .padding(.horizontal, 13)
                .frame(height: 28)
                .background(black)

                ZStack(alignment: .topLeading) {
                    Color(hex: 0xFFFDF6)
                    MangaHalftoneBackdrop(accentColor: palette.sealRed, showSpeedLines: true)

                    VStack(alignment: .leading, spacing: 9) {
                        noteContentArea(for: item, trailingPad: 0)
                        Spacer(minLength: 0)
                        actionRow(for: item)
                    }
                    .padding(.horizontal, 15)
                    .padding(.top, 11)
                    .padding(.bottom, 12)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(black, lineWidth: 2.4))
        }
        .padding(.trailing, 6)
        .padding(.bottom, 6)
    }

    private func animeCompactCapsuleCard(for item: DueReminderItem) -> some View {
        let radius: CGFloat = palette.isKawaii ? 18 : 10
        return ShanshuiFrostedContainer(
            palette: palette,
            density: .plain,
            cornerRadius: radius,
            showCorners: false
        ) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    XilingSealStamp(
                        text: palette.isManga ? "TIME!" : "闹钟",
                        variant: .whiteCut,
                        fontSize: 10.0,
                        sealColor: palette.sealRed,
                        palette: palette
                    )

                    Button {
                        onOpen(item.id)
                    } label: {
                        HStack(spacing: 5) {
                            Text(item.title)
                                .font(FuJianTypography.titleFont(13.6, mode: fontMode, weight: .bold))
                                .foregroundStyle(palette.inkJiao)
                                .lineLimit(1)
                            if !item.bodyPreview.isEmpty {
                                Text("· \(item.bodyPreview)")
                                    .font(FuJianTypography.bodyFont(11.6, mode: fontMode))
                                    .foregroundStyle(palette.inkNong)
                                    .lineLimit(1)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if viewModel.items.count > 1 {
                        queuePagerBadge
                    }
                    dismissCircleButton(id: item.id)
                }

                HStack(spacing: 6) {
                    Text("\(item.groupName) · \(DateText.dueFull(item.dueAt))")
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Button {
                        onComplete(item.id)
                    } label: {
                        Text(palette.copy.dueAlertCompleteButton)
                            .font(FuJianTypography.titleFont(11.0, mode: fontMode, weight: .bold))
                            .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 10 : 5, style: .continuous)
                                    .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                            )
                            .overlay {
                                if palette.isManga {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .strokeBorder(Color(hex: 0x111111), lineWidth: 1.5)
                                }
                            }
                    }
                    .buttonStyle(.plain)

                    snoozeChip(title: "延10分", compact: true) { onSnooze(item.id, 600) }
                    snoozeChip(title: "延1时", compact: true) { onSnooze(item.id, 3600) }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    // MARK: - 1. 溪山司晨 (Classic Wusilan Four-Corner Shanshui Folio)

    private func xishanFolioCard(for item: DueReminderItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ShanshuiFrostedContainer(
            palette: palette,
            density: .mist,
            cornerRadius: 12,
            showCorners: true
        ) {
            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: palette.sealRed,
                    midColor: palette.sealRed.opacity(0.45),
                    height: 3.5
                )

                VStack(alignment: .leading, spacing: 10) {
                    standardHeaderRow(for: item, prefix: "司晨响笺")
                    noteContentArea(for: item, trailingPad: 0)
                    Spacer(minLength: 0)
                    actionRow(for: item)
                }
                .padding(.horizontal, 15)
                .padding(.top, 12)
                .padding(.bottom, 13)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.sealRed.opacity(0.42), lineWidth: 1.05))
    }

    // MARK: - 2. 日晷圭影 (12-Shichen Gnomon Ruler + Song Astronomical Sundial Engraving)

    private func sundialGnomonCard(for item: DueReminderItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let shichenIdx = Self.chronologicalShichenIndex(for: item.dueAt)
        let rulerWindow = (-3...3).map { offset -> (char: String, active: Bool) in
            let idx = ((shichenIdx + offset) % 12 + 12) % 12
            return (Self.chronologicalShichen[idx], offset == 0)
        }

        return ShanshuiFrostedContainer(
            palette: palette,
            density: .plain,
            cornerRadius: 12,
            showCorners: false
        ) {
            ZStack(alignment: .topLeading) {
                sundialEngravingBackdrop(dueAt: item.dueAt)

                VStack(alignment: .leading, spacing: 0) {
                    // Top 12-Shichen Gnomon Scale Bar (十二时辰圭表刻度横尺)
                    HStack(spacing: 6) {
                        Text("圭晷")
                            .font(FuJianTypography.titleFont(11.2, mode: fontMode, weight: .bold))
                            .foregroundStyle(palette.sealRed)

                        HStack(spacing: 0) {
                            ForEach(Array(rulerWindow.enumerated()), id: \.offset) { _, entry in
                                VStack(spacing: 2) {
                                    Text(entry.char)
                                        .font(FuJianTypography.titleFont(10.2, mode: fontMode, weight: entry.active ? .bold : .regular))
                                        .foregroundStyle(entry.active ? palette.sealRed : palette.inkDan.opacity(0.68))
                                    if entry.active {
                                        Circle()
                                            .fill(palette.sealRed)
                                            .frame(width: 4.5, height: 4.5)
                                    } else {
                                        Rectangle()
                                            .fill(palette.boardBorder)
                                            .frame(width: 1, height: 4)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                            }
                        }

                        if viewModel.items.count > 1 {
                            queuePagerBadge
                        }

                        dismissCircleButton(id: item.id)
                    }
                    .padding(.horizontal, 13)
                    .padding(.top, 7)
                    .padding(.bottom, 5)
                    .background(palette.inkWash.opacity(palette.isDark ? 0.45 : 0.65))
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(palette.boardBorder)
                            .frame(height: 0.8)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(ShanshuiDuePickerCard.shichenName(for: item.dueAt))（\(DateText.dueFull(item.dueAt))）· \(item.sealCharacter)·\(item.groupName)")
                            .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: .semibold))
                            .foregroundStyle(palette.sealRed)

                        noteContentArea(for: item, trailingPad: 56)
                        Spacer(minLength: 0)
                        actionRow(for: item)
                    }
                    .padding(.horizontal, 15)
                    .padding(.top, 10)
                    .padding(.bottom, 13)
                }
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.sealRed.opacity(0.40), lineWidth: 1.05))
    }

    private func sundialEngravingBackdrop(dueAt: Date) -> some View {
        let cal = Calendar.current
        let hour = Double(cal.component(.hour, from: dueAt))
        let minute = Double(cal.component(.minute, from: dueAt))
        let decimalHour = hour + minute / 60.0
        // Traditional Sundial: 12:00 (午正) at top (-90 deg), 15 deg per hour clockwise
        let needleDeg = -90.0 + (decimalHour - 12.0) * 15.0
        let activeRingIdx = (((Int( floor((decimalHour + 1.0) / 2.0) ) - 6) % 12) + 12) % 12

        return Canvas { context, size in
            let cx = size.width - 54
            let cy = size.height * 0.46
            let r1: CGFloat = 48
            let r2: CGFloat = 34
            let red = palette.sealRed

            context.stroke(
                Path(ellipseIn: CGRect(x: cx - r1, y: cy - r1, width: r1 * 2, height: r1 * 2)),
                with: .color(red.opacity(0.22)),
                lineWidth: 0.95
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: cx - r2, y: cy - r2, width: r2 * 2, height: r2 * 2)),
                with: .color(red.opacity(0.16)),
                lineWidth: 0.8
            )

            // 24 radial ticks
            for t in 0..<24 {
                let rad = (-90.0 + Double(t) * 15.0) * .pi / 180.0
                let innerR: CGFloat = t.isMultiple(of: 2) ? r2 : (r1 - 5)
                var tick = Path()
                tick.move(to: CGPoint(x: cx + CGFloat(cos(rad)) * innerR, y: cy + CGFloat(sin(rad)) * innerR))
                tick.addLine(to: CGPoint(x: cx + CGFloat(cos(rad)) * r1, y: cy + CGFloat(sin(rad)) * r1))
                context.stroke(tick, with: .color(red.opacity(0.22)), lineWidth: 0.8)
            }

            // Cast sun-shadow wedge & gnomon pointer
            let s1 = (needleDeg - 7.0) * .pi / 180.0
            let s2 = (needleDeg + 7.0) * .pi / 180.0
            let nRad = needleDeg * .pi / 180.0
            var wedge = Path()
            wedge.move(to: CGPoint(x: cx, y: cy))
            wedge.addLine(to: CGPoint(x: cx + CGFloat(cos(s1)) * r2, y: cy + CGFloat(sin(s1)) * r2))
            wedge.addLine(to: CGPoint(x: cx + CGFloat(cos(s2)) * r2, y: cy + CGFloat(sin(s2)) * r2))
            wedge.closeSubpath()
            context.fill(wedge, with: .color(red.opacity(0.13)))

            var needle = Path()
            needle.move(to: CGPoint(x: cx, y: cy))
            needle.addLine(to: CGPoint(x: cx + CGFloat(cos(nRad)) * (r2 + 2), y: cy + CGFloat(sin(nRad)) * (r2 + 2)))
            context.stroke(needle, with: .color(red.opacity(0.68)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            context.fill(Path(ellipseIn: CGRect(x: cx - 2.4, y: cy - 2.4, width: 4.8, height: 4.8)), with: .color(red.opacity(0.68)))

            // 12 Shichen glyphs around annulus
            for idx in 0..<12 {
                let rad = (-90.0 + Double(idx) * 30.0) * .pi / 180.0
                let midR: CGFloat = 41
                let pt = CGPoint(x: cx + CGFloat(cos(rad)) * midR, y: cy + CGFloat(sin(rad)) * midR)
                let isActive = idx == activeRingIdx
                if isActive {
                    let badge = CGRect(x: pt.x - 6.6, y: pt.y - 6.6, width: 13.2, height: 13.2)
                    context.fill(Path(ellipseIn: badge), with: .color(red.opacity(0.92)))
                }
                let text = Text(Self.sundialShichenRing[idx])
                    .font(FuJianTypography.titleFont(8.8, mode: fontMode, weight: isActive ? .bold : .regular))
                    .foregroundColor(isActive ? Color(hex: 0xFAF7F0) : red.opacity(0.35))
                context.draw(text, at: pt, anchor: .center)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - 3. 朱丝尺牍 (Song 8-Column Zhusilan Letter Paper + Tilted 4-Char Seal)

    private func zhusilanLetterCard(for item: DueReminderItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ShanshuiFrostedContainer(
            palette: palette,
            density: .plain,
            cornerRadius: 12,
            showCorners: false
        ) {
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    let inset = CGRect(x: 10, y: 10, width: size.width - 20, height: size.height - 20)
                    context.stroke(Path(inset), with: .color(palette.sealRed.opacity(0.20)), lineWidth: 0.9)

                    var colX: CGFloat = 46
                    while colX < size.width - 16 {
                        var line = Path()
                        line.move(to: CGPoint(x: colX, y: 10))
                        line.addLine(to: CGPoint(x: colX, y: size.height - 10))
                        context.stroke(line, with: .color(palette.sealRed.opacity(0.11)), lineWidth: 0.8)
                        colX += 38
                    }

                    // Left calligraphic tapered Cinnabar vertical brush stroke
                    var brush = Path()
                    brush.move(to: CGPoint(x: 10, y: 10))
                    brush.addLine(to: CGPoint(x: 14.4, y: 10))
                    brush.addQuadCurve(
                        to: CGPoint(x: 11.2, y: size.height - 10),
                        control: CGPoint(x: 13.8, y: size.height * 0.6)
                    )
                    brush.addLine(to: CGPoint(x: 10, y: size.height - 10))
                    brush.closeSubpath()
                    context.fill(brush, with: .color(palette.sealRed))
                }
                .allowsHitTesting(false)

                // Tilted 4-character carved square seal「时辰已至」positioned cleanly below top-right close button
                fourCharCarvedSeal
                    .rotationEffect(.degrees(-6))
                    .padding(.top, 44)
                    .padding(.trailing, 18)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
                    .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("尺牍司晨 · \(item.sealCharacter)·\(item.groupName) · \(DateText.dueFull(item.dueAt))")
                            .font(FuJianTypography.titleFont(11.4, mode: fontMode, weight: .bold))
                            .foregroundStyle(palette.sealRed)

                        if viewModel.items.count > 1 {
                            queuePagerBadge
                        }
                        Spacer(minLength: 4)
                        dismissCircleButton(id: item.id)
                    }

                    noteContentArea(for: item, trailingPad: 54)
                    Spacer(minLength: 0)
                    actionRow(for: item)
                }
                .padding(.leading, 22)
                .padding(.trailing, 15)
                .padding(.top, 14)
                .padding(.bottom, 14)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.sealRed.opacity(0.38), lineWidth: 1.05))
    }

    private var fourCharCarvedSeal: some View {
        VStack(spacing: 1) {
            HStack(spacing: 2) {
                Text("时")
                Text("已")
            }
            HStack(spacing: 2) {
                Text("辰")
                Text("至")
            }
        }
        .font(FuJianTypography.sealFont(10.5))
        .foregroundStyle(palette.sealRed)
        .padding(4.5)
        .background(
            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                .fill(palette.seamBg.opacity(0.92))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                .strokeBorder(
                    palette.sealRed.opacity(0.85),
                    style: StrokeStyle(lineWidth: 1.25, lineCap: .round, dash: [24, 2.5, 18, 2.0])
                )
        )
    }

    // MARK: - 4. 破晓云山 (Pure Shanshui Sunrise Peaks & Cloud Belt)

    private func sunriseMountainCard(for item: DueReminderItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        let shichen = ShanshuiDuePickerCard.shichenName(for: item.dueAt)

        return ShanshuiFrostedContainer(
            palette: palette,
            density: .plain,
            cornerRadius: 12,
            showCorners: false
        ) {
            ZStack(alignment: .topLeading) {
                Canvas { context, size in
                    let w = size.width
                    let h = size.height
                    let sunCenter = CGPoint(x: w - 70, y: 84)
                    context.fill(
                        Path(ellipseIn: CGRect(x: sunCenter.x - 24, y: sunCenter.y - 24, width: 48, height: 48)),
                        with: .color(palette.sealRed.opacity(palette.isDark ? 0.22 : 0.14))
                    )
                    context.fill(
                        Path(ellipseIn: CGRect(x: sunCenter.x - 14.5, y: sunCenter.y - 14.5, width: 29, height: 29)),
                        with: .color(palette.sealRed.opacity(palette.isDark ? 0.78 : 0.82))
                    )

                    // Two distant wild geese flying past sunrise
                    var goose = Path()
                    goose.move(to: CGPoint(x: w - 114, y: 56))
                    goose.addQuadCurve(to: CGPoint(x: w - 106, y: 55), control: CGPoint(x: w - 110, y: 52))
                    goose.addQuadCurve(to: CGPoint(x: w - 98, y: 56), control: CGPoint(x: w - 102, y: 52))
                    context.stroke(goose, with: .color(palette.inkDan.opacity(0.55)), lineWidth: 1.05)

                    // Layered ink mountain peaks
                    var peaks = Path()
                    peaks.move(to: CGPoint(x: w * 0.40, y: h))
                    peaks.addLine(to: CGPoint(x: w * 0.64, y: 88))
                    peaks.addLine(to: CGPoint(x: w * 0.77, y: 122))
                    peaks.addLine(to: CGPoint(x: w * 0.88, y: 76))
                    peaks.addLine(to: CGPoint(x: w, y: 116))
                    peaks.addLine(to: CGPoint(x: w, y: h))
                    peaks.closeSubpath()
                    context.fill(peaks, with: .color(palette.mountainInk.opacity(palette.isDark ? 0.17 : 0.12)))

                    var fore = Path()
                    fore.move(to: CGPoint(x: 0, y: h))
                    fore.addLine(to: CGPoint(x: 0, y: h - 32))
                    fore.addQuadCurve(to: CGPoint(x: w * 0.52, y: h - 36), control: CGPoint(x: w * 0.26, y: h - 56))
                    fore.addQuadCurve(to: CGPoint(x: w, y: h - 54), control: CGPoint(x: w * 0.78, y: h - 20))
                    fore.addLine(to: CGPoint(x: w, y: h))
                    fore.closeSubpath()
                    context.fill(fore, with: .color(palette.mountainInk.opacity(palette.isDark ? 0.13 : 0.08)))

                    // Drifting blank Xuan cloud ribbon
                    var cloud = Path()
                    cloud.move(to: CGPoint(x: w * 0.54, y: 125))
                    cloud.addQuadCurve(to: CGPoint(x: w - 8, y: 123), control: CGPoint(x: w * 0.76, y: 113))
                    context.stroke(cloud, with: .color(palette.seamBg.opacity(0.82)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                }
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(palette.sealRed)
                            .frame(width: 7, height: 7)

                        Text("破晓司晨 · \(item.groupName) · \(DateText.dueFull(item.dueAt))（\(shichen)）")
                            .font(FuJianTypography.titleFont(11.4, mode: fontMode, weight: .bold))
                            .foregroundStyle(palette.sealRed)

                        if viewModel.items.count > 1 {
                            queuePagerBadge
                        }
                        Spacer(minLength: 4)
                        dismissCircleButton(id: item.id)
                    }

                    noteContentArea(for: item, trailingPad: 56)
                    Spacer(minLength: 0)
                    actionRow(for: item)
                }
                .padding(.horizontal, 15)
                .padding(.top, 13)
                .padding(.bottom, 13)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.boardBorder, lineWidth: 1.05))
    }

    // MARK: - 5. 素简横卷 (Compact 108pt Low-Profile Horizontal Scroll Banner)

    private func slimBannerCard(for item: DueReminderItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        let shichen = ShanshuiDuePickerCard.shichenName(for: item.dueAt)

        return ShanshuiFrostedContainer(
            palette: palette,
            density: .mist,
            cornerRadius: 11,
            showCorners: false
        ) {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(palette.sealRed)
                    .frame(width: 3.5)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 7) {
                        XilingSealStamp(
                            text: "时至",
                            variant: .whiteCut,
                            fontSize: 10.0,
                            sealColor: palette.sealRed
                        )

                        Button {
                            onOpen(item.id)
                        } label: {
                            HStack(spacing: 5) {
                                Text(item.title)
                                    .font(FuJianTypography.titleFont(13.6, mode: fontMode, weight: .bold))
                                    .foregroundStyle(palette.inkJiao)
                                    .lineLimit(1)

                                if !item.bodyPreview.isEmpty {
                                    Text("· \(item.bodyPreview)")
                                        .font(FuJianTypography.bodyFont(11.6, mode: fontMode))
                                        .foregroundStyle(palette.inkNong)
                                        .lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if viewModel.items.count > 1 {
                            queuePagerBadge
                        }

                        dismissCircleButton(id: item.id)
                    }

                    HStack(spacing: 6) {
                        Text("\(item.sealCharacter)·\(item.groupName) · \(DateText.dueFull(item.dueAt)) \(shichen)")
                            .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                            .foregroundStyle(palette.inkDan)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        Button {
                            onComplete(item.id)
                        } label: {
                            Text("✓ 已毕")
                                .font(FuJianTypography.titleFont(11.2, mode: fontMode, weight: .bold))
                                .foregroundStyle(Color(hex: 0xFAF7F0))
                                .padding(.horizontal, 9.5)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(palette.sealRed)
                                )
                        }
                        .buttonStyle(.plain)

                        snoozeChip(title: "延10分", compact: true) {
                            onSnooze(item.id, 600)
                        }
                        snoozeChip(title: "延1时", compact: true) {
                            onSnooze(item.id, 3600)
                        }
                    }
                }
                .padding(.leading, 12)
                .padding(.trailing, 13)
                .padding(.vertical, 10)
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(palette.sealRed.opacity(0.40), lineWidth: 1.0))
    }

    // MARK: - Shared Building Blocks

    private static func chronologicalShichenIndex(for date: Date) -> Int {
        let hour = Calendar.current.component(.hour, from: date)
        return ((hour + 1) / 2) % 12
    }

    private func standardHeaderRow(for item: DueReminderItem, prefix: String) -> some View {
        HStack(spacing: 8) {
            XilingSealStamp(
                text: "时至",
                variant: .whiteCut,
                fontSize: 11.2,
                sealColor: palette.sealRed
            )

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Text("\(prefix) · \(item.sealCharacter)·\(item.groupName)")
                        .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.sealRed)

                    if viewModel.items.count > 1 {
                        queuePagerBadge
                    }
                }

                Text("约定 \(DateText.dueFull(item.dueAt)) · \(ShanshuiDuePickerCard.shichenName(for: item.dueAt))已到")
                    .font(FuJianTypography.bodyFont(10.3, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }

            Spacer(minLength: 4)

            dismissCircleButton(id: item.id)
        }
    }

    private var queuePagerBadge: some View {
        HStack(spacing: 3) {
            Button {
                viewModel.selectedIndex = max(0, viewModel.selectedIndex - 1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 8.5, weight: .bold))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.selectedIndex == 0)

            Text("\(viewModel.selectedIndex + 1)/\(viewModel.items.count)")
                .font(FuJianTypography.monoFont(10))

            Button {
                viewModel.selectedIndex = min(viewModel.items.count - 1, viewModel.selectedIndex + 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 8.5, weight: .bold))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.selectedIndex >= viewModel.items.count - 1)
        }
        .foregroundStyle(palette.inkDan)
        .padding(.horizontal, 5)
        .padding(.vertical, 1.5)
        .background(Capsule().fill(palette.inkWash))
    }

    private func dismissCircleButton(id: UUID) -> some View {
        Button {
            onAcknowledge(id)
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 9.2, weight: .semibold))
                .foregroundStyle(palette.inkDan)
                .frame(width: 21, height: 21)
                .background(Circle().fill(palette.inkWash.opacity(0.75)))
        }
        .buttonStyle(.plain)
        .help("\(palette.copy.dueAlertAckButton)并收起此提醒")
    }

    private func noteContentArea(for item: DueReminderItem, trailingPad: CGFloat) -> some View {
        Button {
            onOpen(item.id)
        } label: {
            VStack(alignment: .leading, spacing: 3.5) {
                Text(item.title)
                    .font(FuJianTypography.titleFont(14.5, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.inkJiao)
                    .lineLimit(1)

                Text(item.bodyPreview.isEmpty ? "点击此笺展开编辑或审阅详情…" : item.bodyPreview)
                    .font(FuJianTypography.bodyFont(12.0, mode: fontMode))
                    .foregroundStyle(item.bodyPreview.isEmpty ? palette.inkQing : palette.inkNong)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(.trailing, trailingPad)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func actionRow(for item: DueReminderItem) -> some View {
        let btnCorner: CGFloat = palette.isKawaii ? 11 : 5.5
        return HStack(spacing: 7) {
            Button {
                onComplete(item.id)
            } label: {
                Text(palette.copy.dueAlertCompleteButton)
                    .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                            .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                    )
                    .overlay {
                        if palette.isManga {
                            RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                .strokeBorder(Color(hex: 0x111111), lineWidth: 1.8)
                        }
                    }
            }
            .buttonStyle(.plain)

            snoozeChip(title: "延 10 分") {
                onSnooze(item.id, 600)
            }

            snoozeChip(title: "延 1 时") {
                onSnooze(item.id, 3600)
            }

            Spacer(minLength: 2)

            Button {
                onAcknowledge(item.id)
            } label: {
                Text(palette.copy.dueAlertAckButton)
                    .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.inkDan)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4.5)
            }
            .buttonStyle(.plain)
        }
    }

    private func snoozeChip(title: String, compact: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(FuJianTypography.bodyFont(compact ? 10.8 : 11.2, mode: fontMode, weight: .medium))
                .foregroundStyle(palette.inkJiao)
                .padding(.horizontal, compact ? 7.5 : 9)
                .padding(.vertical, compact ? 4 : 5)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                )
        }
        .buttonStyle(.plain)
    }
}
