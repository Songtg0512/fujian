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

    var currentItem: DueReminderItem? {
        guard !items.isEmpty else { return nil }
        let idx = min(max(0, selectedIndex), items.count - 1)
        return items[idx]
    }
}

/// Bridges macOS `UNUserNotificationCenterDelegate` callbacks back onto `@MainActor`.
final class SystemNotificationBridge: NSObject, UNUserNotificationCenterDelegate {
    var onOpenNote: ((UUID) -> Void)?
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
        let rawID = response.notification.request.content.userInfo["noteID"] as? String
        completionHandler()
        guard let rawID, let uuid = UUID(uuidString: rawID) else { return }
        DispatchQueue.main.async { [weak self] in
            self?.onOpenNote?(uuid)
        }
    }
}

/// Manages proactive Shanshui due-time alerts:
/// 1. Always-reliable non-activating Xuan-paper floating card (`司晨响笺`) with 1-click Complete / Snooze / Acknowledge;
/// 2. Crisp acoustic chime (`NSSound`);
/// 3. Native macOS Notification Center banner (`UNUserNotificationCenter`).
@MainActor
final class DueReminderController {
    private static let cardSize = CGSize(width: 356, height: 174)

    private var panel: NSPanel?
    private let viewModel = DueReminderViewModel()
    private let notificationBridge = SystemNotificationBridge()
    private var announcedSignatures = Set<String>()

    var onOpenNote: ((UUID) -> Void)? {
        didSet { notificationBridge.onOpenNote = onOpenNote }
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

    func orderFrontIfVisible() {
        if let panel, !viewModel.items.isEmpty {
            panel.orderFrontRegardless()
        }
    }

    func sync(
        dueNotes: [StickyNote],
        store: NoteStore,
        palette: ShanshuiPalette,
        fontMode: TypographyMode,
        enablePopup: Bool,
        enableSound: Bool,
        silentMode: Bool,
        edge: EdgeSide,
        seamFrame: CGRect,
        screen: NSScreen
    ) {
        let mapped: [DueReminderItem] = dueNotes.compactMap { note in
            guard let dueAt = note.dueAt else { return nil }
            let grp = store.resolvedGroup(for: note)
            return DueReminderItem(
                id: note.id,
                title: note.displayTitle,
                bodyPreview: note.cardBodyText,
                groupName: grp.name,
                sealCharacter: grp.sealCharacter,
                dueAt: dueAt
            )
        }

        // Detect newly reached due schedules (keyed by noteID + dueAt epoch second)
        var hasNewTrigger = false
        for item in mapped {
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

        guard enablePopup, !silentMode, !mapped.isEmpty else {
            hide(immediately: silentMode)
            return
        }

        if viewModel.items != mapped {
            viewModel.items = mapped
            if viewModel.selectedIndex >= mapped.count {
                viewModel.selectedIndex = max(0, mapped.count - 1)
            }
        }
        if viewModel.palette != palette {
            viewModel.palette = palette
        }
        if viewModel.fontMode != fontMode {
            viewModel.fontMode = fontMode
        }

        let targetFrame = targetPanelFrame(edge: edge, seamFrame: seamFrame, screen: screen)
        if let existing = panel {
            if existing.frame != targetFrame {
                existing.setFrame(targetFrame, display: true)
            }
            if !existing.isVisible {
                existing.alphaValue = 1
                existing.orderFrontRegardless()
            }
            return
        }

        presentPanel(at: targetFrame, edge: edge)
    }

    func hide(immediately: Bool = false) {
        viewModel.items = []
        viewModel.selectedIndex = 0
        guard let panel else { return }
        self.panel = nil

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

    private func presentPanel(at destination: CGRect, edge: EdgeSide) {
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
            onOpen: { [weak self] id in self?.onOpenNote?(id) },
            onComplete: { [weak self] id in self?.onCompleteNote?(id) },
            onSnooze: { [weak self] id, seconds in self?.onSnoozeNote?(id, seconds) },
            onAcknowledge: { [weak self] id in self?.onAcknowledgeNote?(id) }
        )
        let host = FirstMouseHostingView(rootView: rootView)
        host.frame = NSRect(origin: .zero, size: Self.cardSize)
        host.autoresizingMask = [.width, .height]
        newPanel.contentView = host
        newPanel.orderFrontRegardless()
        self.panel = newPanel

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            newPanel.animator().alphaValue = 1
            newPanel.animator().setFrame(destination, display: true)
        }
    }

    private func targetPanelFrame(edge: EdgeSide, seamFrame: CGRect, screen: NSScreen) -> CGRect {
        let visible = screen.visibleFrame
        let size = Self.cardSize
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

    var body: some View {
        if let item = viewModel.currentItem {
            ShanshuiFrostedContainer(
                palette: palette,
                density: .mist,
                cornerRadius: 13,
                showCorners: true
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    InkBrushTopBar(
                        startColor: palette.sealRed,
                        midColor: palette.sealRed.opacity(0.45),
                        height: 3.5
                    )

                    VStack(alignment: .leading, spacing: 10) {
                        headerRow(for: item)
                        noteContentArea(for: item)
                        Spacer(minLength: 0)
                        actionRow(for: item)
                    }
                    .padding(.horizontal, 15)
                    .padding(.top, 12)
                    .padding(.bottom, 13)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(palette.sealRed.opacity(0.45), lineWidth: 1.05)
            )
        }
    }

    private func headerRow(for item: DueReminderItem) -> some View {
        HStack(spacing: 8) {
            XilingSealStamp(
                text: "时至",
                variant: .whiteCut,
                fontSize: 11.2,
                sealColor: palette.sealRed
            )

            VStack(alignment: .leading, spacing: 1.5) {
                HStack(spacing: 5) {
                    Text("司晨响笺 · \(item.sealCharacter)·\(item.groupName)")
                        .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.sealRed)

                    if viewModel.items.count > 1 {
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
                }

                Text("约定 \(DateText.dueFull(item.dueAt)) · 时辰已到")
                    .font(FuJianTypography.bodyFont(10.3, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
            }

            Spacer(minLength: 4)

            Button {
                onAcknowledge(item.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.inkDan)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(palette.inkWash.opacity(0.75)))
            }
            .buttonStyle(.plain)
            .help("知悉并收起此提醒")
        }
    }

    private func noteContentArea(for item: DueReminderItem) -> some View {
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func actionRow(for item: DueReminderItem) -> some View {
        HStack(spacing: 7) {
            Button {
                onComplete(item.id)
            } label: {
                Text("✓ 记为已毕")
                    .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .bold))
                    .foregroundStyle(Color(hex: 0xFAF7F0))
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .fill(palette.sealRed)
                    )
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
                Text("知悉")
                    .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.inkDan)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4.5)
            }
            .buttonStyle(.plain)
        }
    }

    private func snoozeChip(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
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
