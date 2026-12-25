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
    let updateManager = UpdateManager()
    private let updateAlert = UpdateAlertController()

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
    private let dueReminder = DueReminderController()

    private var peekPanel: NSPanel?
    private var peekHost: NSHostingView<AnyView>?
    private var peekVisible = false
    private var peekNoteID: UUID?
    private var peekSlipIndex: Int?
    private var peekHovered = false
    private var peekForceHiding = false
    private var peekOpenWork: DispatchWorkItem?
    private var peekHideWork: DispatchWorkItem?
    private var peekPreviewUntil = Date.distantPast
    private var peekPreviewAutoHideWork: DispatchWorkItem?
    private var peekPreviewSampleNote: StickyNote?

    private var cancellables = Set<AnyCancellable>()
    private var mouseTimer: Timer?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private let mouseLocation: () -> CGPoint
    private var dueTimer: Timer?
    private var keyMonitor: Any?
    private var dragGlow: EdgeGlowWindow?

    private var closeWork: DispatchWorkItem?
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
        configureDueReminderActions()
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
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.mouseTick()
            return event
        }
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleGlobalOutsideClick()
            }
        }
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            self?.handleLocalClick(event)
            return event
        }
        startTimers()
        configureUpdateMonitoring()
        applyDebugLaunchOptions()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.evaluateDueReminders()
        }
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
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        closeBoard(animated: false)
        settings.show(
            store: store,
            preferences: preferences,
            updateManager: updateManager,
            onResetPosition: { [weak self] in self?.resetPosition() },
            onRevealStorage: { [weak self] in self?.revealNotesFile() },
            onPreviewPeekStyle: { [weak self] in self?.previewSingleNotePeek() },
            onPreviewDueAlert: { [weak self] in self?.previewDueReminder(playSound: true) },
            onCheckUpdates: { [weak self] in self?.checkForUpdatesManually() }
        )
    }

    func checkForUpdatesManually() {
        updateAlert.present(
            updateManager: updateManager,
            preferences: preferences,
            activateApp: true
        )
        updateManager.checkForUpdates(userInitiated: true)
    }

    func presentAvailableUpdateWindow(activateApp: Bool = true) {
        updateAlert.present(
            updateManager: updateManager,
            preferences: preferences,
            activateApp: activateApp
        )
    }

    private func configureUpdateMonitoring() {
        dueReminder.onOpenUpdateAlert = { [weak self] in
            self?.presentAvailableUpdateWindow(activateApp: true)
        }
        updateManager.onPrepareForQuit = { [weak self] in
            self?.store.saveNow()
        }
        updateManager.onPushUpdateDiscovered = { [weak self] _ in
            guard let self, !self.shuttingDown else { return }
            self.updateAlert.present(
                updateManager: self.updateManager,
                preferences: self.preferences,
                activateApp: false
            )
        }
        updateManager.onManualCheckResult = { [weak self] _ in
            guard let self, !self.shuttingDown else { return }
            self.updateAlert.present(
                updateManager: self.updateManager,
                preferences: self.preferences,
                activateApp: true
            )
        }
        updateManager.startMonitoring(preferences: preferences)
    }

    func toggleAllNotes() {
        if boardVisible {
            closeBoard(animated: true)
            ignoreHoverUntilExit = true
            return
        }
        openAllNotes(ensureHistoryVisible: false)
    }

    func toggleAllNotesShowingHistory() {
        if boardVisible {
            closeBoard(animated: true)
            ignoreHoverUntilExit = true
            return
        }
        openAllNotesShowingHistory()
    }

    func openAllNotesShowingHistory() {
        openAllNotes(ensureHistoryVisible: true)
    }

    private func openAllNotes(ensureHistoryVisible: Bool) {
        if let activeScreen = screen(containing: currentMouseLocation()) {
            currentScreen = activeScreen
        }
        if ensureHistoryVisible && preferences.hideCompletedOnBoard {
            preferences.hideCompletedOnBoard = false
        }
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        editor.close(restoreFocus: false)
        cancelClose()
        boardViewState.selectedFilterID = TagGroup.allFilterID
        boardViewState.page = 0
        if boardVisible {
            refreshBoardSize(animated: true)
        } else {
            showBoard()
        }
    }

    func openBoard(selectingFilterID filterID: String) {
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        boardViewState.selectedFilterID = filterID
        boardViewState.page = 0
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
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        closeBoard(animated: false)
        let note = store.addNote(groupID: groupID)
        openEditor(noteID: note.id, isNew: true)
    }

    func resetPosition() {
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        closeBoard(animated: false)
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
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localClickMonitor {
            NSEvent.removeMonitor(localClickMonitor)
            self.localClickMonitor = nil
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
        hideSingleNotePeek(animated: false)
        closeBoard(animated: false)
        editor.close(restoreFocus: false, callDismiss: false)
        settings.close()
        updateAlert.close(animated: false)
        updateManager.shutdown()
        cardUndoToast.hide(immediately: true)
        dueReminder.hide(immediately: true)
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
        let palette = ShanshuiPalette.current(for: preferences)
        seamState.edge = preferences.anchor.edge
        seamState.visualStyle = preferences.visualStyle
        seamState.displayMode = preferences.seamDisplayMode
        seamState.animeEdgeMode = preferences.animeEdgeMode
        seamState.themePalette = palette
        seamState.typographyMode = preferences.typographyMode
        seamState.isPositionLocked = preferences.isPositionLocked
        seamState.hasDueNote = store.hasOverdueNotes
        let active = store.activeNotes
        seamState.activeNoteCount = active.count

        let topNotes = store.edgeSlipNotes(limit: preferences.slipMaxCount)
        seamState.overflowCount = max(0, active.count - topNotes.count)
        seamState.slips = topNotes.map { note in
            let grp = store.resolvedGroup(for: note)
            let parsed = EdgeSlipItem.makeGlyphs(from: note.displayTitle, maxCount: 3)
            return EdgeSlipItem(
                id: note.id,
                groupID: grp.id,
                groupName: palette.groupName(grp),
                sealCharacter: palette.groupSeal(grp),
                title: note.displayTitle,
                microGlyphs: parsed.glyphs,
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
                    name: palette.groupName(resolved.group),
                    sealCharacter: palette.groupSeal(resolved.group),
                    count: resolved.activeCount,
                    color: resolved.group.defaultColor,
                    hasOverdue: resolved.hasOverdue
                )
            }
    }

    private func currentSeamSize(for screen: NSScreen) -> CGSize {
        if preferences.visualStyle == .anime {
            return SeamMetrics.animePanelSize(
                mode: preferences.animeEdgeMode,
                edge: preferences.anchor.edge,
                slipCount: seamState.slips.count,
                overflowCount: seamState.overflowCount,
                badgeCount: seamState.badges.count
            )
        }
        return SeamMetrics.panelSize(
            mode: preferences.seamDisplayMode,
            edge: preferences.anchor.edge,
            slipCount: seamState.slips.count,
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
        evaluateDueReminders()
        if boardVisible {
            refreshBoardSize(animated: false)
        }
        if peekVisible, let currentPeekID = peekNoteID {
            if let sample = peekPreviewSampleNote, sample.id == currentPeekID, Date() < peekPreviewUntil {
                previewSingleNotePeek()
            } else if !preferences.supportsCurrentSingleNotePeek || boardVisible || editor.isOpen {
                seamState.hoveredTabIndex = nil
                hideSingleNotePeek(animated: false)
            } else if let updatedIdx = seamState.slips.firstIndex(where: { $0.id == currentPeekID }),
                      let updatedNote = store.note(with: currentPeekID) {
                seamState.hoveredTabIndex = updatedIdx
                refreshPeekContent(for: updatedNote)
                presentSingleNotePeek(slipIndex: updatedIdx, animated: true)
            } else if let completedNote = store.note(with: currentPeekID), completedNote.isCompleted {
                // If user just completed an onboarding guide note on the edge peek card, auto-advance in-place to the next active guide slip!
                if completedNote.effectiveOnboardingStep != nil,
                   let nextGuideSlipIdx = seamState.slips.firstIndex(where: { slip in
                       store.note(with: slip.id)?.effectiveOnboardingStep != nil
                   }) {
                    seamState.hoveredTabIndex = nextGuideSlipIdx
                    presentSingleNotePeek(slipIndex: nextGuideSlipIdx, animated: true)
                } else {
                    seamState.hoveredTabIndex = nil
                    refreshPeekContent(for: completedNote)
                    schedulePeekHide(after: 0.36, force: true)
                }
            } else {
                seamState.hoveredTabIndex = nil
                hideSingleNotePeek(animated: false)
            }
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
            if peekVisible {
                peekPanel?.orderFrontRegardless()
            }
            if boardVisible {
                boardPanel?.orderFrontRegardless()
            }
            dueReminder.orderFrontIfVisible()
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
            if peekVisible { hideSingleNotePeek(animated: false) }
            if boardVisible { closeBoard(animated: false) }
            dueReminder.hide(immediately: true)
            seamPanel.orderOut(nil)
        } else if !seamPanel.isVisible && !shuttingDown {
            seamPanel.orderFrontRegardless()
            evaluateDueReminders()
        }
    }

    private func installKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53, self.editor.isOpen {
                if !self.editor.consumeEscapeIfNeeded() {
                    self.editor.close()
                }
                return nil
            }
            if event.keyCode == 53, self.peekVisible {
                self.seamState.hoveredTabIndex = nil
                self.hideSingleNotePeek(animated: true)
                self.ignoreHoverUntilExit = true
                return nil
            }
            if event.keyCode == 53, self.boardVisible {
                self.closeBoard(animated: true)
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
               event.charactersIgnoringModifiers?.lowercased() == "w" {
                if self.editor.isOpen {
                    self.editor.close()
                    return nil
                }
                if self.settings.isOpen {
                    self.settings.close()
                    return nil
                }
            }
            return event
        }
    }

    private func startTimers() {
        let mouse = Timer(timeInterval: 0.1, target: self, selector: #selector(mouseTick), userInfo: nil, repeats: true)
        RunLoop.main.add(mouse, forMode: .common)
        mouseTimer = mouse

        let due = Timer(timeInterval: 1.0, target: self, selector: #selector(dueTick), userInfo: nil, repeats: true)
        due.tolerance = 0.2
        RunLoop.main.add(due, forMode: .common)
        dueTimer = due
    }

    // MARK: - Seam Hit-Testing & Single-Note Hover Peek

    private enum EdgeStripHitZone {
        case slip(index: Int)
        case badge(index: Int)
        case overflow
        case boardToggle
        case newNote
    }

    private func resolveEdgeStripHit(at point: CGPoint, in size: CGSize) -> EdgeStripHitZone {
        let isVert = preferences.anchor.edge.isVertical
        let coord = isVert ? point.y : point.x

        if preferences.visualStyle == .anime {
            let mode = preferences.animeEdgeMode
            let actExt = SeamMetrics.animeActionButtonExtent
            let actGap = SeamMetrics.animeActionButtonGap
            let topGap = SeamMetrics.animeFooterTopGap
            if mode == .animeBadges {
                let count = max(1, seamState.badges.count)
                let stride = SeamMetrics.animeItemStride(mode: .animeBadges, isVertical: isVert)
                let stackEnd = SeamMetrics.outerPad + SeamMetrics.animeItemsStackSpan(mode: .animeBadges, count: count, isVertical: isVert)
                if coord <= stackEnd + topGap * 0.5 {
                    let idx = min(max(0, Int(floor((coord - SeamMetrics.outerPad) / stride))), count - 1)
                    return .badge(index: idx)
                }
                return .newNote
            }
            let count = max(1, seamState.slips.count)
            let stride = SeamMetrics.animeItemStride(mode: mode, isVertical: isVert)
            let stackEnd = SeamMetrics.outerPad + SeamMetrics.animeItemsStackSpan(mode: mode, count: count, isVertical: isVert)
            if coord <= stackEnd + topGap * 0.5 {
                let idx = min(max(0, Int(floor((coord - SeamMetrics.outerPad) / stride))), count - 1)
                return .slip(index: idx)
            }
            var cursor = stackEnd + topGap
            if seamState.overflowCount > 0 {
                let ovEnd = cursor + actExt + actGap * 0.5
                if coord <= ovEnd { return .overflow }
                cursor += actExt + actGap
            }
            let boardEnd = cursor + actExt + actGap * 0.5
            if coord <= boardEnd { return .boardToggle }
            return .newNote
        }

        switch preferences.seamDisplayMode {
        case .capsuleToTabs, .plumBranch, .collectorSeals, .inkHalo, .riverSkiff:
            let mode = preferences.seamDisplayMode
            let count = max(1, seamState.slips.count)
            let stride = SeamMetrics.itemStride(mode: mode, isVertical: isVert)
            let stackEnd = SeamMetrics.outerPad + SeamMetrics.itemsStackSpan(
                mode: mode,
                count: count,
                isVertical: isVert
            )
            if coord <= stackEnd + SeamMetrics.footerTopGap * 0.5 {
                let idx = min(max(0, Int(floor((coord - SeamMetrics.outerPad) / stride))), count - 1)
                return .slip(index: idx)
            }
            var cursor = stackEnd + SeamMetrics.footerTopGap
            if seamState.overflowCount > 0 {
                let ovEnd = cursor + SeamMetrics.sealButtonExtent + SeamMetrics.sealButtonGap * 0.5
                if coord <= ovEnd {
                    return .overflow
                }
                cursor += SeamMetrics.sealButtonExtent + SeamMetrics.sealButtonGap
            }
            let boardEnd = cursor + SeamMetrics.sealButtonExtent + SeamMetrics.sealButtonGap * 0.5
            if coord <= boardEnd {
                return .boardToggle
            }
            return .newNote

        case .inkBadges:
            let count = max(1, seamState.badges.count)
            let stride: CGFloat = 30
            let stackEnd = SeamMetrics.outerPad + CGFloat(count) * 26 + CGFloat(count - 1) * 4
            if coord <= stackEnd + 3 {
                let idx = min(max(0, Int(floor((coord - SeamMetrics.outerPad) / stride))), count - 1)
                return .badge(index: idx)
            }
            return .newNote
        }
    }

    private func handleSeamHoverPoint(_ point: CGPoint?, in size: CGSize) -> String? {
        guard let point else {
            cancelPeekOpen()
            if peekVisible {
                schedulePeekHide(after: 0.16)
            } else if seamState.hoveredTabIndex != nil {
                seamState.hoveredTabIndex = nil
            }
            return nil
        }

        let palette = ShanshuiPalette.current(for: preferences)
        let copy = palette.copy
        let unit = copy.noteUnit

        switch resolveEdgeStripHit(at: point, in: size) {
        case .slip(let idx):
            guard preferences.triggerMode != .hotkeyOnly else {
                if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
                return nil
            }
            if seamState.slips.isEmpty {
                if seamState.hoveredTabIndex != 0 { seamState.hoveredTabIndex = 0 }
                hideSingleNotePeek(animated: true)
                if !store.completedNotes.isEmpty {
                    return palette.isAnime ? "暂无待办便签 · 点击查看历史记录" : "暂无在办便笺 · 点击展卷查看历史已毕"
                }
                return palette.isAnime ? "暂无待办便签 · 点击\(copy.newNoteShort)" : "暂无活跃便笺 · 点击研墨题新笺"
            }
            guard seamState.slips.indices.contains(idx) else { return nil }
            if seamState.hoveredTabIndex != idx {
                seamState.hoveredTabIndex = idx
            }
            if !boardVisible,
               !editor.isOpen,
               !seamState.isDragging,
               !ignoreHoverUntilExit,
               Date() >= suppressHoverUntil {
                cancelPeekHide()
                let immediate = (preferences.triggerMode == .peekTabsClickBoard) || peekVisible
                requestSingleNotePeek(slipIndex: idx, immediate: immediate)
            }
            return nil

        case .badge(let idx):
            cancelPeekOpen()
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            hideSingleNotePeek(animated: true)
            if seamState.badges.indices.contains(idx) {
                let b = seamState.badges[idx]
                return palette.isAnime
                    ? "\(b.sealCharacter) \(b.name)（\(b.count) \(unit)）· 点击展开该分类"
                    : "\(b.sealCharacter)·\(b.name)（\(b.count) 笺）· 点击展开该卷"
            }
            return copy.openBoardButton

        case .overflow:
            cancelPeekOpen()
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            hideSingleNotePeek(animated: true)
            return palette.isAnime
                ? "还有 \(seamState.overflowCount) \(unit)未展开 · 点击\(copy.openBoardButton)"
                : "余 \(seamState.overflowCount) 笺未露 · 点击展卷全览"

        case .boardToggle:
            cancelPeekOpen()
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            hideSingleNotePeek(animated: true)
            return boardVisible ? copy.closeBoardButton : copy.openBoardButton

        case .newNote:
            cancelPeekOpen()
            if seamState.hoveredTabIndex != nil { seamState.hoveredTabIndex = nil }
            hideSingleNotePeek(animated: true)
            return "\(copy.newNoteShort)（\(preferences.newNoteHotKey.label)）"
        }
    }

    private func requestSingleNotePeek(slipIndex: Int, immediate: Bool) {
        if immediate {
            cancelPeekOpen()
            presentSingleNotePeek(slipIndex: slipIndex, animated: true)
            return
        }
        cancelPeekOpen()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.peekOpenWork = nil
            guard !self.boardVisible,
                  !self.editor.isOpen,
                  !self.ignoreHoverUntilExit,
                  self.seamState.hoveredTabIndex == slipIndex,
                  Date() >= self.suppressHoverUntil else { return }
            self.presentSingleNotePeek(slipIndex: slipIndex, animated: true)
        }
        peekOpenWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + hoverDelaySeconds(), execute: work)
    }

    private func cancelPeekOpen() {
        peekOpenWork?.cancel()
        peekOpenWork = nil
    }

    private func schedulePeekHide(after delay: TimeInterval, force: Bool = false) {
        if force {
            peekHideWork?.cancel()
            peekHideWork = nil
            peekForceHiding = true
        } else if peekHideWork != nil || peekForceHiding {
            return
        }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.peekHideWork = nil
            guard self.peekVisible else {
                self.peekForceHiding = false
                return
            }
            if !force {
                if Date() < self.peekPreviewUntil {
                    return
                }
                let mouse = self.currentMouseLocation()
                let insidePeek = self.peekPanel?.frame.insetBy(dx: -12, dy: -10).contains(mouse) ?? false
                if self.peekHovered || insidePeek {
                    return
                }
                if self.seamPanel.frame.insetBy(dx: -4, dy: -4).contains(mouse) {
                    let local = CGPoint(
                        x: mouse.x - self.seamPanel.frame.minX,
                        y: self.seamPanel.frame.maxY - mouse.y
                    )
                    if case .slip = self.resolveEdgeStripHit(at: local, in: self.seamPanel.frame.size) {
                        return
                    }
                }
            }
            self.seamState.hoveredTabIndex = nil
            self.hideSingleNotePeek(animated: true)
        }
        peekHideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func cancelPeekHide() {
        guard !peekForceHiding else { return }
        peekHideWork?.cancel()
        peekHideWork = nil
    }

    private func makePeekOnboardingContext(for note: StickyNote) -> PeekOnboardingContext? {
        guard note.effectiveOnboardingStep != nil else { return nil }
        let steps = store.onboardingNotes
        guard steps.count > 1, let idx = steps.firstIndex(where: { $0.id == note.id }) else { return nil }
        let activeGuideCount = steps.filter { !$0.isCompleted }.count
        let isLast = activeGuideCount <= 1 && !note.isCompleted || idx >= steps.count - 1
        let noteID = note.id
        return PeekOnboardingContext(
            currentStep: idx + 1,
            totalSteps: steps.count,
            isLastStep: isLast,
            onNext: { [weak self] in
                guard let self else { return }
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                if isLast {
                    self.store.completeAllOnboardingNotes()
                } else {
                    self.store.setCompleted(id: noteID, completed: true)
                }
            }
        )
    }

    private func makePeekRootView(for note: StickyNote) -> AnyView {
        let group = store.resolvedGroup(for: note)
        let palette = ShanshuiPalette.current(for: preferences)
        let noteID = note.id
        let onboardingCtx = makePeekOnboardingContext(for: note)
        return AnyView(
            SingleNotePeekView(
                note: note,
                group: group,
                edge: preferences.anchor.edge,
                peekStyle: preferences.notePeekStyle,
                visualStyle: preferences.visualStyle,
                animePeekStyle: preferences.animePeekStyle,
                palette: palette,
                fontMode: preferences.typographyMode,
                fontSize: preferences.noteFontSize,
                mountainDensity: preferences.mountainDensity,
                onboardingContext: onboardingCtx,
                onHover: { [weak self] hovering in
                    guard let self else { return }
                    self.peekHovered = hovering
                    if hovering {
                        self.cancelPeekHide()
                    } else {
                        self.schedulePeekHide(after: 0.16)
                    }
                },
                onOpenEditor: { [weak self] in
                    guard let self else { return }
                    self.hideSingleNotePeek(animated: false)
                    if self.store.note(with: noteID) != nil {
                        self.openEditor(noteID: noteID, isNew: false)
                    }
                },
                onToggleComplete: { [weak self] in
                    guard let self else { return }
                    if self.peekPreviewSampleNote?.id == noteID {
                        self.hideSingleNotePeek(animated: true)
                        return
                    }
                    guard let targetNote = self.store.note(with: noteID) else { return }
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    if targetNote.effectiveOnboardingStep != nil {
                        self.store.setCompleted(id: targetNote.id, completed: true)
                    } else {
                        self.cardUndoToast.complete(
                            targetNote,
                            in: self.store,
                            palette: ShanshuiPalette.current(for: self.preferences),
                            fontMode: self.preferences.typographyMode,
                            on: self.currentScreen
                        )
                    }
                }
            )
        )
    }

    private func refreshPeekContent(for note: StickyNote) {
        guard let peekHost else { return }
        peekHost.rootView = makePeekRootView(for: note)
    }

    private func presentSingleNotePeek(slipIndex: Int, animated: Bool) {
        guard !boardVisible,
              !editor.isOpen,
              !seamState.isDragging,
              seamState.slips.indices.contains(slipIndex) else { return }
        let slip = seamState.slips[slipIndex]
        guard let note = store.note(with: slip.id) else { return }

        let destination = peekFrame(forSlipIndex: slipIndex, screen: currentScreen)
        peekForceHiding = false
        cancelPeekHide()

        if peekVisible, let panel = peekPanel, let host = peekHost {
            if peekNoteID == note.id && peekSlipIndex == slipIndex && panel.frame == destination {
                return
            }
            peekNoteID = note.id
            peekSlipIndex = slipIndex
            host.rootView = makePeekRootView(for: note)
            host.frame = NSRect(origin: .zero, size: destination.size)
            if animated {
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.14
                    context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
                    panel.animator().setFrame(destination, display: true)
                    panel.animator().alphaValue = 1
                } completionHandler: {
                    panel.invalidateShadow()
                }
            } else {
                panel.setFrame(destination, display: true)
                panel.alphaValue = 1
                panel.invalidateShadow()
            }
            return
        }

        peekPanel?.orderOut(nil)
        let start = peekStartFrame(destination: destination)
        let panel = PanelFactory.make(frame: start, keyable: false)
        panel.hasShadow = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)

        let host = FirstMouseHostingView(rootView: makePeekRootView(for: note))
        host.frame = NSRect(origin: .zero, size: destination.size)
        host.autoresizingMask = [.width, .height]
        panel.contentView = host
        panel.alphaValue = 0
        panel.ignoresMouseEvents = false
        panel.orderFrontRegardless()

        peekPanel = panel
        peekHost = host
        peekVisible = true
        peekNoteID = note.id
        peekSlipIndex = slipIndex
        peekHovered = false

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
                panel.animator().setFrame(destination, display: true)
                panel.animator().alphaValue = 1
            }
        } else {
            panel.setFrame(destination, display: true)
            panel.alphaValue = 1
        }
    }

    private func hideSingleNotePeek(animated: Bool) {
        peekForceHiding = false
        peekPreviewUntil = .distantPast
        peekPreviewAutoHideWork?.cancel()
        peekPreviewAutoHideWork = nil
        peekPreviewSampleNote = nil
        cancelPeekOpen()
        cancelPeekHide()
        peekHovered = false
        peekNoteID = nil
        peekSlipIndex = nil

        guard peekVisible || peekPanel != nil else { return }
        peekVisible = false
        guard let panel = peekPanel else { return }
        peekPanel = nil
        peekHost = nil
        panel.ignoresMouseEvents = true

        if animated, !shuttingDown {
            let target = peekStartFrame(destination: panel.frame)
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.13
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

    private func peekFrame(forSlipIndex index: Int, screen: NSScreen) -> CGRect {
        let size = preferences.visualStyle == .anime
            ? SeamMetrics.animePeekSize(for: preferences.animePeekStyle)
            : SeamMetrics.peekSize(for: preferences.notePeekStyle)
        let usable = screen.visibleFrame
        let seam = seamPanel.frame
        let gap = SeamMetrics.singlePeekGap
        let isVert = preferences.anchor.edge.isVertical
        let stride = preferences.visualStyle == .anime
            ? SeamMetrics.animeItemStride(mode: preferences.animeEdgeMode, isVertical: isVert)
            : SeamMetrics.itemStride(mode: preferences.seamDisplayMode, isVertical: isVert)
        let extent = preferences.visualStyle == .anime
            ? SeamMetrics.animeItemExtent(mode: preferences.animeEdgeMode, isVertical: isVert)
            : SeamMetrics.itemExtent(mode: preferences.seamDisplayMode, isVertical: isVert)

        var x: CGFloat
        var y: CGFloat

        // Strictly separated by 8pt inward from seamPanel: 100% zero overlap!
        switch preferences.anchor.edge {
        case .left:
            let slipCenterY = seam.maxY - SeamMetrics.outerPad - CGFloat(index) * stride - extent / 2
            x = seam.maxX + gap
            y = slipCenterY - size.height / 2
        case .right:
            let slipCenterY = seam.maxY - SeamMetrics.outerPad - CGFloat(index) * stride - extent / 2
            x = seam.minX - gap - size.width
            y = slipCenterY - size.height / 2
        case .top:
            let slipCenterX = seam.minX + SeamMetrics.outerPad + CGFloat(index) * stride + extent / 2
            x = slipCenterX - size.width / 2
            y = seam.minY - gap - size.height
        case .bottom:
            let slipCenterX = seam.minX + SeamMetrics.outerPad + CGFloat(index) * stride + extent / 2
            x = slipCenterX - size.width / 2
            y = seam.maxY + gap
        }

        x = EdgeGeometry.clamp(x, lower: usable.minX + 8, upper: usable.maxX - size.width - 8)
        y = EdgeGeometry.clamp(y, lower: usable.minY + 8, upper: usable.maxY - size.height - 8)
        return CGRect(x: x, y: y, width: size.width, height: size.height).integral
    }

    private func peekStartFrame(destination: CGRect) -> CGRect {
        var start = destination
        switch preferences.anchor.edge {
        case .left: start.origin.x -= 12
        case .right: start.origin.x += 12
        case .top: start.origin.y += 10
        case .bottom: start.origin.y -= 10
        }
        return start
    }

    private func collapseAllToEdge() {
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: true)
        closeBoard(animated: true)
        suppressHoverUntil = Date().addingTimeInterval(0.4)
        ignoreHoverUntilExit = true
    }

    private func handleSeamTap(at point: CGPoint, in size: CGSize) {
        guard preferences.triggerMode != .hotkeyOnly else { return }

        switch resolveEdgeStripHit(at: point, in: size) {
        case .badge(let index):
            let items = seamState.badges
            guard items.indices.contains(index) else {
                if boardVisible { collapseAllToEdge() } else { showBoard() }
                return
            }
            let targetID = items[index].id
            if boardVisible && boardViewState.selectedFilterID == targetID {
                collapseAllToEdge()
            } else {
                openBoard(selectingFilterID: targetID)
            }

        case .slip(let idx):
            if seamState.slips.isEmpty {
                if !store.completedNotes.isEmpty {
                    openAllNotesShowingHistory()
                } else {
                    createNote()
                }
                return
            }
            guard seamState.slips.indices.contains(idx) else { return }
            let noteID = seamState.slips[idx].id
            hideSingleNotePeek(animated: false)
            if editor.editingNoteID == noteID {
                editor.close()
            } else {
                openEditor(noteID: noteID, isNew: false)
            }

        case .overflow, .boardToggle:
            if boardVisible {
                collapseAllToEdge()
            } else {
                openAllNotesShowingHistory()
            }

        case .newNote:
            createNote()
        }
    }

    private func handleSeamRightClick(at point: CGPoint, in size: CGSize, event: NSEvent, view: NSView) {
        hideSingleNotePeek(animated: false)
        let palette = ShanshuiPalette.current(for: preferences)
        let menu = NSMenu()

        if case .slip(let idx) = resolveEdgeStripHit(at: point, in: size),
           seamState.slips.indices.contains(idx) {
            let slip = seamState.slips[idx]
            let completeItem = NSMenuItem(
                title: "☑ \(palette.copy.completeAction)（快捷完成）",
                action: #selector(contextCompleteSlip(_:)),
                keyEquivalent: ""
            )
            completeItem.representedObject = slip.id
            completeItem.target = self
            menu.addItem(completeItem)

            let editItem = NSMenuItem(
                title: palette.isAnime ? "编辑此便签" : "研墨编辑此笺",
                action: #selector(contextEditSlip(_:)),
                keyEquivalent: ""
            )
            editItem.representedObject = slip.id
            editItem.target = self
            menu.addItem(editItem)

            let pinItem = NSMenuItem(
                title: slip.isPinned ? palette.copy.unpinAction : palette.copy.pinAction,
                action: #selector(contextPinSlip(_:)),
                keyEquivalent: ""
            )
            pinItem.representedObject = slip.id
            pinItem.target = self
            menu.addItem(pinItem)

            let groupBoardItem = NSMenuItem(
                title: "展开「\(slip.groupName)」分类",
                action: #selector(contextOpenGroup(_:)),
                keyEquivalent: ""
            )
            groupBoardItem.representedObject = slip.groupID
            groupBoardItem.target = self
            menu.addItem(groupBoardItem)

            menu.addItem(.separator())

            let deleteItem = NSMenuItem(
                title: "删除",
                action: #selector(contextDeleteSlip(_:)),
                keyEquivalent: ""
            )
            deleteItem.representedObject = slip.id
            deleteItem.target = self
            menu.addItem(deleteItem)
            menu.addItem(.separator())
        }

        let openAll = NSMenuItem(
            title: boardVisible ? palette.copy.closeBoardButton : palette.copy.openBoardButton,
            action: #selector(contextToggleBoard),
            keyEquivalent: ""
        )
        openAll.target = self
        menu.addItem(openAll)

        let switchStyleTitle = preferences.visualStyle == .anime ? "切换为「宋韵水墨」风格" : "切换为「卡通动漫」风格"
        let switchStyleItem = NSMenuItem(
            title: switchStyleTitle,
            action: #selector(contextToggleVisualStyle),
            keyEquivalent: ""
        )
        switchStyleItem.target = self
        menu.addItem(switchStyleItem)

        let settingsItem = NSMenuItem(
            title: "\(palette.copy.settingsTitle)…",
            action: #selector(contextOpenSettings),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        NSMenu.popUpContextMenu(menu, with: event, for: view)
    }

    @objc private func contextToggleVisualStyle() {
        let next: VisualStyle = preferences.visualStyle == .shanshui ? .anime : .shanshui
        preferences.selectVisualStyle(next)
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
            palette: ShanshuiPalette.current(for: preferences),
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
        cancelClose()
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        closeBoard(animated: false)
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

    private func handleGlobalOutsideClick() {
        guard !shuttingDown, !seamState.isDragging else { return }
        let mouse = currentMouseLocation()
        if seamPanel.frame.insetBy(dx: -4, dy: -4).contains(mouse) {
            return
        }
        if peekVisible, !(peekPanel?.frame.insetBy(dx: -4, dy: -4).contains(mouse) ?? false) {
            seamState.hoveredTabIndex = nil
            hideSingleNotePeek(animated: true)
        }
        if boardVisible, !(boardPanel?.frame.insetBy(dx: -4, dy: -4).contains(mouse) ?? false) {
            closeBoard(animated: true)
        }
    }

    private func handleLocalClick(_ event: NSEvent) {
        guard !shuttingDown, boardVisible, let boardPanel else { return }
        if let targetWindow = event.window {
            if targetWindow === boardPanel
                || targetWindow === seamPanel
                || targetWindow.parent === boardPanel
                || (boardPanel.childWindows?.contains(where: { $0 === targetWindow }) == true) {
                return
            }
        }
        let mouse = currentMouseLocation()
        if !boardPanel.frame.insetBy(dx: -4, dy: -4).contains(mouse),
           !seamPanel.frame.insetBy(dx: -4, dy: -4).contains(mouse) {
            closeBoard(animated: true)
        }
    }

    private func seamHoverChanged(_ inside: Bool) {
        guard !shuttingDown, !demoMode, !seamState.isDragging else { return }
        seamState.isHovered = inside
        if inside {
            cancelPeekHide()
            if boardVisible {
                cancelClose()
            }
        } else {
            ignoreHoverUntilExit = false
            cancelPeekOpen()
            if peekVisible {
                schedulePeekHide(after: 0.16)
            } else if seamState.hoveredTabIndex != nil {
                seamState.hoveredTabIndex = nil
            }
            if boardVisible, !isMouseInsideBoard() {
                scheduleClose(after: 0.26)
            }
        }
    }

    @objc private func mouseTick() {
        guard !shuttingDown, !demoMode, !seamState.isDragging else { return }
        updateFullscreenVisibility()
        guard !shouldHideForFullscreen() else { return }

        let mouse = currentMouseLocation()

        // Follow-mouse multi-monitor strategy when board & peek are closed
        if !boardVisible,
           !peekVisible,
           preferences.screenStrategy == .followMouse,
           let hoveredScreen = screen(containing: mouse),
           Self.displayID(for: hoveredScreen) != Self.displayID(for: currentScreen) {
            currentScreen = hoveredScreen
            refreshSeam(reposition: true, animated: false)
        }

        let insideSeam = seamPanel.frame.insetBy(dx: -5, dy: -5).contains(mouse)
        let insideBoard = boardVisible && (boardPanel?.frame.insetBy(dx: -8, dy: -8).contains(mouse) ?? false)
        let insidePeek = peekVisible && (peekPanel?.frame.insetBy(dx: -12, dy: -10).contains(mouse) ?? false)

        if seamState.isHovered != insideSeam {
            seamState.isHovered = insideSeam
        }
        if !insideSeam && !insidePeek {
            ignoreHoverUntilExit = false
        }

        if boardVisible {
            if insideSeam || insideBoard {
                cancelClose()
            } else {
                scheduleClose(after: 0.28)
            }
            return
        }

        if seamPanel.frame.contains(mouse),
           !editor.isOpen,
           !ignoreHoverUntilExit,
           Date() >= suppressHoverUntil {
            let local = CGPoint(
                x: mouse.x - seamPanel.frame.minX,
                y: seamPanel.frame.maxY - mouse.y
            )
            _ = handleSeamHoverPoint(local, in: seamPanel.frame.size)
        } else if peekVisible {
            if insideSeam || insidePeek || peekHovered || Date() < peekPreviewUntil {
                cancelPeekHide()
            } else {
                schedulePeekHide(after: 0.15)
            }
        } else if !insideSeam, seamState.hoveredTabIndex != nil {
            seamState.hoveredTabIndex = nil
        }
    }

    private func configureDueReminderActions() {
        dueReminder.onOpenNote = { [weak self] id in
            guard let self else { return }
            self.store.acknowledgeDue(id: id)
            self.openEditor(noteID: id, isNew: false)
        }
        dueReminder.onCompleteNote = { [weak self] id in
            self?.store.setCompleted(id: id, completed: true)
        }
        dueReminder.onSnoozeNote = { [weak self] id, interval in
            self?.store.setDueDate(id: id, dueAt: Date().addingTimeInterval(interval))
        }
        dueReminder.onAcknowledgeNote = { [weak self] id in
            self?.store.acknowledgeDue(id: id)
        }
    }

    private func evaluateDueReminders() {
        guard !shuttingDown, let seamPanel else { return }
        if shouldHideForFullscreen() {
            dueReminder.hide(immediately: true)
            return
        }
        dueReminder.sync(
            dueNotes: store.unacknowledgedOverdueNotes,
            store: store,
            palette: ShanshuiPalette.current(for: preferences),
            fontMode: preferences.typographyMode,
            visualStyle: preferences.visualStyle,
            alertStyle: preferences.dueAlertStyle,
            animeAlertStyle: preferences.animeAlertStyle,
            enablePopup: preferences.enableDueAlertPopup,
            enableSound: preferences.enableDueSound,
            silentMode: demoMode,
            edge: preferences.anchor.edge,
            seamFrame: seamPanel.frame,
            screen: currentScreen
        )
    }

    func previewDueReminder(playSound: Bool = false) {
        guard !shuttingDown, let seamPanel else { return }
        if peekPreviewSampleNote != nil {
            hideSingleNotePeek(animated: false)
        }
        dueReminder.showPreview(
            store: store,
            palette: ShanshuiPalette.current(for: preferences),
            fontMode: preferences.typographyMode,
            visualStyle: preferences.visualStyle,
            alertStyle: preferences.dueAlertStyle,
            animeAlertStyle: preferences.animeAlertStyle,
            enableSound: playSound && preferences.enableDueSound,
            edge: preferences.anchor.edge,
            seamFrame: seamPanel.frame,
            screen: currentScreen,
            autoDismissAfter: 3.8
        )
    }

    /// Pops out a live 2.8-second preview of the edge hover card (`SingleNotePeekView`) right next to the docked edge strip
    /// so users immediately see what changing the hover card style affects on screen.
    func previewSingleNotePeek() {
        guard !shuttingDown, seamPanel != nil else { return }
        if dueReminder.isShowingPreviewSample {
            dueReminder.hide(immediately: true)
        }
        if boardVisible {
            closeBoard(animated: false)
        }

        let styleTitle = preferences.visualStyle == .anime
            ? preferences.animePeekStyle.title
            : preferences.notePeekStyle.title

        let sampleNote = StickyNote(
            id: peekPreviewSampleNote?.id ?? UUID(),
            content: "边缘悬停预览 · \(styleTitle)\n鼠标移至屏幕边缘贴边条时，将以当前所选造型展开此卡片。",
            color: .yuanshan,
            groupID: "work",
            isPinned: false
        )
        peekPreviewSampleNote = sampleNote
        peekPreviewUntil = Date().addingTimeInterval(2.8)
        peekPreviewAutoHideWork?.cancel()

        let destination = peekFrame(forSlipIndex: 0, screen: currentScreen)
        peekForceHiding = false
        cancelPeekHide()

        if peekVisible, let panel = peekPanel, let host = peekHost {
            peekNoteID = sampleNote.id
            peekSlipIndex = 0
            host.rootView = makePeekRootView(for: sampleNote)
            host.frame = NSRect(origin: .zero, size: destination.size)
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
                panel.animator().setFrame(destination, display: true)
                panel.animator().alphaValue = 1
            } completionHandler: {
                panel.invalidateShadow()
            }
        } else {
            peekPanel?.orderOut(nil)
            let start = peekStartFrame(destination: destination)
            let panel = PanelFactory.make(frame: start, keyable: false)
            panel.hasShadow = true
            panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)

            let host = FirstMouseHostingView(rootView: makePeekRootView(for: sampleNote))
            host.frame = NSRect(origin: .zero, size: destination.size)
            host.autoresizingMask = [.width, .height]
            panel.contentView = host
            panel.alphaValue = 0
            panel.ignoresMouseEvents = false
            panel.orderFrontRegardless()

            peekPanel = panel
            peekHost = host
            peekVisible = true
            peekNoteID = sampleNote.id
            peekSlipIndex = 0
            peekHovered = false

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.16
                context.timingFunction = CAMediaTimingFunction(controlPoints: 0.18, 1.0, 0.3, 1.0)
                panel.animator().setFrame(destination, display: true)
                panel.animator().alphaValue = 1
            }
        }

        let hideWork = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.peekPreviewAutoHideWork = nil
            if !self.peekHovered {
                self.hideSingleNotePeek(animated: true)
            }
        }
        peekPreviewAutoHideWork = hideWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: hideWork)
    }

    @objc private func dueTick() {
        let overdueIDs = Set(store.overdueNotes.map(\.id))
        if overdueIDs != lastOverdueIDs {
            lastOverdueIDs = overdueIDs
            syncSeamState()
            refreshSeam(reposition: false, animated: false)
        }
        evaluateDueReminders()
    }

    @objc private func systemDidWake() {
        dueTick()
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
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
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

        let panel = PanelFactory.make(frame: start, keyable: true)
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
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()

        boardPanel = panel
        boardHost = host
        boardVisible = true
        boardHeldOpen = true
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
                    palette: ShanshuiPalette.current(for: self.preferences),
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
            closeBoard: { [weak self] in
                self?.closeBoard(animated: true)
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
                let gName = grp.displayName(for: preferences.visualStyle, animeMode: preferences.animeThemeMode)
                return .group(id: gid, name: gName)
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
                        palette: ShanshuiPalette.current(for: preferences),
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
        let x = EdgeGeometry.clamp(
            usable.midX - size.width * 0.5,
            lower: usable.minX + 12,
            upper: usable.maxX - size.width - 12
        )
        let y = EdgeGeometry.clamp(
            usable.midY - size.height * 0.5 + 10,
            lower: usable.minY + 12,
            upper: usable.maxY - size.height - 12
        )
        return CGRect(x: x, y: y, width: size.width, height: size.height).integral
    }

    private func boardStartFrame(destination: CGRect) -> CGRect {
        var start = destination
        start.origin.y -= 12
        return start
    }

    // MARK: - Editor

    private func openEditor(noteID: UUID, isNew: Bool) {
        guard let note = store.note(with: noteID) else { return }
        cancelClose()
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
        closeBoard(animated: false)
        seamState.isHovered = false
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
        seamState.hoveredTabIndex = nil
        hideSingleNotePeek(animated: false)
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
