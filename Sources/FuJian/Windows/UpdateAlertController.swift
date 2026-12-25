import AppKit
import Combine
import FuJianCore
import SwiftUI

@MainActor
final class UpdateAlertController {
    private static let cardSize = CGSize(width: 446, height: 356)

    private var panel: NSPanel?
    private var host: FirstMouseHostingView<UpdateAlertView>?
    private var cancellables = Set<AnyCancellable>()

    var isVisible: Bool {
        panel?.isVisible == true
    }

    func present(
        updateManager: UpdateManager,
        preferences: AppPreferences,
        activateApp: Bool
    ) {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
            ?? NSScreen.main
            ?? NSScreen.screens[0]
        let usable = screen.visibleFrame
        let size = Self.cardSize

        // Place gently in upper-right notification zone on background push, or dead-center on manual check
        let targetOrigin: CGPoint
        if activateApp {
            targetOrigin = CGPoint(
                x: round(usable.midX - size.width * 0.5),
                y: round(usable.midY - size.height * 0.5 + 14)
            )
        } else {
            targetOrigin = CGPoint(
                x: round(usable.maxX - size.width - 20),
                y: round(usable.maxY - size.height - 20)
            )
        }
        let targetFrame = CGRect(origin: targetOrigin, size: size)

        let root = UpdateAlertView(
            updateManager: updateManager,
            preferences: preferences,
            onDismiss: { [weak self] in
                self?.close(animated: true)
            }
        )

        if let existing = panel, let existingHost = host {
            existingHost.rootView = root
            if !existing.isVisible {
                existing.setFrame(targetFrame, display: true)
                existing.alphaValue = 1
                existing.orderFrontRegardless()
            } else {
                existing.orderFrontRegardless()
            }
            if activateApp {
                NSApp.activate(ignoringOtherApps: true)
                existing.makeKeyAndOrderFront(nil)
            }
            return
        }

        var startFrame = targetFrame
        startFrame.origin.y += 10

        let newPanel = PanelFactory.make(frame: startFrame, keyable: true)
        newPanel.hasShadow = true
        newPanel.level = .statusBar
        newPanel.isMovableByWindowBackground = true

        let hosting = FirstMouseHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        newPanel.contentView = hosting
        newPanel.alphaValue = 0
        newPanel.orderFrontRegardless()

        if activateApp {
            NSApp.activate(ignoringOtherApps: true)
            newPanel.makeKeyAndOrderFront(nil)
        }

        self.panel = newPanel
        self.host = hosting

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
            newPanel.animator().setFrame(targetFrame, display: true)
            newPanel.animator().alphaValue = 1
        }
    }

    func close(animated: Bool) {
        guard let targetPanel = panel else { return }
        panel = nil
        host = nil
        targetPanel.ignoresMouseEvents = true

        if animated {
            var endFrame = targetPanel.frame
            endFrame.origin.y += 8
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.13
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                targetPanel.animator().setFrame(endFrame, display: true)
                targetPanel.animator().alphaValue = 0
            } completionHandler: {
                targetPanel.orderOut(nil)
                targetPanel.alphaValue = 1
            }
        } else {
            targetPanel.orderOut(nil)
        }
    }
}

// MARK: - Multi-World Update Push & Upgrader View

private struct UpdateAlertView: View {
    @ObservedObject var updateManager: UpdateManager
    @ObservedObject var preferences: AppPreferences
    let onDismiss: () -> Void

    private var palette: ShanshuiPalette {
        ShanshuiPalette.current(for: preferences)
    }
    private var fontMode: TypographyMode { preferences.typographyMode }

