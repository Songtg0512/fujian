import AppKit
import Combine
import CryptoKit
import Foundation
import FuJianCore
import UserNotifications

struct ReleaseUpdateInfo: Equatable, Sendable {
    let currentVersion: String
    let latestVersion: SemanticVersion
    let title: String
    let releaseNotes: String
    let releasePageURL: URL
    let zipAsset: GitHubReleaseManifest.Asset?
    let dmgAsset: GitHubReleaseManifest.Asset?
    let checksumAsset: GitHubReleaseManifest.Asset?
    let publishedAt: String?

    var tag: String { latestVersion.normalizedTag }
    var displayVersion: String { latestVersion.displayVersion }
}

/// Zero-dependency GitHub Releases update monitor, SHA-256 verifier, and atomic self-updater for `浮笺.app`.
@MainActor
final class UpdateManager: NSObject, ObservableObject {
    enum Phase: Equatable {
        case idle
        case checking
        case upToDate(version: String, checkedAt: Date)
        case updateAvailable(ReleaseUpdateInfo)
        case downloading(info: ReleaseUpdateInfo, progress: Double, receivedMB: Double, totalMB: Double)
        case verifying(ReleaseUpdateInfo)
        case installing(ReleaseUpdateInfo)
        case manualReplaceReady(info: ReleaseUpdateInfo, stagedAppURL: URL)
        case error(message: String, fallbackURL: URL?)
    }

    private enum CacheKeys {
        static let etag = "FuJian.update.etag.v1"
        static let cachedManifest = "FuJian.update.cachedManifest.v1"
        static let lastCheckTime = "FuJian.update.lastCheckTime.v1"
    }

    static let latestReleaseEndpoint = URL(string: "https://api.github.com/repos/Songtg0512/fujian/releases/latest")!
    static let releasesPageURL = URL(string: "https://github.com/Songtg0512/fujian/releases/latest")!
    private static let checkIntervalSeconds: TimeInterval = 4 * 3600

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var availableUpdate: ReleaseUpdateInfo?

    var onPushUpdateDiscovered: ((ReleaseUpdateInfo) -> Void)?
    var onManualCheckResult: ((Phase) -> Void)?
    var onPrepareForQuit: (() -> Void)?

