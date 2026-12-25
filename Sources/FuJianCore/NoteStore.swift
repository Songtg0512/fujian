import Combine
import Foundation

@MainActor
public final class NoteStore: ObservableObject {
    @Published public private(set) var notes: [StickyNote] = []
    @Published public private(set) var groups: [TagGroup] = []

    public let fileURL: URL
    public let groupsFileURL: URL
    public let attachmentsDirectoryURL: URL
    public let seedIfMissing: Bool

    private var saveTask: Task<Void, Never>?
    private var draftIDs = Set<UUID>()
    private var lastKnownNotesData: Data?
    private var lastKnownGroupsData: Data?

    public init(fileURL: URL? = nil, seedIfMissing: Bool = true) {
        let resolvedNotesURL = fileURL ?? Self.defaultFileURL()
        let baseDir = resolvedNotesURL.deletingLastPathComponent()
        self.fileURL = resolvedNotesURL
        self.groupsFileURL = baseDir.appendingPathComponent("groups.json")
        self.attachmentsDirectoryURL = baseDir.appendingPathComponent("attachments", isDirectory: true)
        self.seedIfMissing = seedIfMissing
        load()
    }

    /// Saves pasted/imported image data into `<storeDir>/attachments/` and returns its relative Markdown path (`attachments/img-xxxx.png`).
    @discardableResult
    public func saveImageAttachment(_ data: Data, fileExtension: String = "png") -> String? {
        guard !data.isEmpty else { return nil }
        let safeExt = fileExtension
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
        let ext = safeExt.isEmpty ? "png" : safeExt
        let shortID = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased().prefix(10)
        let fileName = "img-\(shortID).\(ext)"
        let targetURL = attachmentsDirectoryURL.appendingPathComponent(fileName)

        do {
            try FileManager.default.createDirectory(at: attachmentsDirectoryURL, withIntermediateDirectories: true)
            try data.write(to: targetURL, options: .atomic)
            return "attachments/\(fileName)"
        } catch {
            NSLog("FuJian: failed to save image attachment: \(error.localizedDescription)")
            return nil
        }
    }

    /// Resolves a Markdown image path (`attachments/...`, absolute `/...`, `~/...`, or `file://...`) to a local file URL.
    nonisolated public func resolveAttachmentURL(for rawPath: String) -> URL? {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let decoded = trimmed.removingPercentEncoding ?? trimmed
        if decoded.hasPrefix("file://"), let url = URL(string: decoded) {
            return url
        }
        if decoded.hasPrefix("~/") {
            let expanded = (decoded as NSString).expandingTildeInPath
            return URL(fileURLWithPath: expanded)
        }
        if decoded.hasPrefix("/") {
            return URL(fileURLWithPath: decoded)
        }
        let baseDir = fileURL.deletingLastPathComponent()
        return baseDir.appendingPathComponent(decoded)
    }

    nonisolated public static func defaultFileURL() -> URL {
        let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.homeDirectoryForCurrentUser
        return base
            .appendingPathComponent("FuJian", isDirectory: true)
            .appendingPathComponent("notes.json")
    }

    // MARK: - Sorting & Queries

    /// Incomplete notes always precede completed (`已毕`) notes; within active notes,
    /// pinned notes stay at the top, followed by newest first.
    nonisolated public static func sortNotes(_ list: [StickyNote]) -> [StickyNote] {
        list.sorted { lhs, rhs in
            if lhs.isCompleted != rhs.isCompleted {
                return !lhs.isCompleted
            }
            if !lhs.isCompleted {
                if lhs.isPinned != rhs.isPinned {
                    return lhs.isPinned
                }
                if lhs.createdAt != rhs.createdAt {
                    return lhs.createdAt > rhs.createdAt
                }
                return lhs.id.uuidString > rhs.id.uuidString
            } else {
                let lhsDone = lhs.completedAt ?? lhs.updatedAt
                let rhsDone = rhs.completedAt ?? rhs.updatedAt
                if lhsDone != rhsDone {
                    return lhsDone > rhsDone
                }
                return lhs.id.uuidString > rhs.id.uuidString
            }
        }
    }

    public var sortedNotes: [StickyNote] {
        Self.sortNotes(notes)
    }

    public var activeNotes: [StickyNote] {
        sortedNotes.filter { !$0.isCompleted }
    }

    public var completedNotes: [StickyNote] {
        sortedNotes.filter(\.isCompleted)
    }

    public var overdueNotes: [StickyNote] {
        notes.filter(\.isOverdue)
    }

    public var unacknowledgedOverdueNotes: [StickyNote] {
        sortedNotes.filter(\.needsDueAlert)
    }

    public var hasOverdueNotes: Bool {
        notes.contains(where: \.isOverdue)
    }

