import Darwin
import Foundation
import FuJianCore

struct DueUpdate {
    var isSet: Bool
    var value: Date?

    static let unchanged = DueUpdate(isSet: false, value: nil)
}

/// Headless CLI client sharing the same atomic JSON store and sidecar file lock as FuJian.app.
struct NoteService {
    let fileURL: URL
    let groupsFileURL: URL

    init(fileURL: URL? = nil) {
        let resolved: URL
        if let fileURL {
            resolved = fileURL
        } else if let path = ProcessInfo.processInfo.environment["FUJIAN_DATA_FILE"], !path.isEmpty {
            resolved = URL(fileURLWithPath: path)
        } else {
            resolved = NoteStore.defaultFileURL()
        }
        self.fileURL = resolved
        self.groupsFileURL = resolved
            .deletingLastPathComponent()
            .appendingPathComponent("groups.json")
    }

    func loadNotes() throws -> [StickyNote] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode([StickyNote].self, from: data)
    }

    func loadGroups() -> [TagGroup] {
        if FileManager.default.fileExists(atPath: groupsFileURL.path),
           let data = try? Data(contentsOf: groupsFileURL),
           let groups = try? JSONDecoder().decode([TagGroup].self, from: data),
           !groups.isEmpty {
            return groups.sorted { $0.sortOrder < $1.sortOrder }
        }
        return TagGroup.defaultGroups()
    }

    private func saveNotes(_ notes: [StickyNote]) throws {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(notes)
        try data.write(to: fileURL, options: .atomic)
    }

    func allNotes() throws -> [StickyNote] {
        NoteStore.sortNotes(try loadNotes())
    }

    func note(id: UUID) throws -> StickyNote? {
        try loadNotes().first { $0.id == id }
    }

    func resolvedGroup(for note: StickyNote, among groups: [TagGroup]) -> TagGroup {
        if let gid = note.groupID, let matched = groups.first(where: { $0.id == gid }) {
            return matched
        }
        if let tagName = NoteText.primaryTagName(in: note.content),
           let matched = groups.first(where: {
               $0.name.caseInsensitiveCompare(tagName) == .orderedSame
                   || $0.id.caseInsensitiveCompare(tagName) == .orderedSame
           }) {
            return matched
        }
        return groups.first(where: { $0.id == TagGroup.inboxID || $0.isSystemInbox })
            ?? TagGroup(id: TagGroup.inboxID, name: "拾遗", sealCharacter: "拾", defaultColor: .nongmo, sortOrder: 99, isSystemInbox: true)
    }

    func groups() throws -> [ResolvedNoteGroup] {
        let notes = try allNotes()
        let defined = loadGroups()
        var buckets: [String: [StickyNote]] = [:]
        for note in notes {
            let gid = resolvedGroup(for: note, among: defined).id
            buckets[gid, default: []].append(note)
        }
        return defined.map { grp in
            ResolvedNoteGroup(group: grp, notes: buckets[grp.id] ?? [])
        }
    }

    func search(_ query: String) throws -> [StickyNote] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return try allNotes() }
        let defined = loadGroups()
        return try allNotes().filter { note in
            let grp = resolvedGroup(for: note, among: defined)
            return note.content.localizedCaseInsensitiveContains(needle)
                || note.displayTitle.localizedCaseInsensitiveContains(needle)
                || grp.name.localizedCaseInsensitiveContains(needle)
                || NoteText.tags(in: note.content).contains { $0.localizedCaseInsensitiveContains(needle) }
        }
    }

    @discardableResult
    func create(
        content: String,
        groupID: String? = nil,
        color: NoteColor? = nil,
        dueAt: Date? = nil,
        pinned: Bool = false
    ) throws -> StickyNote {
        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ServiceError.invalidArguments("`content` must contain non-whitespace text.")
        }
        let defined = loadGroups()
        return try mutate { notes in
            let now = Date()
            let chosenColor: NoteColor
            if let color {
                chosenColor = color
            } else if let groupID, let grp = defined.first(where: { $0.id == groupID }) {
                chosenColor = grp.defaultColor
            } else {
                chosenColor = .yuanshan
            }
            let note = StickyNote(
                content: content,
                color: chosenColor,
                groupID: groupID,
                isPinned: pinned,
                isCompleted: false,
                createdAt: now,
                updatedAt: now,
                dueAt: dueAt
            )
            notes.insert(note, at: 0)
            return note
        }
    }

    @discardableResult
    func update(
        id: UUID,
        content: String? = nil,
        groupID: String? = nil,
        color: NoteColor? = nil,
        pinned: Bool? = nil,
        completed: Bool? = nil,
        due: DueUpdate = .unchanged
    ) throws -> StickyNote {
        try mutate { notes in
            guard let index = notes.firstIndex(where: { $0.id == id }) else {
                throw ServiceError.noteNotFound
            }
            if let content { notes[index].content = content }
            if let groupID { notes[index].groupID = groupID }
            if let color { notes[index].color = color }
            if let pinned { notes[index].isPinned = pinned }
            if let completed, notes[index].isCompleted != completed {
                notes[index].isCompleted = completed
                notes[index].completedAt = completed ? Date() : nil
            }
            if due.isSet {
                notes[index].dueAt = due.value
                notes[index].dueAcknowledgedAt = nil
            }
            notes[index].updatedAt = Date()
            return notes[index]
        }
    }

    @discardableResult
    func delete(id: UUID) throws -> StickyNote {
        try mutate { notes in
            guard let index = notes.firstIndex(where: { $0.id == id }) else {
                throw ServiceError.noteNotFound
            }
            return notes.remove(at: index)
        }
    }

    private func mutate<T>(_ change: (inout [StickyNote]) throws -> T) throws -> T {
        try FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let descriptor = open(fileURL.appendingPathExtension("lock").path, O_CREAT | O_RDWR, 0o600)
        guard descriptor >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        defer { flock(descriptor, LOCK_UN) }
        var notes = try loadNotes()
        let result = try change(&notes)
        try saveNotes(notes)
        return result
    }
}

enum ServiceError: LocalizedError {
    case noteNotFound
    case invalidArguments(String)

    var errorDescription: String? {
        switch self {
        case .noteNotFound:
            return "No note with that id exists."
        case .invalidArguments(let message):
            return message
        }
    }
}
