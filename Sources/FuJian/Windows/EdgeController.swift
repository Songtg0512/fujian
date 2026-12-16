import AppKit
import Combine
import FuJianCore
import SwiftUI

@MainActor
final class EdgeController: NSObject {
    let store: NoteStore
    let preferences: AppPreferences
    let seamState = SeamState()
    let editor = NoteEditorController()
    let settings = SettingsWindowController()
    let boardViewState = BoardViewState()
    var onShowSkillPrompt: () -> Void = {}

    private var currentScreen: NSScreen
    private var seamPanel: NSPanel!
    private var seamHost: NSHostingView<SeamView>!

    private var boardPanel: NSPanel?
    private var boardHost: NSHostingView<AnyView>?
    private var boardVisible = false
    private var boardHeldOpen = false
    private var draggedCardID: UUID?
    private var groupTabFrames: [String: CGRect] = [:]
    private let cardUndoToast = UndoToastController()

    private var cancellables = Set<AnyCancellable>()
    private var mouseTimer: Timer?
    private var globalMouseMonitor: Any?
    private let mouseLocation: () -> CGPoint
    private var dueTimer: Timer?
    private var keyMonitor: Any?
    private var dragGlow: EdgeGlowWindow?

    private var openWork: DispatchWorkItem?
    private var closeWork: DispatchWorkItem?
    private var retractWork: DispatchWorkItem?
    private var suppressHoverUntil = Date.distantPast
    private var ignoreHoverUntilExit = false
    private var lastOverdueIDs = Set<UUID>()
    private var shuttingDown = false
    private var demoMode = false
    private var simulatedMouse: CGPoint?
    private var activityToken: NSObjectProtocol?
    private var notesFileWatcher: NotesFileWatcher?

    init(
        store: NoteStore,
        preferences: AppPreferences,
        mouseLocation: @escaping () -> CGPoint = { NSEvent.mouseLocation }
    ) {
        self.store = store
        self.preferences = preferences
        self.mouseLocation = mouseLocation

        if let raw = ProcessInfo.processInfo.environment["FUJIAN_POSITION"],
           let edge = EdgeSide(rawValue: raw) {
            preferences.setEdgeSide(edge)
        }

        let initialScreen = Self.resolveInitialScreen(for: preferences)
        self.currentScreen = initialScreen
        super.init()

        activityToken = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "FuJian keeps the edge seam responsive"
        )

        if preferences.anchor.displayID == nil {
            var updated = preferences.anchor
            updated.displayID = Self.displayID(for: initialScreen)
            preferences.anchor = updated
        }