    /// Ordered onboarding guide notes (`1 -> 2 -> 3`) when present in the store.
    public var onboardingNotes: [StickyNote] {
        notes
            .filter { $0.effectiveOnboardingStep != nil }
            .sorted { ($0.effectiveOnboardingStep ?? 99) < ($1.effectiveOnboardingStep ?? 99) }
    }

    public func completeAllOnboardingNotes() {
        let now = Date()
        var changed = false
        for idx in notes.indices where notes[idx].effectiveOnboardingStep != nil && !notes[idx].isCompleted {
            notes[idx].isCompleted = true
            notes[idx].completedAt = now
            notes[idx].updatedAt = now
            changed = true
        }
        if changed {
            scheduleSave()
        }
    }

    /// Top priority active notes surfaced on the screen-edge title slips (宣纸题签耳).
    public func edgeSlipNotes(limit: Int) -> [StickyNote] {
        guard limit > 0 else { return [] }
        let candidates = notes.filter { !$0.isCompleted && !$0.isEmpty }
        let prioritized = candidates.sorted { lhs, rhs in
            if lhs.isOverdue != rhs.isOverdue { return lhs.isOverdue }
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            if let lDue = lhs.dueAt, let rDue = rhs.dueAt, lDue != rDue {
                return lDue < rDue
            }
            if (lhs.dueAt != nil) != (rhs.dueAt != nil) {
                return lhs.dueAt != nil
            }
            if lhs.createdAt != rhs.createdAt {
                return lhs.createdAt > rhs.createdAt
            }
            return lhs.id.uuidString > rhs.id.uuidString
        }
        return Array(prioritized.prefix(limit))
    }

    public var orderedGroups: [TagGroup] {
        groups.sorted { lhs, rhs in
            if lhs.sortOrder != rhs.sortOrder {
                return lhs.sortOrder < rhs.sortOrder
            }
            return lhs.id < rhs.id
        }
    }

    public var inboxGroup: TagGroup {
        groups.first(where: { $0.id == TagGroup.inboxID || $0.isSystemInbox })
            ?? TagGroup(id: TagGroup.inboxID, name: "拾遗", sealCharacter: "拾", defaultColor: .nongmo, sortOrder: 999, isSystemInbox: true)
    }

    public func group(withID id: String) -> TagGroup? {
        groups.first { $0.id == id }
    }

    public func resolvedGroup(for note: StickyNote) -> TagGroup {
        if let gid = note.groupID, let matched = groups.first(where: { $0.id == gid }) {
            return matched
        }
        if let primaryTag = NoteText.primaryTagName(in: note.content) {
            if let matched = groups.first(where: { grp in
                grp.hashtagAliases.contains { $0.caseInsensitiveCompare(primaryTag) == .orderedSame }
            }) {
                return matched
            }
        }
        return inboxGroup
    }

    public func resolvedGroups(includeEmpty: Bool = true, hideCompleted: Bool = false) -> [ResolvedNoteGroup] {
        var bucket: [String: [StickyNote]] = [:]
        for note in sortedNotes {
            if hideCompleted, note.isCompleted { continue }
            let gid = resolvedGroup(for: note).id
            bucket[gid, default: []].append(note)
        }
        return orderedGroups.compactMap { grp in
            let list = bucket[grp.id] ?? []
            if !includeEmpty && list.isEmpty { return nil }
            return ResolvedNoteGroup(group: grp, notes: list)
        }
    }

    public func notes(matchingFilter filterID: String, hideCompletedInAll: Bool) -> [StickyNote] {
        switch filterID {
        case TagGroup.allFilterID:
            return hideCompletedInAll ? activeNotes : sortedNotes
        case TagGroup.completedFilterID:
            return completedNotes
        default:
            return sortedNotes.filter { note in
                guard resolvedGroup(for: note).id == filterID else { return false }
                return hideCompletedInAll ? !note.isCompleted : true
            }
        }
    }

    public func note(with id: UUID) -> StickyNote? {
        notes.first { $0.id == id }
    }

    // MARK: - Note Mutations

    @discardableResult
    public func addNote(
        content: String = "",
        groupID: String? = nil,
        color: NoteColor? = nil,
        createdAt: Date = Date()
    ) -> StickyNote {
        let resolvedColor: NoteColor
        if let color {
            resolvedColor = color
        } else if let groupID, let grp = group(withID: groupID) {
            resolvedColor = grp.defaultColor
        } else if let tagName = NoteText.primaryTagName(in: content),
                  let grp = groups.first(where: { g in
                      g.hashtagAliases.contains { $0.caseInsensitiveCompare(tagName) == .orderedSame }
                  }) {
            resolvedColor = grp.defaultColor
        } else {
            resolvedColor = randomWashColor()
        }

        let note = StickyNote(
            content: content,
            color: resolvedColor,
            groupID: groupID,
            createdAt: createdAt,
            updatedAt: createdAt
        )
        notes.insert(note, at: 0)
        scheduleSave()
        return note
    }

