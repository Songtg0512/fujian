import Foundation

/// Explicit scroll/category group (卷宗) for organizing sticky notes.
/// Untagged notes automatically settle into the system `inbox` ("拾遗") group.
public struct TagGroup: Identifiable, Codable, Equatable, Sendable {
    public static let inboxID = "inbox"
    public static let allFilterID = "__all__"
    public static let completedFilterID = "__done__"

    public var id: String
    public var name: String
    public var sealCharacter: String
    public var defaultColor: NoteColor
    public var sortOrder: Int
    public var isSystemInbox: Bool

    public init(
        id: String = UUID().uuidString.lowercased(),
        name: String,
        sealCharacter: String,
        defaultColor: NoteColor = .yuanshan,
        sortOrder: Int = 0,
        isSystemInbox: Bool = false
    ) {
        self.id = id
        self.name = name
        let trimmedSeal = sealCharacter.trimmingCharacters(in: .whitespacesAndNewlines)
        self.sealCharacter = trimmedSeal.isEmpty
            ? String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1))
            : String(trimmedSeal.prefix(1))
        self.defaultColor = defaultColor
        self.sortOrder = sortOrder
        self.isSystemInbox = isSystemInbox
    }

    public static func defaultGroups() -> [TagGroup] {
        [
            TagGroup(id: "work", name: "案头", sealCharacter: "砚", defaultColor: .yuanshan, sortOrder: 0),
            TagGroup(id: "todo", name: "待办", sealCharacter: "急", defaultColor: .qianjiang, sortOrder: 1),
            TagGroup(id: "idea", name: "灵感", sealCharacter: "竹", defaultColor: .shilv, sortOrder: 2),
            TagGroup(id: inboxID, name: "拾遗", sealCharacter: "拾", defaultColor: .nongmo, sortOrder: 3, isSystemInbox: true)
        ]
    }
}

public struct ResolvedNoteGroup: Identifiable, Equatable, Sendable {
    public let group: TagGroup
    public let notes: [StickyNote]

    public var id: String { group.id }
    public var activeCount: Int { notes.filter { !$0.isCompleted }.count }
    public var completedCount: Int { notes.filter(\.isCompleted).count }
    public var hasOverdue: Bool { notes.contains(where: \.isOverdue) }

    public init(group: TagGroup, notes: [StickyNote]) {
        self.group = group
        self.notes = notes
    }
}