        lastOverdueIDs = Set(store.overdueNotes.map(\.id))
        syncSeamState()
        buildSeam()
        observeStoreAndPreferences()
        notesFileWatcher = NotesFileWatcher(fileURL: store.fileURL) { [weak self] in
            self?.store.reloadFromDiskIfChanged()
        }
        installScreenAndWorkspaceObservers()
        installKeyMonitor()
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.mouseTick()
        }
        startTimers()
        applyDebugLaunchOptions()
    }

    private static func resolveInitialScreen(for preferences: AppPreferences) -> NSScreen {
        switch preferences.screenStrategy {
        case .primaryDisplay:
            return NSScreen.screens.first ?? NSScreen.main ?? NSScreen.screens[0]
        case .followMouse:
            let mouse = NSEvent.mouseLocation
            return NSScreen.screens.first(where: { $0.frame.contains(mouse) })
                ?? NSScreen.main
                ?? NSScreen.screens[0]
        case .pinnedDisplay:
            return screen(for: preferences.anchor.displayID)
                ?? NSScreen.main
                ?? NSScreen.screens[0]
        }
    }

    // MARK: - Public Actions

    func openSettings() {
        closeBoard(animated: false)
        settings.show(
            store: store,
            preferences: preferences,
            onResetPosition: { [weak self] in self?.resetPosition() },
            onRevealStorage: { [weak self] in self?.revealNotesFile() },
            onShowSkillPrompt: { [weak self] in self?.onShowSkillPrompt() }
        )
    }

    func toggleAllNotes() {
        if boardVisible, boardHeldOpen {
            closeBoard(animated: true)
            setEdgeExpanded(false, animated: true)
            ignoreHoverUntilExit = true
            return
        }
        editor.close(restoreFocus: false)
        cancelClose()
        cancelRetract()
        setEdgeExpanded(true, animated: true)
        showBoard()
        boardHeldOpen = boardVisible
    }

    func openBoard(selectingFilterID filterID: String) {
        boardViewState.selectedFilterID = filterID
        boardViewState.page = 0
        setEdgeExpanded(true, animated: true)
        if boardVisible {
            refreshBoardSize(animated: true)
        } else {
            showBoard()
        }
    }

    func createNote(inGroupID groupID: String? = nil) {
        if editor.isOpen {
            editor.focus()
            return
        }
        closeBoard(animated: false)
        setEdgeExpanded(false, animated: false)
        let note = store.addNote(groupID: groupID)
        openEditor(noteID: note.id, isNew: true)
    }

    func resetPosition() {
        closeBoard(animated: false)
        seamState.isExpandedOnEdge = false
        let screen = NSScreen.main ?? currentScreen
        currentScreen = screen
        preferences.anchor = EdgeAnchor(
            edge: .left,
            fraction: 0.5,
            displayID: Self.displayID(for: screen)
        )
        syncSeamState()
        refreshSeam(reposition: true, animated: true)
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    func revealNotesFile() {
        NSWorkspace.shared.activateFileViewerSelecting([store.fileURL])
    }

    func shutdown() {
        shuttingDown = true
        mouseTimer?.invalidate()
        mouseTimer = nil
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        dueTimer?.invalidate()
        dueTimer = nil
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        dragGlow?.hide(immediately: true)
        closeBoard(animated: false)
        editor.close(restoreFocus: false, callDismiss: false)
        settings.close()
        cardUndoToast.hide(immediately: true)
        store.saveNow()
        seamPanel?.orderOut(nil)
        notesFileWatcher?.stop()
        notesFileWatcher = nil
        if let activityToken {
            ProcessInfo.processInfo.endActivity(activityToken)
            self.activityToken = nil
        }
    }

    // MARK: - Seam Setup & Sync

    func syncSeamState() {
        let palette = ShanshuiPalette.current(for: preferences.themeMode)
        seamState.edge = preferences.anchor.edge
        seamState.displayMode = preferences.seamDisplayMode
        seamState.themePalette = palette
        seamState.typographyMode = preferences.typographyMode
        seamState.isPositionLocked = preferences.isPositionLocked
        seamState.hasDueNote = store.hasOverdueNotes
        let active = store.activeNotes
        seamState.activeNoteCount = active.count

        seamState.peaks = active.prefix(12).map { note in
            EdgeMountainPeak(
                id: note.id,
                color: note.color,
                isOverdue: note.isOverdue,
                isPinned: note.isPinned
            )
        }

        let topNotes = store.edgeSlipNotes(limit: preferences.slipMaxCount)
        seamState.overflowCount = max(0, active.count - topNotes.count)
        seamState.slips = topNotes.map { note in
            let grp = store.resolvedGroup(for: note)
            let parsed = EdgeSlipItem.makeGlyphs(from: note.displayTitle, maxCount: 4)
            return EdgeSlipItem(
                id: note.id,
                groupID: grp.id,
                groupName: grp.name,
                sealCharacter: grp.sealCharacter,
                title: note.displayTitle,
                verticalGlyphs: parsed.glyphs,
                hasEllipsis: parsed.truncated,
                color: note.color,
                isOverdue: note.isOverdue,
                isPinned: note.isPinned
            )
        }

        seamState.badges = store.resolvedGroups(includeEmpty: false, hideCompleted: true)
            .filter { $0.activeCount > 0 }
            .map { resolved in
                EdgeBadgeItem(
                    id: resolved.group.id,
                    name: resolved.group.name,
                    sealCharacter: resolved.group.sealCharacter,
                    count: resolved.activeCount,
                    color: resolved.group.defaultColor,
                    hasOverdue: resolved.hasOverdue
                )
            }
    }

    private func currentSeamSize(for screen: NSScreen) -> CGSize {
        let expanded = (preferences.seamDisplayMode == .bookmarkTabs)
            || (seamState.isExpandedOnEdge && !seamState.isDragging)
        return SeamMetrics.panelSize(
            mode: preferences.seamDisplayMode,
            edge: preferences.anchor.edge,
            expanded: expanded,
            slipCount: seamState.slips.count,
            capsuleCount: seamState.peaks.count,
            overflowCount: seamState.overflowCount,
            badgeCount: seamState.badges.count
        )
    }

    private func seamFrame(for anchor: EdgeAnchor, screen: NSScreen) -> CGRect {
        EdgeGeometry.frame(
            for: anchor,
            size: currentSeamSize(for: screen),
            in: screen.frame,
            inset: 0
        )
    }

    private func buildSeam() {
        let size = currentSeamSize(for: currentScreen)
        let frame = seamFrame(for: preferences.anchor, screen: currentScreen)
        let panel = PanelFactory.make(frame: frame, keyable: false)
        panel.hasShadow = false
        panel.level = .screenSaver

        let view = makeSeamView()
        let host = FirstMouseHostingView(rootView: view)
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host

        seamPanel = panel
        seamHost = host
        panel.orderFrontRegardless()
    }

    private func makeSeamView() -> SeamView {
        SeamView(
            state: seamState,
            onTapAtPoint: { [weak self] pt, size in self?.handleSeamTap(at: pt, in: size) },
            onRightClickAtPoint: { [weak self] pt, size, event, view in
                self?.handleSeamRightClick(at: pt, in: size, event: event, view: view)
            },
            onHoverPointChanged: { [weak self] pt, size in
                self?.handleSeamHoverPoint(pt, in: size)
            },
            onDragBegan: { [weak self] in self?.beginDrag() },
            onDragMoved: { [weak self] in self?.updateDragGlow() },
            onDragEnded: { [weak self] in self?.endDrag() },
            onHoverChanged: { [weak self] inside in self?.seamHoverChanged(inside) }
        )
    }

    private func observeStoreAndPreferences() {
        Publishers.Merge(
            store.$notes.map { _ in () },
            store.$groups.map { _ in () }
        )
        .dropFirst()
        .receive(on: RunLoop.main)
        .sink { [weak self] in
            self?.handleDataOrPreferencesChanged(repositionSeam: true)
        }
        .store(in: &cancellables)

        preferences.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async { [weak self] in
                    self?.handleDataOrPreferencesChanged(repositionSeam: true)
                }
            }
            .store(in: &cancellables)
    }

    private func handleDataOrPreferencesChanged(repositionSeam: Bool) {
        guard !shuttingDown, !seamState.isDragging else { return }
        if preferences.screenStrategy == .primaryDisplay, let first = NSScreen.screens.first {
            currentScreen = first
        }
        syncSeamState()
        updateFullscreenVisibility()
        refreshSeam(reposition: repositionSeam, animated: false)
        if boardVisible {
            refreshBoardSize(animated: false)
        }
    }

    private func installScreenAndWorkspaceObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(reassertSeam),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(reassertSeam),
            name: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil
        )
    }

    @objc private func reassertSeam() {
        guard !shuttingDown, let seamPanel else { return }
        updateFullscreenVisibility()
        if !shouldHideForFullscreen() {
            seamPanel.orderFrontRegardless()
            if boardVisible {
                boardPanel?.orderFrontRegardless()
            }
        }
    }

    private func shouldHideForFullscreen() -> Bool {
        guard preferences.hideInFullscreenApps else { return false }
        // In macOS fullscreen Spaces, the menu bar auto-hides so visibleFrame expands to full height or NSMenu hides.
        let front = NSWorkspace.shared.frontmostApplication
        if front?.bundleIdentifier == Bundle.main.bundleIdentifier {
            return false
        }
        return !NSMenu.menuBarVisible()
    }

    private func updateFullscreenVisibility() {
        guard let seamPanel else { return }
        if shouldHideForFullscreen() {
            if boardVisible { closeBoard(animated: false) }
            seamPanel.orderOut(nil)
        } else if !seamPanel.isVisible && !shuttingDown {
            seamPanel.orderFrontRegardless()
        }
    }

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, self.editor.isOpen {
                self.editor.close()
                return nil
            }
            if event.keyCode == 53, self.boardVisible || self.seamState.isExpandedOnEdge {
                self.closeBoard(animated: true)
                self.setEdgeExpanded(false, animated: true)
                self.ignoreHoverUntilExit = true
                return nil
            }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags.contains(.command),
               event.charactersIgnoringModifiers?.lowercased() == ",",
               !self.settings.isOpen {
                self.openSettings()
                return nil
            }
            if flags.contains(.command),
               event.charactersIgnoringModifiers?.lowercased() == "w",
               self.editor.isOpen {
                self.editor.close()
                return nil
            }
            return event
        }
    }

    private func startTimers() {
        let mouse = Timer(timeInterval: 0.1, target: self, selector: #selector(mouseTick), userInfo: nil, repeats: true)
        RunLoop.main.add(mouse, forMode: .common)
        mouseTimer = mouse

        let due = Timer(timeInterval: 5.0, target: self, selector: #selector(dueTick), userInfo: nil, repeats: true)
        RunLoop.main.add(due, forMode: .common)
        dueTimer = due
    }

    // MARK: - Seam Hit-Testing, Bookmark Tabs & Auto-Retract

    private enum BookmarkHitZone {
        case tab(index: Int, quickComplete: Bool)
        case overflowPill
        case boardToggle
        case newNote
    }

    private func resolveBookmarkHit(at point: CGPoint, in size: CGSize) -> BookmarkHitZone {
        let isVert = preferences.anchor.edge.isVertical
        let coord = isVert ? point.y : point.x
        let tabCount = max(1, seamState.slips.count)
        let tabExtent = isVert ? SeamMetrics.slipHeight : SeamMetrics.horizontalSlipWidth
        let stride = isVert ? SeamMetrics.slipStride : SeamMetrics.horizontalSlipStride
        let stackEnd = SeamMetrics.outerPad + SeamMetrics.slipsStackSpan(slipCount: tabCount, isVertical: isVert)

        if coord <= stackEnd + 1 {
            let index = min(max(0, Int(floor((coord - SeamMetrics.outerPad) / stride))), tabCount - 1)
            let tabStart = SeamMetrics.outerPad + CGFloat(index) * stride
            let localInTab = coord - tabStart
            let hitQuickComplete = isVert
                && !seamState.slips.isEmpty
                && seamState.hoveredTabIndex == index
                && localInTab >= (tabExtent - 20)
            return .tab(index: index, quickComplete: hitQuickComplete)
        }

        var cursor = stackEnd
        if seamState.overflowCount > 0 {
            let ovEnd = cursor + SeamMetrics.sealGap + (isVert ? SeamMetrics.overflowSealExtent : 32)
            if coord <= ovEnd { return .overflowPill }
            cursor = ovEnd
        }

        let boardEnd = cursor + SeamMetrics.sealGap + (isVert ? SeamMetrics.boardSealExtent : 28)
        if coord <= boardEnd { return .boardToggle }
        return .newNote
    }

    private func handleSeamHoverPoint(_ point: CGPoint?, in size: CGSize) -> String? {
        guard let point else {
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            return nil
        }

        let showingTabs = preferences.seamDisplayMode == .bookmarkTabs
            || (preferences.seamDisplayMode == .capsuleToTabs && seamState.isExpandedOnEdge)
        guard showingTabs else {
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            return nil
        }

        switch resolveBookmarkHit(at: point, in: size) {
        case .tab(let idx, let quickComplete):
            if seamState.hoveredTabIndex != idx { seamState.hoveredTabIndex = idx }
            guard seamState.slips.indices.contains(idx) else { return "点击研墨题新笺" }
            let slip = seamState.slips[idx]
            if quickComplete {
                return "点击「完」印直接将《\(slip.title)》标记已毕"
            }
            return "\(slip.sealCharacter)·\(slip.groupName)｜\(slip.title)\n点签身编辑 · 点底部「完」印秒勾已毕"
        case .overflowPill:
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            return "余 \(seamState.overflowCount) 笺未露，点击展卷全览"
        case .boardToggle:
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            return boardVisible ? "收卷" : "展卷 · 打开山水笺匣总览全部分类"
        case .newNote:
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            return "题新笺（\(preferences.newNoteHotKey.label)）"
        }
    }

    private func setEdgeExpanded(_ expanded: Bool, animated: Bool) {
        if !expanded { seamState.hoveredTabIndex = nil }
        guard seamState.isExpandedOnEdge != expanded else { return }
        seamState.isExpandedOnEdge = expanded
        refreshSeam(reposition: true, animated: animated)
        if boardVisible {
            refreshBoardSize(animated: animated)
        }
    }

    private func scheduleEdgeRetract(after delay: TimeInterval) {
        guard seamState.isExpandedOnEdge, !boardHeldOpen, draggedCardID == nil, retractWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.retractWork = nil
            guard self.seamState.isExpandedOnEdge,
                  !self.boardVisible,
                  !self.boardHeldOpen,
                  self.draggedCardID == nil else { return }
            let mouse = self.currentMouseLocation()
            let insideSeam = self.seamPanel.frame.insetBy(dx: -6, dy: -6).contains(mouse)
            guard !insideSeam else { return }
            self.seamState.isHovered = false
            self.setEdgeExpanded(false, animated: true)
        }
        retractWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelRetract() {
        retractWork?.cancel()
        retractWork = nil
    }

    private func collapseAllToEdge() {
        closeBoard(animated: true)
        setEdgeExpanded(false, animated: true)
        suppressHoverUntil = Date().addingTimeInterval(0.45)
        ignoreHoverUntilExit = true
    }

    private func handleSeamTap(at point: CGPoint, in size: CGSize) {
        guard preferences.triggerMode != .hotkeyOnly else { return }

        switch preferences.seamDisplayMode {
        case .inkBadges:
            let items = seamState.badges
            guard !items.isEmpty else {
                if boardVisible { collapseAllToEdge() } else { showBoard() }
                return
            }
            let step: CGFloat = seamState.isExpandedOnEdge ? (SeamMetrics.badgeSize + SeamMetrics.badgeSpacing) : 32
            let coord = preferences.anchor.edge.isVertical ? point.y : point.x
            let index = min(max(0, Int(floor((coord - SeamMetrics.outerPad) / step))), items.count - 1)
            let targetID = items[index].id
            if boardVisible && boardViewState.selectedFilterID == targetID {
                collapseAllToEdge()
            } else {
                openBoard(selectingFilterID: targetID)
            }

        case .capsuleToTabs where !seamState.isExpandedOnEdge:
            setEdgeExpanded(true, animated: true)

        case .capsuleToTabs, .bookmarkTabs:
            switch resolveBookmarkHit(at: point, in: size) {
            case .tab(let idx, let quickComplete):
                if seamState.slips.isEmpty {
                    createNote()
                    return
                }
                guard seamState.slips.indices.contains(idx) else { return }
                let noteID = seamState.slips[idx].id
                if quickComplete {
                    store.toggleComplete(id: noteID)
                } else if editor.editingNoteID == noteID {
                    editor.close()
                } else {
                    openEditor(noteID: noteID, isNew: false)
                }
            case .overflowPill, .boardToggle:
                if boardVisible {
                    collapseAllToEdge()
                } else {
                    boardViewState.selectedFilterID = TagGroup.allFilterID
                    showBoard()
                }
            case .newNote:
                createNote()
            }
        }
    }

    private func handleSeamRightClick(at point: CGPoint, in size: CGSize, event: NSEvent, view: NSView) {
        let showingTabs = preferences.seamDisplayMode == .bookmarkTabs
            || (preferences.seamDisplayMode == .capsuleToTabs && seamState.isExpandedOnEdge)
        let menu = NSMenu()

        if showingTabs,
           case .tab(let idx, _) = resolveBookmarkHit(at: point, in: size),
           seamState.slips.indices.contains(idx) {
            let slip = seamState.slips[idx]
            let completeItem = NSMenuItem(
                title: "☑ 落印「已毕」（快捷完成）",
                action: #selector(contextCompleteSlip(_:)),
                keyEquivalent: ""
            )
            completeItem.representedObject = slip.id
            completeItem.target = self
            menu.addItem(completeItem)

            let editItem = NSMenuItem(
                title: "研墨编辑此笺",
                action: #selector(contextEditSlip(_:)),
                keyEquivalent: ""
            )
            editItem.representedObject = slip.id
            editItem.target = self
            menu.addItem(editItem)

            let pinItem = NSMenuItem(
                title: slip.isPinned ? "撤去镇纸置顶" : "镇纸置顶",
                action: #selector(contextPinSlip(_:)),
                keyEquivalent: ""
            )
            pinItem.representedObject = slip.id
            pinItem.target = self
            menu.addItem(pinItem)

            let groupBoardItem = NSMenuItem(
                title: "展开「\(slip.groupName)」卷笺匣",
                action: #selector(contextOpenGroup(_:)),
                keyEquivalent: ""
            )
            groupBoardItem.representedObject = slip.groupID
            groupBoardItem.target = self
            menu.addItem(groupBoardItem)

            menu.addItem(.separator())

            let deleteItem = NSMenuItem(
                title: "删除此笺",
                action: #selector(contextDeleteSlip(_:)),
                keyEquivalent: ""
            )
            deleteItem.representedObject = slip.id
            deleteItem.target = self
            menu.addItem(deleteItem)
            menu.addItem(.separator())
        }

        let openAll = NSMenuItem(
            title: boardVisible ? "收起山水笺匣" : "展开全部山水笺匣",
            action: #selector(contextToggleBoard),
            keyEquivalent: ""
        )
        openAll.target = self
        menu.addItem(openAll)

        let settingsItem = NSMenuItem(
            title: "偏好规制…",
            action: #selector(contextOpenSettings),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        NSMenu.popUpContextMenu(menu, with: event, for: view)
    }

    @objc private func contextCompleteSlip(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        store.toggleComplete(id: id)
    }

    @objc private func contextEditSlip(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        openEditor(noteID: id, isNew: false)
    }

    @objc private func contextPinSlip(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID else { return }
        store.togglePin(id: id)
    }

    @objc private func contextOpenGroup(_ sender: NSMenuItem) {
        guard let gid = sender.representedObject as? String else { return }
        openBoard(selectingFilterID: gid)
    }

    @objc private func contextDeleteSlip(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? UUID,
              let note = store.note(with: id) else { return }
        cardUndoToast.delete(
            note,
            from: store,
            palette: ShanshuiPalette.current(for: preferences.themeMode),
            fontMode: preferences.typographyMode,
            on: currentScreen
        )
    }

    @objc private func contextToggleBoard() {
        if boardVisible { collapseAllToEdge() } else { showBoard() }
    }

    @objc private func contextOpenSettings() {
        openSettings()
    }

    private func beginDrag() {
        guard !preferences.isPositionLocked else { return }
        cancelOpen()
        cancelClose()
        cancelRetract()
        closeBoard(animated: false)
        seamState.isExpandedOnEdge = false
        seamState.isHovered = true
        seamState.isDragging = true
        refreshSeam(reposition: false, animated: false)
        updateDragGlow()
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    private func updateDragGlow() {
        let mouse = NSEvent.mouseLocation
        let screen = screen(containing: mouse) ?? currentScreen
        let target = EdgeGeometry.anchor(for: seamPanel.frame, in: screen.frame)
        if dragGlow == nil { dragGlow = EdgeGlowWindow() }
        dragGlow?.present(
            in: screen.frame,
            edge: target.edge,
            fraction: target.fraction,
            accent: seamState.themePalette.sealRed
        )
    }

    private func endDrag() {
        seamState.isDragging = false
        dragGlow?.hide()

        let mouse = NSEvent.mouseLocation
        let screen = screen(containing: mouse) ?? currentScreen
        currentScreen = screen
        let newAnchor = EdgeGeometry.anchor(
            for: seamPanel.frame,
            in: screen.frame,
            displayID: Self.displayID(for: screen)
        )
        preferences.anchor = newAnchor
        syncSeamState()

        let target = seamFrame(for: newAnchor, screen: screen)
        seamState.isSnapping = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.32
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
            seamPanel.animator().setFrame(target, display: true)
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                self?.seamState.isSnapping = false
            }
        }

        suppressHoverUntil = Date().addingTimeInterval(0.45)
        ignoreHoverUntilExit = true
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }

    private func hoverDelaySeconds() -> TimeInterval {
        Double(preferences.hoverOpenDelayMs) / 1000.0
    }

    private func seamHoverChanged(_ inside: Bool) {
        guard !shuttingDown, !demoMode, !seamState.isDragging else { return }
        seamState.isHovered = inside
        if inside {
            cancelRetract()
            if boardVisible {
                cancelClose()
                return
            }
            guard !editor.isOpen,
                  !ignoreHoverUntilExit,
                  Date() >= suppressHoverUntil else { return }
            if preferences.triggerMode != .hotkeyOnly {
                setEdgeExpanded(true, animated: true)
            }
            if preferences.triggerMode == .hoverAndClick {
                scheduleOpen(after: hoverDelaySeconds())
            }
        } else {
            ignoreHoverUntilExit = false
            cancelOpen()
            if boardVisible, !isMouseInsideBoard() {
                scheduleClose(after: 0.26)
            } else if !boardVisible {
                scheduleEdgeRetract(after: 0.22)
            }
        }
    }

    @objc private func mouseTick() {
        guard !shuttingDown, !demoMode, !seamState.isDragging else { return }
        updateFullscreenVisibility()
        guard !shouldHideForFullscreen() else { return }

        let mouse = currentMouseLocation()

        // Follow-mouse multi-monitor strategy when board is closed
        if !boardVisible,
           !seamState.isExpandedOnEdge,
           preferences.screenStrategy == .followMouse,
           let hoveredScreen = screen(containing: mouse),
           Self.displayID(for: hoveredScreen) != Self.displayID(for: currentScreen) {
            currentScreen = hoveredScreen
            refreshSeam(reposition: true, animated: false)
        }

        let insideSeam = seamPanel.frame.insetBy(dx: -6, dy: -6).contains(mouse)
        let insideBoard = boardVisible && (boardPanel?.frame.insetBy(dx: -8, dy: -8).contains(mouse) ?? false)

        if seamState.isHovered != insideSeam {
            seamState.isHovered = insideSeam
        }
        if !insideSeam {
            ignoreHoverUntilExit = false
        }

        if boardVisible {
            if insideSeam || insideBoard {
                cancelClose()
                cancelRetract()
            } else {
                scheduleClose(after: 0.28)
            }
        } else {
            if insideSeam, !editor.isOpen, !ignoreHoverUntilExit, Date() >= suppressHoverUntil {
                cancelRetract()
                if preferences.triggerMode != .hotkeyOnly {
                    setEdgeExpanded(true, animated: true)
                }
                if preferences.triggerMode == .hoverAndClick {
                    scheduleOpen(after: hoverDelaySeconds())
                }
            } else if !insideSeam {
                cancelOpen()
                if seamState.isExpandedOnEdge {
                    scheduleEdgeRetract(after: 0.22)
                }
            }
        }
    }

    @objc private func dueTick() {
        let overdueIDs = Set(store.overdueNotes.map(\.id))
        if overdueIDs != lastOverdueIDs {
            lastOverdueIDs = overdueIDs
            syncSeamState()
        }
    }

    @objc private func systemDidWake() {
        dueTick()
    }

    private func scheduleOpen(after delay: TimeInterval) {
        guard openWork == nil, !boardVisible, !editor.isOpen else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.openWork = nil
            guard !self.boardVisible,
                  !self.editor.isOpen,
                  !self.ignoreHoverUntilExit,
                  self.preferences.triggerMode == .hoverAndClick,
                  self.seamPanel.frame.insetBy(dx: -6, dy: -6).contains(self.currentMouseLocation()),
                  Date() >= self.suppressHoverUntil else { return }
            self.showBoard()
        }
        openWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelOpen() {
        openWork?.cancel()
        openWork = nil
    }

    private func scheduleClose(after delay: TimeInterval) {
        guard boardVisible, !boardHeldOpen, draggedCardID == nil, closeWork == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.closeWork = nil
            guard self.boardVisible, !self.boardHeldOpen, self.draggedCardID == nil else { return }
            let mouse = self.currentMouseLocation()
            let insideSeam = self.seamPanel.frame.insetBy(dx: -6, dy: -6).contains(mouse)
            let insideBoard = self.boardPanel?.frame.insetBy(dx: -8, dy: -8).contains(mouse) ?? false
            guard !insideSeam, !insideBoard else { return }
            self.closeBoard(animated: true)
            self.setEdgeExpanded(false, animated: true)
        }
        closeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelClose() {
        closeWork?.cancel()
        closeWork = nil
    }

    private func isMouseInsideBoard() -> Bool {
        guard boardVisible, let boardPanel else { return false }
        return boardPanel.frame.insetBy(dx: -8, dy: -8).contains(currentMouseLocation())
    }

    private func currentMouseLocation() -> CGPoint {
        simulatedMouse ?? mouseLocation()
    }

    // MARK: - Shanshui Board Lifecycle

    private func currentBoardSize() -> CGSize {
        let filtered = store.notes(
            matchingFilter: boardViewState.selectedFilterID,
            hideCompletedInAll: preferences.hideCompletedOnBoard
        )
        return ShanshuiBoardSizing.calculate(
            noteCount: filtered.count,
            screenSize: currentScreen.visibleFrame.size,
            edge: preferences.anchor.edge
        ).boardSize
    }

    func showBoard() {
        guard !boardVisible, !editor.isOpen else { return }
        cancelOpen()
        cancelClose()

        // Ensure selected group still exists
        if boardViewState.selectedFilterID != TagGroup.allFilterID,
           boardViewState.selectedFilterID != TagGroup.completedFilterID,
           store.group(withID: boardViewState.selectedFilterID) == nil {
            boardViewState.selectedFilterID = TagGroup.allFilterID
        }

        let size = currentBoardSize()
        let destination = boardFrame(size: size, screen: currentScreen)
        let start = boardStartFrame(destination: destination)

        let panel = PanelFactory.make(frame: start, keyable: false)
        panel.hasShadow = true
        panel.level = .screenSaver

        let root = AnyView(
            ShanshuiBoardView(
                store: store,
                preferences: preferences,
                viewState: boardViewState,
                screenSize: currentScreen.visibleFrame.size,
                actions: makeBoardActions()
            )
        )
        let host = FirstMouseHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.alphaValue = 0
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()

        boardPanel = panel
        boardHost = host
        boardVisible = true
        seamState.isBoardOpen = true

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
            panel.animator().setFrame(destination, display: true)
            panel.animator().alphaValue = 1
        }
    }

    func closeBoard(animated: Bool) {
        boardHeldOpen = false
        draggedCardID = nil
        cancelOpen()
        cancelClose()

        guard boardVisible || boardPanel != nil else {
            seamState.isBoardOpen = false
            return
        }

        boardVisible = false
        seamState.isBoardOpen = false
        guard let panel = boardPanel else { return }
        boardPanel = nil
        boardHost = nil
        panel.ignoresMouseEvents = true

        if animated, !shuttingDown {
            let target = boardStartFrame(destination: panel.frame)
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                context.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().setFrame(target, display: true)
                panel.animator().alphaValue = 0
            } completionHandler: {
                panel.orderOut(nil)
                panel.alphaValue = 1
            }
        } else {
            panel.orderOut(nil)
        }
    }

    private func refreshBoardSize(animated: Bool) {
        guard boardVisible, let panel = boardPanel, let host = boardHost else { return }
        let size = currentBoardSize()
        let frame = boardFrame(size: size, screen: currentScreen)
        host.frame = NSRect(origin: .zero, size: size)
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(frame, display: true)
            }
        } else if panel.frame != frame {
            panel.setFrame(frame, display: true)
        }
    }

    private func makeBoardActions() -> BoardActions {
        BoardActions(
            openNote: { [weak self] id in self?.openEditor(noteID: id, isNew: false) },
            toggleComplete: { [weak self] id in
                self?.store.toggleComplete(id: id)
            },
            togglePin: { [weak self] id in
                self?.store.togglePin(id: id)
            },
            assignGroup: { [weak self] id, gid in
                self?.store.setGroup(id: id, groupID: gid)
            },
            assignColor: { [weak self] id, col in
                self?.store.setColor(id: id, color: col)
            },
            setDueDate: { [weak self] id, due in
                self?.store.setDueDate(id: id, dueAt: due)
            },
            deleteNote: { [weak self] id in
                guard let self, let note = self.store.note(with: id) else { return }
                self.cardUndoToast.delete(
                    note,
                    from: self.store,
                    palette: ShanshuiPalette.current(for: self.preferences.themeMode),
                    fontMode: self.preferences.typographyMode,
                    on: self.currentScreen
                )
            },
            newNoteInGroup: { [weak self] gid in
                self?.createNote(inGroupID: gid)
            },
            openSettings: { [weak self] in
                self?.openSettings()
            },
            clearCompleted: { [weak self] in
                _ = self?.store.clearCompleted()
            },
            cardDragBegan: { [weak self] id in self?.cardDragBegan(noteID: id) },
            cardDragMoved: { [weak self] id, pt in self?.cardDragMoved(noteID: id, at: pt) ?? .none },
            cardDragEnded: { [weak self] id, pt, cancelled in
                self?.cardDragEnded(noteID: id, at: pt, cancelled: cancelled)
            },
            registerGroupTabFrames: { [weak self] frames in
                self?.groupTabFrames = frames
            }
        )
    }

    func cardDragBegan(noteID: UUID) {
        guard boardVisible, store.note(with: noteID) != nil else { return }
        draggedCardID = noteID
        cancelClose()
    }

    func cardDragMoved(noteID: UUID, at point: CGPoint) -> CardDropTarget {
        guard draggedCardID == noteID else { return .none }
        return dropTarget(noteID: noteID, at: point)
    }

    private func dropTarget(noteID: UUID, at point: CGPoint) -> CardDropTarget {
        guard boardVisible, let frame = boardPanel?.frame else { return .none }
        if BoardDragPolicy.isDeletionDistance(point, boardFrame: frame) {
            return .delete
        }
        guard let note = store.note(with: noteID) else { return .none }
        let currentGroupID = store.resolvedGroup(for: note).id
        let local = CGPoint(x: point.x - frame.minX, y: frame.maxY - point.y)
        for (gid, tabFrame) in groupTabFrames where gid != currentGroupID {
            if tabFrame.insetBy(dx: -4, dy: -6).contains(local),
               let grp = store.group(withID: gid) {
                return .group(id: gid, name: grp.name)
            }
        }
        return .none
    }

    func cardDragEnded(noteID: UUID, at point: CGPoint, cancelled: Bool) {
        guard draggedCardID == noteID else { return }
        draggedCardID = nil
        if !cancelled {
            switch dropTarget(noteID: noteID, at: point) {
            case .delete:
                if let note = store.note(with: noteID) {
                    cardUndoToast.delete(
                        note,
                        from: store,
                        palette: ShanshuiPalette.current(for: preferences.themeMode),
                        fontMode: preferences.typographyMode,
                        on: currentScreen
                    )
                }
            case .group(let gid, _):
                store.setGroup(id: noteID, groupID: gid)
            case .none:
                break
            }
        }
        if !isMouseInsideBoard(),
           !seamPanel.frame.insetBy(dx: -6, dy: -6).contains(currentMouseLocation()) {
            scheduleClose(after: 0.3)
        }
    }

    private func boardFrame(size: CGSize, screen: NSScreen) -> CGRect {
        let usable = screen.visibleFrame
        let seam = seamPanel.frame
        let gap: CGFloat = 8
        var x: CGFloat
        var y: CGFloat

        switch preferences.anchor.edge {
        case .left:
            x = seam.maxX + gap
            y = seam.midY - size.height / 2
        case .right:
            x = seam.minX - gap - size.width
            y = seam.midY - size.height / 2
        case .top:
            x = seam.midX - size.width / 2
            y = seam.minY - gap - size.height
        case .bottom:
            x = seam.midX - size.width / 2
            y = seam.maxY + gap
        }

        x = EdgeGeometry.clamp(x, lower: usable.minX + 8, upper: usable.maxX - size.width - 8)
        y = EdgeGeometry.clamp(y, lower: usable.minY + 8, upper: usable.maxY - size.height - 8)
        return CGRect(x: x, y: y, width: size.width, height: size.height).integral
    }

    private func boardStartFrame(destination: CGRect) -> CGRect {
        var start = destination
        switch preferences.anchor.edge {
        case .left: start.origin.x -= 16
        case .right: start.origin.x += 16
        case .top: start.origin.y += 14
        case .bottom: start.origin.y -= 14
        }
        return start
    }

    // MARK: - Editor

    private func openEditor(noteID: UUID, isNew: Bool) {
        guard let note = store.note(with: noteID) else { return }
        cancelOpen()
        cancelClose()
        cancelRetract()
        closeBoard(animated: false)
        seamState.isHovered = false
        setEdgeExpanded(false, animated: false)
        suppressHoverUntil = Date().addingTimeInterval(0.3)

        editor.open(
            note: note,
            isNew: isNew,
            store: store,
            preferences: preferences,
            on: currentScreen,
            onSnapToEdge: { [weak self] snappedAnchor, snappedScreen in
                guard let self else { return }
                self.currentScreen = snappedScreen
                if !self.preferences.isPositionLocked {
                    self.preferences.anchor = snappedAnchor
                }
                self.syncSeamState()
                self.setEdgeExpanded(false, animated: true)
                self.refreshSeam(reposition: true, animated: true)
                self.suppressHoverUntil = Date().addingTimeInterval(0.5)
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        ) { [weak self] in
            self?.suppressHoverUntil = Date().addingTimeInterval(0.3)
        }
    }

    private func refreshSeam(reposition: Bool, animated: Bool) {
        guard let seamPanel, let seamHost else { return }
        seamHost.rootView = makeSeamView()
        guard reposition else {
            seamHost.frame = NSRect(origin: .zero, size: seamPanel.frame.size)
            return
        }
        let target = seamFrame(for: preferences.anchor, screen: currentScreen)
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
                seamPanel.animator().setFrame(target, display: true)
            }
        } else if seamPanel.frame != target {
            seamPanel.setFrame(target, display: true)
            seamHost.frame = NSRect(origin: .zero, size: target.size)
        }
    }

    // MARK: - Screen Resolution

    @objc private func screensChanged() {
        guard !seamState.isDragging else { return }
        closeBoard(animated: false)
        currentScreen = Self.resolveInitialScreen(for: preferences)
        refreshSeam(reposition: true, animated: false)
    }

    private func screen(containing point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { $0.frame.contains(point) }
            ?? NSScreen.screens.min { lhs, rhs in
                let dl = hypot(lhs.frame.midX - point.x, lhs.frame.midY - point.y)
                let dr = hypot(rhs.frame.midX - point.x, rhs.frame.midY - point.y)
                return dl < dr
            }
    }

    private static func displayID(for screen: NSScreen) -> UInt32? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return (screen.deviceDescription[key] as? NSNumber)?.uint32Value
    }

    private static func screen(for displayID: UInt32?) -> NSScreen? {
        guard let displayID else { return nil }
        return NSScreen.screens.first { Self.displayID(for: $0) == displayID }
    }

    // MARK: - Development Launch Options

    private func applyDebugLaunchOptions() {
        let env = ProcessInfo.processInfo.environment
        if env["FUJIAN_DEMO"] == "1" || env["FUJIAN_HOLD"] == "1" {
            demoMode = true
        }
        if env["FUJIAN_DUE_DEMO"] == "1", let first = store.sortedNotes.first {
            store.setDueDate(id: first.id, dueAt: Date().addingTimeInterval(-60))
            syncSeamState()
        }
        if env["FUJIAN_DEMO"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.showBoard()
            }
        }
        if env["FUJIAN_EDITOR"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self, let first = self.store.sortedNotes.first else { return }
                self.openEditor(noteID: first.id, isNew: false)
            }
        }
        if env["FUJIAN_SETTINGS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.openSettings()
            }
        }
    }
}
