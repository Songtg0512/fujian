import AppKit
import Combine
import FuJianCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var preferences: AppPreferences!
    private(set) var store: NoteStore!
    private(set) var controller: EdgeController!
    private var statusItem: NSStatusItem!
    private let statusPopover = StatusPopoverController()
    private var newNoteHotKey: GlobalHotKey?
    private var toggleBoardHotKey: GlobalHotKey?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        if let appIconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let freshIcon = NSImage(contentsOf: appIconURL) {
            NSApp.applicationIconImage = freshIcon
        }
        NSApp.mainMenu = buildMainMenu()

        let environment = ProcessInfo.processInfo.environment
        let noteFile = environment["FUJIAN_DATA_FILE"].map { URL(fileURLWithPath: $0) }

        preferences = AppPreferences()
        store = NoteStore(fileURL: noteFile)
        controller = EdgeController(store: store, preferences: preferences)

        setupStatusItem()
        bindHotKeys()
    }

    func applicationWillTerminate(_ notification: Notification) {
        statusPopover.close(animated: false)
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
                    self?.statusPopover.close(animated: false)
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
                    self?.statusPopover.close(animated: false)
                    self?.controller?.toggleAllNotes()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Custom Shanshui Status Bar Item & Popover

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: 26)
        if let button = statusItem.button {
            button.image = MenuBarIcon.make(
                style: preferences.visualStyle,
                animeMode: preferences.animeThemeMode
            )
            button.imagePosition = .imageOnly
            button.toolTip = "浮笺 · 点击展开快捷面板"
            button.setAccessibilityLabel("浮笺")
            button.target = self
            button.action = #selector(toggleStatusPopover(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        Publishers.CombineLatest(preferences.$visualStyle, preferences.$animeThemeMode)
            .receive(on: RunLoop.main)
            .sink { [weak self] style, animeMode in
                self?.statusItem?.button?.image = MenuBarIcon.make(style: style, animeMode: animeMode)
            }
            .store(in: &cancellables)
    }

    @objc private func toggleStatusPopover(_ sender: Any?) {
        guard let button = statusItem?.button,
              let store,
              let preferences,
              let controller else { return }

        statusPopover.toggle(
            relativeTo: button,
            store: store,
            preferences: preferences,
            seamState: controller.seamState,
            onNewNote: { [weak self] in self?.newNote() },
            onToggleBoard: { [weak self] in self?.toggleAllNotes() },
            onOpenSettings: { [weak self] in self?.openSettings() },
            onRevealStorage: { [weak self] in self?.revealNotes() },
            onResetPosition: { [weak self] in self?.resetPosition() },
            onShowAbout: { [weak self] in self?.showAbout() },
            onQuit: { [weak self] in self?.quit() }
        )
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
    @objc private func quit() { NSApp.terminate(nil) }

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