    private let defaults: UserDefaults
    private weak var preferences: AppPreferences?
    private var periodicTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var activeCheckTask: Task<Void, Never>?
    private var activeDownloadSession: URLSession?
    private var activeDownloadTask: URLSessionDownloadTask?
    private var announcedTagInSession: String?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
    }

    var currentVersionString: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.4.0"
    }

    var currentSemanticVersion: SemanticVersion {
        SemanticVersion(parsing: currentVersionString) ?? SemanticVersion(parsing: "1.4.0")!
    }

    var hasUpdateBadge: Bool {
        availableUpdate != nil
    }

    // MARK: - Background Push Monitoring

    func startMonitoring(preferences: AppPreferences) {
        self.preferences = preferences
        let env = ProcessInfo.processInfo.environment
        let isAutomatedRun = env["FUJIAN_DEMO"] == "1"
            || env["FUJIAN_HOLD"] == "1"
            || env["FUJIAN_SETTINGS"] == "1"
            || env["FUJIAN_EDITOR"] == "1"
            || env["FUJIAN_DISABLE_UPDATE_CHECK"] == "1"
        guard !isAutomatedRun else { return }

        // Initial non-blocking check 6s after launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) { [weak self] in
            guard let self, self.preferences?.autoCheckUpdates == true else { return }
            self.checkForUpdates(userInitiated: false)
        }

        // Periodic background polling every 4 hours
        periodicTimer?.invalidate()
        periodicTimer = Timer.scheduledTimer(withTimeInterval: Self.checkIntervalSeconds, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.preferences?.autoCheckUpdates == true else { return }
                self.checkForUpdates(userInitiated: false)
            }
        }

        // Check after macOS wake if >= 4 hours since last check
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.preferences?.autoCheckUpdates == true else { return }
                let last = self.defaults.double(forKey: CacheKeys.lastCheckTime)
                if Date().timeIntervalSince1970 - last >= Self.checkIntervalSeconds {
                    self.checkForUpdates(userInitiated: false)
                }
            }
        }

        preferences.$autoCheckUpdates
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                if enabled {
                    self?.checkForUpdates(userInitiated: false)
                }
            }
            .store(in: &cancellables)
    }

    func shutdown() {
        periodicTimer?.invalidate()
        periodicTimer = nil
        activeCheckTask?.cancel()
        activeCheckTask = nil
        cancelDownload()
    }

    // MARK: - Check for Updates

    func checkForUpdates(userInitiated: Bool) {
        switch phase {
        case .downloading, .verifying, .installing:
            if userInitiated, let info = availableUpdate {
                onPushUpdateDiscovered?(info)
            }
            return
        default:
            break
        }

        activeCheckTask?.cancel()
        phase = .checking

        let currentSemVer = currentSemanticVersion
        let currentDisplay = currentVersionString
        let cachedETag = userInitiated ? nil : defaults.string(forKey: CacheKeys.etag)
        let cachedManifestData = defaults.data(forKey: CacheKeys.cachedManifest)

        activeCheckTask = Task { [weak self] in
            guard let self else { return }
            do {
                var request = URLRequest(url: Self.latestReleaseEndpoint)
                request.timeoutInterval = 15
                request.cachePolicy = userInitiated ? .reloadIgnoringLocalCacheData : .useProtocolCachePolicy
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
                request.setValue("FuJian-macOS/\(currentDisplay)", forHTTPHeaderField: "User-Agent")
                if let cachedETag, !cachedETag.isEmpty {
                    request.setValue(cachedETag, forHTTPHeaderField: "If-None-Match")
                }

                let (data, response) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled else { return }
                guard let http = response as? HTTPURLResponse else {
                    throw URLError(.badServerResponse)
                }

                let manifest: GitHubReleaseManifest
                if http.statusCode == 304,
                   let cachedManifestData,
                   let decoded = try? JSONDecoder().decode(GitHubReleaseManifest.self, from: cachedManifestData) {
                    manifest = decoded
                } else if (200...299).contains(http.statusCode) {
                    manifest = try JSONDecoder().decode(GitHubReleaseManifest.self, from: data)
                    if let newETag = http.value(forHTTPHeaderField: "ETag") {
                        self.defaults.set(newETag, forKey: CacheKeys.etag)
                    }
                    self.defaults.set(data, forKey: CacheKeys.cachedManifest)
                } else {
                    throw NSError(
                        domain: "FuJianUpdate",
                        code: http.statusCode,
                        userInfo: [NSLocalizedDescriptionKey: "连接更新服务返回 HTTP \(http.statusCode)"]
                    )
                }

                self.defaults.set(Date().timeIntervalSince1970, forKey: CacheKeys.lastCheckTime)
                self.evaluateManifest(
                    manifest,
                    currentVersion: currentSemVer,
                    currentDisplay: currentDisplay,
                    userInitiated: userInitiated
                )
            } catch {
                guard !Task.isCancelled else { return }
                if userInitiated {
                    let errPhase = Phase.error(
                        message: "检查更新失败：\(error.localizedDescription)",
                        fallbackURL: Self.releasesPageURL
                    )
                    self.phase = errPhase
                    self.onManualCheckResult?(errPhase)
                } else {
                    // Silent background check failure: stay quiet and never bother offline users
                    if let existing = self.availableUpdate {
                        self.phase = .updateAvailable(existing)
                    } else {
                        self.phase = .idle
                    }
                }
            }
        }
    }

    private func evaluateManifest(
        _ manifest: GitHubReleaseManifest,
        currentVersion: SemanticVersion,
        currentDisplay: String,
        userInitiated: Bool
    ) {
        guard !manifest.draft,
              !manifest.prerelease,
              let remoteVersion = manifest.semanticVersion else {
            let upToDate = Phase.upToDate(version: currentDisplay, checkedAt: Date())
            phase = upToDate
            if userInitiated { onManualCheckResult?(upToDate) }
            return
        }

        guard remoteVersion > currentVersion else {
            availableUpdate = nil
            let upToDate = Phase.upToDate(version: currentDisplay, checkedAt: Date())
            phase = upToDate
            if userInitiated { onManualCheckResult?(upToDate) }
            return
        }

        let info = ReleaseUpdateInfo(
            currentVersion: currentDisplay,
            latestVersion: remoteVersion,
            title: (manifest.name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? "浮笺 FuJian \(remoteVersion.normalizedTag)",
            releaseNotes: manifest.cleanReleaseNotes,
            releasePageURL: manifest.htmlURL,
            zipAsset: manifest.preferredZipAsset,
            dmgAsset: manifest.preferredDmgAsset,
            checksumAsset: manifest.checksumAsset,
            publishedAt: manifest.publishedAt
        )

        availableUpdate = info
        phase = .updateAvailable(info)

        if userInitiated {
            onPushUpdateDiscovered?(info)
            onManualCheckResult?(phase)
            return
        }

        let skipped = preferences?.skippedUpdateVersion ?? ""
        guard skipped != info.tag, announcedTagInSession != info.tag else {
            return
        }

        announcedTagInSession = info.tag
        postSystemUpdateNotification(for: info)
        onPushUpdateDiscovered?(info)
    }

    func skipVersion(_ info: ReleaseUpdateInfo) {
        preferences?.skippedUpdateVersion = info.tag
    }

    /// Triggers an interactive UI preview of the update notification card using a synthetic release payload.
    func makePreviewUpdateInfo() -> ReleaseUpdateInfo {
        let nextMinor = (currentSemanticVersion.components.dropFirst().first ?? 3) + 1
        let major = currentSemanticVersion.components.first ?? 1
        let nextVer = SemanticVersion(parsing: "v\(major).\(nextMinor).0")!
        return ReleaseUpdateInfo(
            currentVersion: currentVersionString,
            latestVersion: nextVer,
            title: "浮笺 FuJian \(nextVer.normalizedTag) — 体验与性能优化更新",
            releaseNotes: """
            ### 核心更新内容
            - **所见即所得 Markdown 富文本**：粘贴或输入 Markdown 自动转为排版视图，隐藏裸语法符，支持 `⌘V` 直接贴图；
            - **新手引导一步直达**：支持在同一窗口内点击「下一步」连续完成引导，快捷面板支持点击即时真机试览；
            - **全主题联动与自动更新**：新增卡通动漫专属分类体系与一键自动校验升级能力。
            """,
            releasePageURL: Self.releasesPageURL,
            zipAsset: nil,
            dmgAsset: nil,
            checksumAsset: nil,
            publishedAt: nil
        )
    }

    // MARK: - 1-Click Download, SHA-256 Verify & Self-Install

    func downloadAndInstall(_ info: ReleaseUpdateInfo) {
        guard let zipAsset = info.zipAsset else {
            NSWorkspace.shared.open(info.dmgAsset?.browserDownloadURL ?? info.releasePageURL)
            return
        }

        cancelDownload()
        let stageRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("fujian-update-\(UUID().uuidString.lowercased())", isDirectory: true)
        try? FileManager.default.createDirectory(at: stageRoot, withIntermediateDirectories: true)
        let stagedZipURL = stageRoot.appendingPathComponent(zipAsset.name)

        let totalMB = max(0.1, Double(zipAsset.size) / (1024.0 * 1024.0))
        phase = .downloading(info: info, progress: 0.01, receivedMB: 0, totalMB: totalMB)

        let bridge = DownloadDelegateBridge(
            stagedDestinationURL: stagedZipURL,
            onProgress: { [weak self] written, expected in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let denom = expected > 0 ? Double(expected) : Double(max(zipAsset.size, 1))
                    let pct = min(0.99, max(0.01, Double(written) / denom))
                    let recMB = Double(written) / (1024.0 * 1024.0)
                    let totMB = denom / (1024.0 * 1024.0)
                    self.phase = .downloading(info: info, progress: pct, receivedMB: recMB, totalMB: totMB)
                }
            },
            onFinished: { [weak self] result in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.cleanupDownloadSession()
                    switch result {
                    case .success(let savedZipURL):
                        await self.verifyExtractAndInstall(
                            info: info,
                            zipAssetName: zipAsset.name,
                            savedZipURL: savedZipURL,
                            stageRoot: stageRoot
                        )
                    case .failure(let err):
                        try? FileManager.default.removeItem(at: stageRoot)
                        if (err as? URLError)?.code == .cancelled {
                            self.phase = .updateAvailable(info)
                        } else {
                            self.phase = .error(
                                message: "下载更新包失败：\(err.localizedDescription)",
                                fallbackURL: info.releasePageURL
                            )
                        }
                    }
                }
            }
        )

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 300
        let session = URLSession(configuration: config, delegate: bridge, delegateQueue: nil)
        var req = URLRequest(url: zipAsset.browserDownloadURL)
        req.setValue("FuJian-macOS/\(currentVersionString)", forHTTPHeaderField: "User-Agent")
        let task = session.downloadTask(with: req)
        activeDownloadSession = session
        activeDownloadTask = task
        task.resume()
    }

    func cancelDownload() {
        activeDownloadTask?.cancel()
        cleanupDownloadSession()
        if let info = availableUpdate {
            if case .downloading = phase {
                phase = .updateAvailable(info)
            }
        }
    }

    private func cleanupDownloadSession() {
        activeDownloadTask = nil
        activeDownloadSession?.invalidateAndCancel()
        activeDownloadSession = nil
    }

    private func verifyExtractAndInstall(
        info: ReleaseUpdateInfo,
        zipAssetName: String,
        savedZipURL: URL,
        stageRoot: URL
    ) async {
        phase = .verifying(info)

        do {
            // 1. Optional SHA-256 verification against published SHA256SUMS.txt
            if let checksumAsset = info.checksumAsset {
                var sumReq = URLRequest(url: checksumAsset.browserDownloadURL)
                sumReq.timeoutInterval = 15
                let (sumData, sumResp) = try await URLSession.shared.data(for: sumReq)
                if let http = sumResp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                   let sumText = String(data: sumData, encoding: .utf8),
                   let expectedHash = GitHubReleaseManifest.parseSHA256Checksum(from: sumText, forAssetName: zipAssetName) {
                    let zipData = try Data(contentsOf: savedZipURL, options: .mappedIfSafe)
                    let actualHash = SHA256.hash(data: zipData).map { String(format: "%02x", $0) }.joined()
                    guard actualHash.lowercased() == expectedHash.lowercased() else {
                        throw NSError(
                            domain: "FuJianUpdate",
                            code: -10,
                            userInfo: [NSLocalizedDescriptionKey: "安装包 SHA-256 校验未通过，已安全中止替换"]
                        )
                    }
                }
            }

            // 2. Extract `.zip` bundle using `/usr/bin/ditto` and remove quarantine xattr
            let extractDir = stageRoot.appendingPathComponent("extracted", isDirectory: true)
            let stagedAppURL = try await Task.detached(priority: .userInitiated) { () throws -> URL in
                try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)

                let ditto = Process()
                ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
                ditto.arguments = ["-x", "-k", savedZipURL.path, extractDir.path]
                try ditto.run()
                ditto.waitUntilExit()
                guard ditto.terminationStatus == 0 else {
                    throw NSError(
                        domain: "FuJianUpdate",
                        code: Int(ditto.terminationStatus),
                        userInfo: [NSLocalizedDescriptionKey: "解压更新包失败（ditto 状态码 \(ditto.terminationStatus)）"]
                    )
                }

                let directCandidate = extractDir.appendingPathComponent("浮笺.app", isDirectory: true)
                let appURL: URL
                if FileManager.default.fileExists(atPath: directCandidate.path) {
                    appURL = directCandidate
                } else {
                    let contents = try FileManager.default.contentsOfDirectory(at: extractDir, includingPropertiesForKeys: nil)
                    guard let found = contents.first(where: { $0.pathExtension == "app" }) else {
                        throw NSError(
                            domain: "FuJianUpdate",
                            code: -11,
                            userInfo: [NSLocalizedDescriptionKey: "更新包内未找到 浮笺.app"]
                        )
                    }
                    appURL = found
                }

                // Strip com.apple.quarantine so open-source ad-hoc bundle launches seamlessly
                let xattr = Process()
                xattr.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
                xattr.arguments = ["-cr", appURL.path]
                try? xattr.run()
                xattr.waitUntilExit()

                let execPath = appURL.appendingPathComponent("Contents/MacOS/FuJian").path
                guard FileManager.default.isExecutableFile(atPath: execPath),
                      Bundle(url: appURL)?.bundleIdentifier == "com.songtg.fujian" else {
                    throw NSError(
                        domain: "FuJianUpdate",
                        code: -12,
                        userInfo: [NSLocalizedDescriptionKey: "更新包签名或 Bundle ID 校验未通过"]
                    )
                }
                return appURL
            }.value

            // 3. Atomic swap & automatic relaunch if target `.app` location is writable
            let targetBundleURL = Bundle.main.bundleURL
            let parentDir = targetBundleURL.deletingLastPathComponent()
            let canReplaceInPlace = targetBundleURL.pathExtension == "app"
                && FileManager.default.isWritableFile(atPath: parentDir.path)

            guard canReplaceInPlace else {
                phase = .manualReplaceReady(info: info, stagedAppURL: stagedAppURL)
                NSWorkspace.shared.activateFileViewerSelecting([stagedAppURL])
                return
            }

            phase = .installing(info)
            onPrepareForQuit?()
            try launchDetachedAtomicSwapAndRelaunch(
                stagedAppURL: stagedAppURL,
                targetBundleURL: targetBundleURL,
                stageRoot: stageRoot
            )
            NSApp.terminate(nil)
        } catch {
            try? FileManager.default.removeItem(at: stageRoot)
            phase = .error(
                message: error.localizedDescription,
                fallbackURL: info.releasePageURL
            )
        }
    }

    private func launchDetachedAtomicSwapAndRelaunch(
        stagedAppURL: URL,
        targetBundleURL: URL,
        stageRoot: URL
    ) throws {
        let currentPID = ProcessInfo.processInfo.processIdentifier
        let script = """
        PID="$1"
        SRC="$2"
        DST="$3"
        STAGE="$4"
        BAK="${DST}.prev-update-bak"
        i=0
        while kill -0 "$PID" 2>/dev/null && [ "$i" -lt 60 ]; do
          sleep 0.2
          i=$((i + 1))
        done
        rm -rf "$BAK"
        if [ -d "$DST" ]; then
          mv "$DST" "$BAK" || exit 1
        fi
        if /usr/bin/ditto "$SRC" "$DST"; then
          /usr/bin/xattr -cr "$DST" 2>/dev/null || true
          rm -rf "$BAK" "$STAGE"
          /usr/bin/open "$DST"
        else
          if [ -d "$BAK" ] && [ ! -d "$DST" ]; then
            mv "$BAK" "$DST"
          fi
          /usr/bin/open "$DST"
        fi
        """

        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        helper.arguments = [
            "-c",
            script,
            "fujian-self-updater",
            "\(currentPID)",
            stagedAppURL.path,
            targetBundleURL.path,
            stageRoot.path
        ]
        helper.standardInput = FileHandle.nullDevice
        helper.standardOutput = FileHandle.nullDevice
        helper.standardError = FileHandle.nullDevice
        try helper.run()
    }

    // MARK: - macOS System Notification Banner

    private func postSystemUpdateNotification(for info: ReleaseUpdateInfo) {
        guard Bundle.main.bundleURL.pathExtension == "app",
              Bundle.main.bundleIdentifier != nil else { return }

        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }

        let content = UNMutableNotificationContent()
        content.title = "浮笺发现新版本 \(info.tag)"
        content.subtitle = "当前 v\(info.currentVersion) → 最新 v\(info.displayVersion)"
        content.body = "点击查看更新内容并一键升级重启。"
        content.userInfo = ["updateTag": info.tag]

        let req = UNNotificationRequest(
            identifier: "fujian.update.\(info.tag)",
            content: content,
            trigger: nil
        )
        center.add(req, withCompletionHandler: nil)
    }
}

