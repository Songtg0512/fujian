import CoreFoundation
import Foundation
import FuJianCore

enum Command: String, CaseIterable {
    case listNotes = "list_notes"
    case listGroups = "list_groups"
    case getNote = "get_note"
    case createNote = "create_note"
    case updateNote = "update_note"
    case completeNote = "complete_note"
    case deleteNote = "delete_note"
    case searchNotes = "search_notes"

    var fields: Set<String> {
        switch self {
        case .listNotes, .listGroups:
            return []
        case .getNote, .deleteNote:
            return ["id"]
        case .searchNotes:
            return ["query"]
        case .createNote:
            return ["content", "groupID", "color", "pinned", "dueAt"]
        case .updateNote:
            return ["id", "content", "groupID", "color", "pinned", "completed", "dueAt"]
        case .completeNote:
            return ["id", "completed"]
        }
    }
}

struct NotesCLI {
    let service = NoteService()
    private let outputDateFormatter = ISO8601DateFormatter()

    func run(_ command: Command, input: [String: Any]) throws -> Any {
        let unknown = Set(input.keys).subtracting(command.fields)
        guard unknown.isEmpty else {
            throw ServiceError.invalidArguments("Unknown fields: \(unknown.sorted().joined(separator: ", "))")
        }
        let groups = service.loadGroups()
        switch command {
        case .listNotes:
            return try notesResult(service.allNotes(), groups: groups)
        case .listGroups:
            let resolved = try service.groups().map { item -> [String: Any] in
                [
                    "id": item.group.id,
                    "name": item.group.name,
                    "seal": item.group.sealCharacter,
                    "color": item.group.defaultColor.rawValue,
                    "count": item.notes.count,
                    "activeCount": item.activeCount,
                    "completedCount": item.completedCount,
                    "noteIDs": item.notes.map { $0.id.uuidString }
                ]
            }
            return ["count": resolved.count, "groups": resolved]
        case .getNote:
            guard let note = try service.note(id: noteID(input)) else {
                throw ServiceError.noteNotFound
            }
            return noteDictionary(note, groups: groups)
        case .searchNotes:
            return try notesResult(service.search(requiredString("query", input)), groups: groups)
        case .createNote:
            let note = try service.create(
                content: requiredString("content", input),
                groupID: optionalString("groupID", input),
                color: try noteColor(input),
                dueAt: try dueDate(input),
                pinned: try boolean("pinned", input) ?? false
            )
            return noteDictionary(note, groups: groups)
        case .updateNote:
            let note = try service.update(
                id: try noteID(input),
                content: try optionalString("content", input),
                groupID: try optionalString("groupID", input),
                color: try noteColor(input),
                pinned: try boolean("pinned", input),
                completed: try boolean("completed", input),
                due: DueUpdate(isSet: input.keys.contains("dueAt"), value: try dueDate(input))
            )
            return noteDictionary(note, groups: groups)
        case .completeNote:
            let completed = try boolean("completed", input) ?? true
            let note = try service.update(
                id: try noteID(input),
                completed: completed
            )
            return noteDictionary(note, groups: groups)
        case .deleteNote:
            let note = try service.delete(id: try noteID(input))
            return ["deleted": noteDictionary(note, groups: groups)]
        }
    }

    private func requiredString(_ key: String, _ input: [String: Any]) throws -> String {
        guard let value = try optionalString(key, input) else {
            throw ServiceError.invalidArguments("`\(key)` is required.")
        }
        return value
    }

    private func optionalString(_ key: String, _ input: [String: Any]) throws -> String? {
        guard let value = input[key], !(value is NSNull) else { return nil }
        guard let string = value as? String else {
            throw ServiceError.invalidArguments("`\(key)` must be a string.")
        }
        return string
    }

    private func noteColor(_ input: [String: Any]) throws -> NoteColor? {
        guard let raw = try optionalString("color", input) else { return nil }
        guard let parsed = NoteColor(rawValue: raw) else {
            let valid = NoteColor.allCases.map(\.rawValue).joined(separator: ", ")
            throw ServiceError.invalidArguments("`color` must be one of: \(valid).")
        }
        return parsed
    }