    var body: some View {
        let corner = palette.containerCornerRadius

        ZStack(alignment: .topLeading) {
            ShanshuiFrostedContainer(
                palette: palette,
                density: preferences.mountainDensity == .plain ? .plain : .mist,
                cornerRadius: corner,
                showCorners: !palette.isAnime
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    InkBrushTopBar(
                        startColor: palette.sealRed,
                        midColor: palette.inkJiao.opacity(0.65),
                        height: 4,
                        palette: palette
                    )

                    contentBody
                        .padding(.horizontal, 20)
                        .padding(.top, 16)
                        .padding(.bottom, 16)
                }
            }
        }
        .padding(palette.isManga ? 6 : 2)
        .frame(width: 446, height: 356)
        .onExitCommand(perform: handleCloseTap)
    }

    @ViewBuilder
    private var contentBody: some View {
        switch updateManager.phase {
        case .idle, .checking:
            checkingStateView

        case .upToDate(let version, _):
            upToDateStateView(version: version)

        case .updateAvailable(let info):
            updateDetailView(info: info, progressState: nil)

        case .downloading(let info, let progress, let receivedMB, let totalMB):
            updateDetailView(
                info: info,
                progressState: .downloading(progress: progress, receivedMB: receivedMB, totalMB: totalMB)
            )

        case .verifying(let info):
            updateDetailView(info: info, progressState: .verifying)

        case .installing(let info):
            updateDetailView(info: info, progressState: .installing)

        case .manualReplaceReady(let info, let stagedAppURL):
            manualReplaceView(info: info, stagedAppURL: stagedAppURL)

        case .error(let message, let fallbackURL):
            errorStateView(message: message, fallbackURL: fallbackURL)
        }
    }

    private enum ProgressDisplay {
        case downloading(progress: Double, receivedMB: Double, totalMB: Double)
        case verifying
        case installing
    }

    // MARK: - 1. Main Update Push & 1-Click Install Card

    private func updateDetailView(info: ReleaseUpdateInfo, progressState: ProgressDisplay?) -> some View {
        let btnCorner: CGFloat = palette.isKawaii ? 10 : 6
        let badgeLabel = palette.isManga ? "NEW!" : (palette.isKawaii ? "更新" : "新卷")
        let headline = palette.isManga
            ? "发现新版本 \(info.tag) 登场！"
            : (palette.isKawaii ? "发现元气新版本 \(info.tag)" : "飞鸿传书 · 发现新版本 \(info.tag)")

        return VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(alignment: .center, spacing: 10) {
                XilingSealStamp(
                    text: badgeLabel,
                    variant: .whiteCut,
                    fontSize: 11.2,
                    sealColor: palette.sealRed,
                    palette: palette
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(headline)
                        .font(FuJianTypography.titleFont(15.5, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)

                    HStack(spacing: 6) {
                        Text("当前 v\(info.currentVersion)")
                            .font(FuJianTypography.monoFont(10.5))
                            .foregroundStyle(palette.inkDan)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.sealRed)
                        Text("最新 v\(info.displayVersion)")
                            .font(FuJianTypography.monoFont(10.5, weight: .bold))
                            .foregroundStyle(palette.sealRed)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(palette.sealRedWash)
                            )
                    }
                }

                Spacer()

                Button(action: handleCloseTap) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(palette.inkDan)
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                .fill(palette.inkWash)
                        )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }

            // Formatted Release Notes Box (Rendered cleanly without raw Markdown clutter)
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 5.5) {
                    ForEach(parsedNoteRows(from: info.releaseNotes)) { row in
                        releaseNoteRowView(row)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: palette.isKawaii ? 11 : 7, style: .continuous)
                    .fill(palette.seamBg.opacity(0.82))
            )
            .overlay(
                RoundedRectangle(cornerRadius: palette.isKawaii ? 11 : 7, style: .continuous)
                    .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.5 : 0.85)
            )

            // Progress or Footer Buttons
            if let progressState {
                progressFooter(info: info, state: progressState, btnCorner: btnCorner)
            } else {
                HStack(spacing: 8) {
                    Button {
                        updateManager.skipVersion(info)
                        onDismiss()
                    } label: {
                        Text("跳过此版")
                            .font(FuJianTypography.bodyFont(11.2, mode: fontMode))
                            .foregroundStyle(palette.inkQing)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        NSWorkspace.shared.open(info.releasePageURL)
                    } label: {
                        Text("前往下载页 ↗")
                            .font(FuJianTypography.bodyFont(11.2, mode: fontMode))
                            .foregroundStyle(palette.inkDan)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Spacer()

                    Button(action: onDismiss) {
                        Text("稍后提醒")
                            .font(FuJianTypography.bodyFont(11.6, mode: fontMode, weight: .medium))
                            .foregroundStyle(palette.inkNong)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6.5)
                            .background(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .fill(palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.85)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()

                    Button {
                        updateManager.downloadAndInstall(info)
                    } label: {
                        HStack(spacing: 4.5) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text(info.zipAsset != nil ? "一键更新并重启" : "下载安装包")
                                .font(FuJianTypography.titleFont(12.0, mode: fontMode, weight: .bold))
                        }
                        .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6.5)
                        .background(
                            RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                                .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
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
                }
            }
        }
    }

    @ViewBuilder
    private func progressFooter(info: ReleaseUpdateInfo, state: ProgressDisplay, btnCorner: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                switch state {
                case .downloading(let pct, let rec, let tot):
                    Text(String(format: "正在下载通用安装包… %.0f%%（%.1f / %.1f MB）", pct * 100, rec, tot))
                        .font(FuJianTypography.bodyFont(11.3, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.inkJiao)
                case .verifying:
                    Text("正在执行 SHA-256 完整性校验与解压验证…")
                        .font(FuJianTypography.bodyFont(11.3, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.sealRed)
                case .installing:
                    Text("校验通过，正在原地替换应用并自动重启浮笺…")
                        .font(FuJianTypography.bodyFont(11.3, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.sealRed)
                }

                Spacer()

                if case .downloading = state {
                    Button("取消") {
                        updateManager.cancelDownload()
                    }
                    .buttonStyle(.plain)
                    .font(FuJianTypography.bodyFont(11.0, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
                    .pointingHandCursor()
                }
            }

            GeometryReader { geo in
                let fraction: CGFloat = {
                    switch state {
                    case .downloading(let pct, _, _): return CGFloat(min(max(pct, 0.04), 1.0))
                    case .verifying, .installing: return 1.0
                    }
                }()
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.inkWash)
                        .frame(height: 7)
                    Capsule()
                        .fill(palette.isManga ? Color(hex: 0x111111) : palette.sealRed)
                        .frame(width: max(10, geo.size.width * fraction), height: 7)
                        .animation(.easeOut(duration: 0.15), value: fraction)
                }
            }
            .frame(height: 7)
        }
    }

    // MARK: - 2. Checking / Up-to-Date / Manual Fallback / Error Views

    private var checkingStateView: some View {
        VStack(spacing: 14) {
            Spacer()
            ProgressView()
                .controlSize(.regular)
            Text("正在连接 GitHub Releases 检查最新版本…")
                .font(FuJianTypography.titleFont(13.5, mode: fontMode))
                .foregroundStyle(palette.inkJiao)
            Text("当前已安装版本：v\(updateManager.currentVersionString)")
                .font(FuJianTypography.monoFont(11))
                .foregroundStyle(palette.inkDan)
            Spacer()
            HStack {
                Spacer()
                secondaryCloseButton(label: "后台运行")
            }
        }
    }

    private func upToDateStateView(version: String) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(palette.sealRed)

            Text("当前已是最新版本（v\(version)）")
                .font(FuJianTypography.titleFont(15.5, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.inkJiao)

            Text("已开启后台更新推送，后续发布新版本时将自动提醒你一键升级。")
                .font(FuJianTypography.bodyFont(11.8, mode: fontMode))
                .foregroundStyle(palette.inkDan)
                .multilineTextAlignment(.center)
            Spacer()

            HStack {
                Button {
                    NSWorkspace.shared.open(UpdateManager.releasesPageURL)
                } label: {
                    Text("查看 GitHub 历史版本 ↗")
                        .font(FuJianTypography.bodyFont(11.2, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Spacer()
                secondaryCloseButton(label: "知道了")
            }
        }
    }

    private func manualReplaceView(info: ReleaseUpdateInfo, stagedAppURL: URL) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "folder.badge.gearshape")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(palette.sealRed)
            Text("新版本 \(info.tag) 已下载并完成 SHA-256 校验")
                .font(FuJianTypography.titleFont(14.8, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.inkJiao)
            Text("当前应用所在目录受写保护，已在访达中为你定位最新「浮笺.app」，将其拖入「应用程序（Applications）」覆盖即可。")
                .font(FuJianTypography.bodyFont(11.6, mode: fontMode))
                .foregroundStyle(palette.inkDan)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
            Spacer()
            HStack {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([stagedAppURL])
                } label: {
                    Text("在访达中显示 ↗")
                        .font(FuJianTypography.bodyFont(11.5, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.sealRed)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Spacer()
                secondaryCloseButton(label: "关闭")
            }
        }
    }

    private func errorStateView(message: String, fallbackURL: URL?) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(palette.sealRed)
            Text("在线更新暂不可用")
                .font(FuJianTypography.titleFont(15.0, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.inkJiao)
            Text(message)
                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkDan)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 10)
            Spacer()
            HStack(spacing: 10) {
                if let fallbackURL {
                    Button {
                        NSWorkspace.shared.open(fallbackURL)
                    } label: {
                        Text("前往 GitHub Releases 手动下载 ↗")
                            .font(FuJianTypography.bodyFont(11.4, mode: fontMode, weight: .semibold))
                            .foregroundStyle(palette.sealRed)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
                Spacer()
                Button {
                    updateManager.checkForUpdates(userInitiated: true)
                } label: {
                    Text("重试")
                        .font(FuJianTypography.bodyFont(11.5, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.inkJiao)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(palette.seamBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                        )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                secondaryCloseButton(label: "关闭")
            }
        }
    }

    private func secondaryCloseButton(label: String) -> some View {
        let btnCorner: CGFloat = palette.isKawaii ? 9 : 6
        return Button(action: handleCloseTap) {
            Text(label)
                .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .semibold))
                .foregroundStyle(palette.pillActiveText)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: btnCorner, style: .continuous)
                        .fill(palette.pillActiveBg)
                )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    private func handleCloseTap() {
        onDismiss()
    }

    // MARK: - Clean Release Note Row Formatter

    private struct ReleaseRow: Identifiable {
        enum Kind {
            case sectionHeader(String)
            case bullet(indent: Int, text: String)
            case paragraph(String)
        }
        let id: Int
        let kind: Kind
    }

    private func parsedNoteRows(from notes: String) -> [ReleaseRow] {
        var rows: [ReleaseRow] = []
        let lines = notes.components(separatedBy: "\n")
        for (idx, raw) in lines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty else { continue }
            if trimmed.hasPrefix("#") {
                let text = trimmed.drop(while: { $0 == "#" || $0 == " " })
                let clean = NoteText.cleanInline(String(text))
                if !clean.isEmpty {
                    rows.append(ReleaseRow(id: idx, kind: .sectionHeader(clean)))
                }
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                let leadingSpaces = raw.prefix(while: { $0 == " " }).count
                let indent = leadingSpaces >= 2 ? 1 : 0
                let body = String(trimmed.dropFirst(2))
                rows.append(ReleaseRow(id: idx, kind: .bullet(indent: indent, text: body)))
            } else {
                rows.append(ReleaseRow(id: idx, kind: .paragraph(trimmed)))
            }
        }
        return rows
    }

    @ViewBuilder
    private func releaseNoteRowView(_ row: ReleaseRow) -> some View {
        switch row.kind {
        case .sectionHeader(let title):
            Text(title)
                .font(FuJianTypography.titleFont(12.2, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.sealRed)
                .padding(.top, 2)

        case .bullet(let indent, let raw):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Circle()
                    .fill(indent == 0 ? palette.sealRed : palette.inkDan.opacity(0.7))
                    .frame(width: indent == 0 ? 4.8 : 3.8, height: indent == 0 ? 4.8 : 3.8)
                    .offset(y: -2)
                inlineReleaseText(raw)
                    .font(FuJianTypography.bodyFont(indent == 0 ? 11.6 : 11.1, mode: fontMode))
                    .foregroundStyle(indent == 0 ? palette.inkJiao : palette.inkNong)
                    .lineSpacing(2.5)
            }
            .padding(.leading, CGFloat(indent) * 12)

        case .paragraph(let raw):
            inlineReleaseText(raw)
                .font(FuJianTypography.bodyFont(11.5, mode: fontMode))
                .foregroundStyle(palette.inkNong)
                .lineSpacing(2.5)
        }
    }

    private func inlineReleaseText(_ raw: String) -> Text {
        if let attr = try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attr)
        }
        return Text(NoteText.cleanInline(raw))
    }
}