// MARK: - URLSessionDownloadDelegate Bridge

private final class DownloadDelegateBridge: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let stagedDestinationURL: URL
    private let onProgress: @Sendable (Int64, Int64) -> Void
    private let onFinished: @Sendable (Result<URL, Error>) -> Void
    private var didComplete = false

    init(
        stagedDestinationURL: URL,
        onProgress: @escaping @Sendable (Int64, Int64) -> Void,
        onFinished: @escaping @Sendable (Result<URL, Error>) -> Void
    ) {
        self.stagedDestinationURL = stagedDestinationURL
        self.onProgress = onProgress
        self.onFinished = onFinished
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        onProgress(totalBytesWritten, totalBytesExpectedToWrite)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard !didComplete else { return }
        do {
            if let http = downloadTask.response as? HTTPURLResponse,
               !(200...299).contains(http.statusCode) {
                throw NSError(
                    domain: "FuJianUpdate",
                    code: http.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "下载返回 HTTP \(http.statusCode)"]
                )
            }
            try? FileManager.default.removeItem(at: stagedDestinationURL)
            try FileManager.default.moveItem(at: location, to: stagedDestinationURL)
            didComplete = true
            onFinished(.success(stagedDestinationURL))
        } catch {
            didComplete = true
            onFinished(.failure(error))
        }
    }

    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        didCompleteWithError error: Error?
    ) {
        guard !didComplete, let error else { return }
        didComplete = true
        onFinished(.failure(error))
    }
}
