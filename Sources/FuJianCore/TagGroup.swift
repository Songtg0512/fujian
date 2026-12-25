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

    /// True when this group is one of the 4 system-seeded categories and has not been renamed by the user.
    public var isUnmodifiedBuiltInDefault: Bool {
        switch id {
        case "work": return name == "案头" && sealCharacter == "砚"
        case "todo": return name == "待办" && sealCharacter == "急"
        case "idea": return name == "灵感" && sealCharacter == "竹"
        case Self.inboxID: return name == "拾遗" && sealCharacter == "拾"
        default: return isSystemInbox && name == "拾遗" && sealCharacter == "拾"
        }
    }

    /// Theme-aware category title: adapts the 4 default Shanshui scrolls into cute journal (`萌宠手账`)
    /// or energetic comic (`波普漫画`) categories while preserving any user-customized names.
    public func displayName(for style: VisualStyle, animeMode: AnimeThemeMode = .kawaii) -> String {
        guard style == .anime, isUnmodifiedBuiltInDefault else { return name }
        let key = isSystemInbox ? Self.inboxID : id
        switch (animeMode, key) {
        case (.kawaii, "work"): return "日常"
        case (.kawaii, "todo"): return "打卡"
        case (.kawaii, "idea"): return "脑洞"
        case (.kawaii, Self.inboxID): return "随手贴"

        case (.manga, "work"): return "主线"
        case (.manga, "todo"): return "任务"
        case (.manga, "idea"): return "脑洞"
        case (.manga, Self.inboxID): return "速记"
        default: return name
        }
    }

    /// Theme-aware 1-character badge/seal for tabs, edge chips, and cards.
    public func displaySeal(for style: VisualStyle, animeMode: AnimeThemeMode = .kawaii) -> String {
        guard style == .anime, isUnmodifiedBuiltInDefault else { return sealCharacter }
        let key = isSystemInbox ? Self.inboxID : id
        switch (animeMode, key) {
        case (.kawaii, "work"): return "日"
        case (.kawaii, "todo"): return "卡"
        case (.kawaii, "idea"): return "萌"
        case (.kawaii, Self.inboxID): return "贴"

        case (.manga, "work"): return "主"
        case (.manga, "todo"): return "任"
        case (.manga, "idea"): return "闪"
        case (.manga, Self.inboxID): return "速"
        default: return sealCharacter
        }
    }

    /// All recognized `#hashtag` names across Shanshui, Kawaii, and Manga lexicons for this category.
    public var hashtagAliases: [String] {
        guard isUnmodifiedBuiltInDefault else { return [name, id] }
        let key = isSystemInbox ? Self.inboxID : id
        switch key {
        case "work": return [name, id, "日常", "主线"]
        case "todo": return [name, id, "打卡", "任务"]
        case "idea": return [name, id, "脑洞"]
        case Self.inboxID: return [name, id, "随手贴", "速记", "随手记"]
        default: return [name, id]
        }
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