    private func boolean(_ key: String, _ input: [String: Any]) throws -> Bool? {
        guard let value = input[key] else { return nil }
        guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
            throw ServiceError.invalidArguments("`\(key)` must be a boolean.")
        }
        return number.boolValue
    }

    private func noteID(_ input: [String: Any]) throws -> UUID {
        guard let id = try UUID(uuidString: requiredString("id", input)) else {
            throw ServiceError.invalidArguments("`id` must be a UUID.")
        }
        return id
    }

    private func dueDate(_ input: [String: Any]) throws -> Date? {
        guard let value = input["dueAt"], !(value is NSNull) else { return nil }
        guard let string = value as? String else {
            throw ServiceError.invalidArguments("`dueAt` must be an ISO-8601 date or null.")
        }
        let formatter = ISO8601DateFormatter()
        for options: ISO8601DateFormatter.Options in [
            [.withInternetDateTime, .withFractionalSeconds],
            [.withInternetDateTime]
        ] {
            formatter.formatOptions = options
            if let date = formatter.date(from: string) { return date }
        }
        throw ServiceError.invalidArguments("`dueAt` must be an ISO-8601 date with a timezone.")
    }

    private func notesResult(_ notes: [StickyNote], groups: [TagGroup]) -> [String: Any] {
        ["count": notes.count, "notes": notes.map { noteDictionary($0, groups: groups) }]
    }

    private func noteDictionary(_ note: StickyNote, groups: [TagGroup]) -> [String: Any] {
        let grp = service.resolvedGroup(for: note, among: groups)
        return [
            "id": note.id.uuidString,
            "content": note.content,
            "title": note.displayTitle,
            "groupID": grp.id,
            "groupName": grp.name,
            "tags": NoteText.tags(in: note.content),
            "color": note.color.rawValue,
            "isPinned": note.isPinned,
            "isCompleted": note.isCompleted,
            "completedAt": note.completedAt.map { outputDateFormatter.string(from: $0) } ?? NSNull(),
            "isOverdue": note.isOverdue,
            "createdAt": outputDateFormatter.string(from: note.createdAt),
            "updatedAt": outputDateFormatter.string(from: note.updatedAt),
            "dueAt": note.dueAt.map { outputDateFormatter.string(from: $0) } ?? NSNull()
        ]
    }
}

func installSkill(at directory: URL) throws -> [String: String] {
    let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL.resolvingSymlinksInPath()
    let source = executable.deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Resources/Skills/fujian/SKILL.md")
    let skill = try Data(contentsOf: source)
    let script = directory.appendingPathComponent("scripts/fujian")
    try FileManager.default.createDirectory(at: script.deletingLastPathComponent(), withIntermediateDirectories: true)
    let quotedPath = "'" + executable.path.replacingOccurrences(of: "'", with: "'\\''") + "'"
    try Data("#!/bin/sh\nexec \(quotedPath) \"$@\"\n".utf8).write(to: script, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
    try skill.write(to: directory.appendingPathComponent("SKILL.md"), options: .atomic)
    return ["skill": directory.path, "executable": executable.path]
}

func emit(_ object: Any, to output: FileHandle = .standardOutput) throws {
    let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
    output.write(data + Data("\n".utf8))
}

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    if arguments == ["--help"] || arguments == ["help"] {
        print("""
        FuJian (浮笺) local notes CLI
        Usage: fujian-cli COMMAND < input.json
        Commands: \(Command.allCases.map(\.rawValue).joined(separator: ", "))
        list_notes and list_groups require no input; other commands accept one JSON object on stdin.
        Install the bundled skill: fujian-cli install-skill /path/to/skills/fujian
        FUJIAN_DATA_FILE overrides the shared note file for isolated tests.
        """)
    } else if arguments.count == 2, arguments[0] == "install-skill" {
        try emit(installSkill(at: URL(fileURLWithPath: arguments[1])))
    } else {
        guard arguments.count == 1, let command = Command(rawValue: arguments[0]) else {
            throw ServiceError.invalidArguments("Unknown command. Run fujian-cli --help.")
        }
        var input: [String: Any] = [:]
        if command != .listNotes && command != .listGroups {
            let object = try JSONSerialization.jsonObject(with: FileHandle.standardInput.readDataToEndOfFile())
            guard let dictionary = object as? [String: Any] else {
                throw ServiceError.invalidArguments("Input must be one JSON object.")
            }
            input = dictionary
        }
        try emit(NotesCLI().run(command, input: input))
    }
} catch {
    try? emit(["error": error.localizedDescription], to: .standardError)
    exit(EXIT_FAILURE)
}