    private func randomWashColor() -> NoteColor {
        let used = Set(notes.prefix(5).map(\.color))
        let unused = NoteColor.allCases.filter { !used.contains($0) }
        return (unused.isEmpty ? NoteColor.allCases : unused).randomElement() ?? .yuanshan
    }

    public func updateContent(id: UUID, content: String) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].content != content else { return }
        notes[index].content = content
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    public func beginDraft(id: UUID) {
        guard note(with: id) != nil else { return }
        draftIDs.insert(id)
    }

    public func finishDraft(id: UUID) {
        guard draftIDs.contains(id) else { return }
        discardIfEmpty(id: id)
        draftIDs.remove(id)
        saveNow()
    }

    public func setColor(id: UUID, color: NoteColor) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].color != color else { return }
        notes[index].color = color
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    public func setGroup(id: UUID, groupID: String, adoptGroupColor: Bool = false) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let currentResolved = resolvedGroup(for: notes[index]).id
        guard currentResolved != groupID || notes[index].groupID != groupID else { return }
        notes[index].groupID = groupID
        if adoptGroupColor, let grp = group(withID: groupID) {
            notes[index].color = grp.defaultColor
        }
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    public func togglePin(id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].isPinned.toggle()
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    public func toggleComplete(id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let next = !notes[index].isCompleted
        notes[index].isCompleted = next
        notes[index].completedAt = next ? Date() : nil
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    public func setCompleted(id: UUID, completed: Bool) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].isCompleted != completed else { return }
        notes[index].isCompleted = completed
        notes[index].completedAt = completed ? Date() : nil
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    @discardableResult
    public func clearCompleted() -> [StickyNote] {
        let removed = notes.filter(\.isCompleted)
        guard !removed.isEmpty else { return [] }
        for item in removed { draftIDs.remove(item.id) }
        notes.removeAll(where: \.isCompleted)
        saveNow()
        return removed
    }

    public func setDueDate(id: UUID, dueAt: Date?) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].dueAt = dueAt
        notes[index].dueAcknowledgedAt = nil
        notes[index].updatedAt = Date()
        scheduleSave()
    }

    public func acknowledgeDue(id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].dueAcknowledgedAt = Date()
        scheduleSave()
    }

    public func delete(id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        draftIDs.remove(id)
        notes.removeAll { $0.id == id }
        scheduleSave()
    }

    public func restore(_ note: StickyNote) {
        guard !notes.contains(where: { $0.id == note.id }) else { return }
        notes.append(note)
        scheduleSave()
    }

    public func discardIfEmpty(id: UUID) {
        guard let note = note(with: id), note.isEmpty else { return }
        delete(id: id)
    }

    // MARK: - TagGroup Management

    @discardableResult
    public func addGroup(
        name: String,
        sealCharacter: String,
        defaultColor: NoteColor = .yuanshan
    ) -> TagGroup {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = trimmedName.isEmpty ? "新卷" : trimmedName
        let nextOrder = (groups.map(\.sortOrder).max() ?? 0) + 1
        let group = TagGroup(
            name: finalName,
            sealCharacter: sealCharacter,
            defaultColor: defaultColor,
            sortOrder: nextOrder,
            isSystemInbox: false
        )
        groups.append(group)
        normalizeGroupOrders()
        saveNow()
        return group
    }

    public func updateGroup(
        id: String,
        name: String,
        sealCharacter: String,
        defaultColor: NoteColor
    ) {
        guard let idx = groups.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            groups[idx].name = trimmed
        }
        let seal = sealCharacter.trimmingCharacters(in: .whitespacesAndNewlines)
        groups[idx].sealCharacter = seal.isEmpty ? String(groups[idx].name.prefix(1)) : String(seal.prefix(1))
        groups[idx].defaultColor = defaultColor
        saveNow()
    }

    public func moveGroup(id: String, offset: Int) {
        var ordered = orderedGroups
        guard let currentIndex = ordered.firstIndex(where: { $0.id == id }) else { return }
        let targetIndex = min(max(0, currentIndex + offset), ordered.count - 1)
        guard targetIndex != currentIndex else { return }
        let item = ordered.remove(at: currentIndex)
        ordered.insert(item, at: targetIndex)
        for (idx, var grp) in ordered.enumerated() {
            grp.sortOrder = idx
            ordered[idx] = grp
        }
        groups = ordered
        saveNow()
    }

    public func deleteGroup(id: String) {
        guard let target = group(withID: id), !target.isSystemInbox, target.id != TagGroup.inboxID else {
            return
        }
        groups.removeAll { $0.id == id }
        for index in notes.indices where notes[index].groupID == id {
            notes[index].groupID = TagGroup.inboxID
        }
        normalizeGroupOrders()
        saveNow()
    }

    private func normalizeGroupOrders() {
        var ordered = orderedGroups
        if !ordered.contains(where: { $0.id == TagGroup.inboxID || $0.isSystemInbox }) {
            ordered.append(
                TagGroup(id: TagGroup.inboxID, name: "拾遗", sealCharacter: "拾", defaultColor: .nongmo, sortOrder: ordered.count, isSystemInbox: true)
            )
        }
        for index in ordered.indices {
            ordered[index].sortOrder = index
        }
        groups = ordered
    }

    // MARK: - Persistence & Disk Sync

    public func reloadFromDiskIfChanged() {
        let manager = FileManager.default
        if manager.fileExists(atPath: groupsFileURL.path),
           let gData = try? Data(contentsOf: groupsFileURL),
           gData != lastKnownGroupsData,
           let freshGroups = try? JSONDecoder().decode([TagGroup].self, from: gData) {
            lastKnownGroupsData = gData
            groups = freshGroups
            normalizeGroupOrders()
        }

        guard manager.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            guard data != lastKnownNotesData else { return }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let fresh = try decoder.decode([StickyNote].self, from: data)
            lastKnownNotesData = data
            let drafts = notes.filter { draftIDs.contains($0.id) }
            let merged = drafts + fresh.filter { !draftIDs.contains($0.id) }
            guard merged != notes else { return }
            saveTask?.cancel()
            saveTask = nil
            notes = merged
            if !drafts.isEmpty { scheduleSave() }
        } catch {
            NSLog("FuJian: could not reload externally changed notes: \(error.localizedDescription)")
        }
    }

    public func saveNow() {
        saveTask?.cancel()
        saveTask = nil

        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601

            let persistedNotes = notes.filter { !draftIDs.contains($0.id) || !$0.isEmpty }
            let notesData = try encoder.encode(persistedNotes)
            try notesData.write(to: fileURL, options: .atomic)
            lastKnownNotesData = notesData

            let groupsData = try encoder.encode(orderedGroups)
            try groupsData.write(to: groupsFileURL, options: .atomic)
            lastKnownGroupsData = groupsData
        } catch {
            NSLog("FuJian: could not save store: \(error.localizedDescription)")
        }
    }

    private func load() {
        let manager = FileManager.default
        if manager.fileExists(atPath: groupsFileURL.path),
           let gData = try? Data(contentsOf: groupsFileURL),
           let decodedGroups = try? JSONDecoder().decode([TagGroup].self, from: gData),
           !decodedGroups.isEmpty {
            groups = decodedGroups
            lastKnownGroupsData = gData
        } else {
            groups = TagGroup.defaultGroups()
        }
        normalizeGroupOrders()

        guard manager.fileExists(atPath: fileURL.path) else {
            notes = seedIfMissing ? Self.welcomeNotes() : []
            saveNow()
            return
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            notes = try decoder.decode([StickyNote].self, from: data)
            lastKnownNotesData = data
        } catch {
            NSLog("FuJian: could not read notes: \(error.localizedDescription)")
            preserveBrokenFile()
            notes = []
            saveNow()
        }
    }

    private func preserveBrokenFile() {
        let backup = fileURL
            .deletingPathExtension()
            .appendingPathExtension("broken-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.copyItem(at: fileURL, to: backup)
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    nonisolated public static func welcomeNotes(now: Date = Date()) -> [StickyNote] {
        [
            StickyNote(
                content: "欢迎展阅「浮笺」山水笺匣\n屏幕边缘露出的微签可速览要事，鼠标悬停即单展预览；顶部菜单栏左键直达历史总览，右键打开快捷面板。",
                color: .yuanshan,
                groupID: "work",
                isPinned: true,
                createdAt: now,
                updatedAt: now,
                onboardingStep: 1
            ),
            StickyNote(
                content: "一键落印「已毕」\n点击卡片右上角「完结」或下方「下一步」即可盖上朱砂闲章沉底归卷，无需删除便笺。",
                color: .qianjiang,
                groupID: "todo",
                createdAt: now.addingTimeInterval(-60),
                updatedAt: now.addingTimeInterval(-60),
                onboardingStep: 2
            ),
            StickyNote(
                content: "随手记自动归入「拾遗」\n支持直接粘贴 Markdown 自动排版与 ⌘V 贴图；按 ⌘⇧Space 研墨题新笺，按 ⌃⌥Space 展卷或收卷。",
                color: .shilv,
                groupID: "idea",
                createdAt: now.addingTimeInterval(-120),
                updatedAt: now.addingTimeInterval(-120),
                onboardingStep: 3
            )
        ]
    }
}
