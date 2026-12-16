import AppKit
import Combine
import FuJianCore
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private(set) var preferences: AppPreferences!
    private(set) var store: NoteStore!
    private(set) var controller: EdgeController!
    private var statusItem: NSStatusItem!
    private var newNoteHotKey: GlobalHotKey?
    private var toggleBoardHotKey: GlobalHotKey?
    private var launchAtLoginItem: NSMenuItem?
    private var themeMenu: NSMenu?
    private var seamModeMenu: NSMenu?
    private var edgeSideMenu: NSMenu?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.mainMenu = buildMainMenu()

        let environment = ProcessInfo.processInfo.environment
        let noteFile = environment["FUJIAN_DATA_FILE"].map { URL(fileURLWithPath: $0) }

        preferences = AppPreferences()
        store = NoteStore(fileURL: noteFile)
        controller = EdgeController(store: store, preferences: preferences)
        controller.onShowSkillPrompt = { [weak self] in
            self?.showSkillInfo()
        }

        setupStatusItem()
        bindHotKeys()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.shutdown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func bindHotKeys() {
        preferences.$newNoteHotKey
            .receive(on: RunLoop.main)
            .sink { [weak self] binding in
                guard let self else { return }
                self.newNoteHotKey = nil
                self.newNoteHotKey = GlobalHotKey(id: 1, binding: binding) { [weak self] in
                    self?.controller?.createNote()
                }
            }
            .store(in: &cancellables)

        preferences.$toggleBoardHotKey
            .receive(on: RunLoop.main)
            .sink { [weak self] binding in
                guard let self else { return }
                self.toggleBoardHotKey = nil
                self.toggleBoardHotKey = GlobalHotKey(id: 2, binding: binding) { [weak self] in
                    self?.controller?.toggleAllNotes()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Status Bar Menu

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: 25)
        if let button = statusItem.button {
            button.image = MenuBarIcon.make()
            button.imagePosition = .imageOnly
            button.toolTip = "浮笺 FuJian"
            button.setAccessibilityLabel("浮笺")
        }
        statusItem.menu = buildStatusMenu()
    }

    func buildStatusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let newItem = NSMenuItem(title: "研墨题新笺", action: #selector(newNote), keyEquivalent: " ")
        newItem.keyEquivalentModifierMask = [.command, .shift]
        newItem.target = self
        menu.addItem(newItem)

        let allItem = NSMenuItem(title: "展卷 / 收卷", action: #selector(toggleAllNotes), keyEquivalent: " ")
        allItem.keyEquivalentModifierMask = [.control, .option]
        allItem.target = self
        menu.addItem(allItem)

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "规制与画境"))

        let settingsItem = NSMenuItem(title: "偏好规制…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let themeItem = NSMenuItem(title: "山水画境", action: nil, keyEquivalent: "")
        let tMenu = makeChoiceMenu(
            title: "山水画境",
            choices: ShanshuiThemeMode.allCases.map { ($0.title, $0.rawValue) },
            action: #selector(selectThemeMode(_:))
        )
        themeMenu = tMenu
        themeItem.submenu = tMenu
        menu.addItem(themeItem)

        let seamItem = NSMenuItem(title: "贴边形态", action: nil, keyEquivalent: "")
        let sMenu = makeChoiceMenu(
            title: "贴边形态",
            choices: SeamDisplayMode.allCases.map { ($0.title, $0.rawValue) },
            action: #selector(selectSeamMode(_:))
        )
        seamModeMenu = sMenu
        seamItem.submenu = sMenu
        menu.addItem(seamItem)

        let sideItem = NSMenuItem(title: "贴靠边缘", action: nil, keyEquivalent: "")
        let eMenu = makeChoiceMenu(
            title: "贴靠边缘",
            choices: EdgeSide.allCases.map { ($0.displayName, $0.rawValue) },
            action: #selector(selectEdgeSide(_:))
        )
        edgeSideMenu = eMenu
        sideItem.submenu = eMenu
        menu.addItem(sideItem)

        let skillItem = NSMenuItem(title: "安装 Agent Skill…", action: #selector(showSkillInfo), keyEquivalent: "")
        skillItem.target = self
        menu.addItem(skillItem)

        let revealItem = NSMenuItem(title: "打开数据卷宗目录", action: #selector(revealNotes), keyEquivalent: "")
        revealItem.target = self
        menu.addItem(revealItem)

        let resetItem = NSMenuItem(title: "重置贴边位置", action: #selector(resetPosition), keyEquivalent: "")
        resetItem.target = self
        menu.addItem(resetItem)

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: "启动"))

        let loginItem = NSMenuItem(title: "登录时启动浮笺", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        launchAtLoginItem = loginItem
        menu.addItem(loginItem)

        let loginSettings = NSMenuItem(title: "管理系统登录项…", action: #selector(openLoginSettings), keyEquivalent: "")
        loginSettings.target = self
        menu.addItem(loginSettings)

        menu.addItem(.separator())

        let aboutItem = NSMenuItem(title: "关于浮笺", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: "退出浮笺", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menuWillOpen(menu)
        return menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        let prefs = preferences ?? AppPreferences()
        updateStartupMenu(status: LaunchAtLogin.status)
        syncChoiceMenu(themeMenu, selected: prefs.themeMode.rawValue)
        syncChoiceMenu(seamModeMenu, selected: prefs.seamDisplayMode.rawValue)
        syncChoiceMenu(edgeSideMenu, selected: prefs.anchor.edge.rawValue)
    }

    private func makeChoiceMenu(
        title: String,
        choices: [(title: String, rawValue: String)],
        action: Selector
    ) -> NSMenu {
        let menu = NSMenu(title: title)
        menu.delegate = self
        for choice in choices {
            let item = NSMenuItem(title: choice.title, action: action, keyEquivalent: "")
            item.representedObject = choice.rawValue
            item.target = self
            menu.addItem(item)
        }
        return menu
    }

    private func syncChoiceMenu(_ menu: NSMenu?, selected: String) {
        for item in menu?.items ?? [] {
            item.state = (item.representedObject as? String == selected) ? .on : .off
        }
    }

    private func buildMainMenu() -> NSMenu {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "浮笺")
        let about = NSMenuItem(title: "关于浮笺", action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        appMenu.addItem(about)
        appMenu.addItem(.separator())

        let settings = NSMenuItem(title: "偏好规制…", action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        appMenu.addItem(settings)
        appMenu.addItem(.separator())

        let newItem = NSMenuItem(title: "研墨题新笺", action: #selector(newNote), keyEquivalent: "n")
        newItem.target = self
        appMenu.addItem(newItem)

        let quitItem = NSMenuItem(title: "退出浮笺", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        appMenu.addItem(quitItem)
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "编辑")
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "拷贝", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        return mainMenu
    }

    // MARK: - Actions

    @objc private func newNote() { controller?.createNote() }
    @objc private func toggleAllNotes() { controller?.toggleAllNotes() }
    @objc private func openSettings() { controller?.openSettings() }
    @objc private func revealNotes() { controller?.revealNotesFile() }
    @objc private func resetPosition() { controller?.resetPosition() }
    @objc private func openLoginSettings() { LaunchAtLogin.openSettings() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func selectThemeMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = ShanshuiThemeMode(rawValue: raw) else { return }
        preferences?.themeMode = mode
    }

    @objc private func selectSeamMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = SeamDisplayMode(rawValue: raw) else { return }
        preferences?.seamDisplayMode = mode
    }

    @objc private func selectEdgeSide(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let side = EdgeSide(rawValue: raw) else { return }
        preferences?.setEdgeSide(side)
    }

    func makeSkillAlert(configuration: SkillConfiguration = .bundled) -> NSAlert {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "让 Agent 使用浮笺 (FuJian)"
        alert.informativeText = """
        复制下方 Prompt 发送给你的本地 Agent，即可自动配置浮笺本地 Skill。

        当前应用位置：
        \(configuration.appURL.path)

        移动或重命名 App 后请重新复制 Prompt。所有便笺数据仅在本机读写。
        \(configuration.isAvailable ? "" : "\n应用包内未找到 fujian-cli 或 SKILL.md，请通过 build-app.sh 构建完整应用包。")
        """
        alert.addButton(withTitle: "复制 Prompt").isEnabled = configuration.isAvailable
        alert.addButton(withTitle: "关闭").keyEquivalent = "\u{1b}"
        return alert
    }

    @objc func showSkillInfo() {
        NSApp.activate(ignoringOtherApps: true)
        let configuration = SkillConfiguration.bundled
        guard makeSkillAlert(configuration: configuration).runModal() == .alertFirstButtonReturn else { return }
        if let prompt = try? configuration.installationPrompt() {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(prompt, forType: .string)
        }
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            try LaunchAtLogin.setEnabled(!LaunchAtLogin.isRegistered)
            if LaunchAtLogin.requiresApproval {
                let alert = NSAlert()
                alert.messageText = "尚需在系统设置中批准"
                alert.informativeText = "请前往「系统设置 › 通用 › 登录项与扩展」允许「浮笺」在登录时启动。"
                alert.addButton(withTitle: "打开系统设置")
                alert.addButton(withTitle: "稍后")
                NSApp.activate(ignoringOtherApps: true)
                if alert.runModal() == .alertFirstButtonReturn {
                    LaunchAtLogin.openSettings()
                }
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法更改登录启动项"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "好")
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    func updateStartupMenu(status: SMAppService.Status) {
        switch status {
        case .enabled:
            launchAtLoginItem?.title = "登录时启动浮笺"
            launchAtLoginItem?.state = .on
        case .requiresApproval:
            launchAtLoginItem?.title = "登录时启动浮笺（待系统批准）"
            launchAtLoginItem?.state = .mixed
        default:
            launchAtLoginItem?.title = "登录时启动浮笺"
            launchAtLoginItem?.state = .off
        }
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        let credits = NSAttributedString(
            string: "浮生半日，一笺山水。\n藏于屏侧，触之即展。",
            attributes: [
                .font: NSFont.systemFont(ofSize: 11.5),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "浮笺",
            .applicationVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0",
            .version: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1",
            .credits: credits,
            .applicationIcon: NSImage(named: NSImage.applicationIconName) ?? MenuBarIcon.make()
        ])
    }
}
