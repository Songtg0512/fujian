import Foundation

/// Six traditional Shanshui ink-and-mineral washes on raw Xuan paper.
public enum NoteColor: String, Codable, CaseIterable, Sendable {
    case nongmo     // 松烟纯墨
    case yuanshan   // 远山青黛
    case huaqing    // 寒林花青
    case shilv      // 烟竹石绿
    case qianjiang  // 富春浅绛
    case sumo       // 宿墨云灰

    public var displayName: String {
        switch self {
        case .nongmo: return "松烟纯墨"
        case .yuanshan: return "远山青黛"
        case .huaqing: return "寒林花青"
        case .shilv: return "烟竹石绿"
        case .qianjiang: return "富春浅绛"
        case .sumo: return "宿墨云灰"
        }
    }

    public func displayName(for style: VisualStyle, animeMode: AnimeThemeMode = .kawaii) -> String {
        guard style == .anime else { return displayName }
        switch (animeMode, self) {
        case (.kawaii, .nongmo): return "焦糖可可"
        case (.kawaii, .yuanshan): return "晴空奶蓝"
        case (.kawaii, .huaqing): return "海盐汽水"
        case (.kawaii, .shilv): return "薄荷抹茶"
        case (.kawaii, .qianjiang): return "草莓奶昔"
        case (.kawaii, .sumo): return "芋泥波波"

        case (.manga, .nongmo): return "原稿纯黑"
        case (.manga, .yuanshan): return "闪电天青"
        case (.manga, .huaqing): return "少年电蓝"
        case (.manga, .shilv): return "奇袭薄荷"
        case (.manga, .qianjiang): return "热血绯红"
        case (.manga, .sumo): return "星漫紫灰"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if let exact = NoteColor(rawValue: raw) {
            self = exact
            return
        }
        switch raw {
        case "cream": self = .nongmo
        case "sky": self = .huaqing
        case "sage": self = .shilv
        case "apricot", "rose", "kraft": self = .qianjiang
        case "lilac": self = .yuanshan
        default: self = .yuanshan
        }
    }
}

public struct StickyNote: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var content: String
    public var color: NoteColor
    public var groupID: String?
    public var isPinned: Bool
    public var isCompleted: Bool
    public var completedAt: Date?
    public var createdAt: Date
    public var updatedAt: Date
    public var dueAt: Date?
    public var dueAcknowledgedAt: Date?
    public var onboardingStep: Int?

    public init(
        id: UUID = UUID(),
        content: String = "",
        color: NoteColor = .yuanshan,
        groupID: String? = nil,
        isPinned: Bool = false,
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        dueAt: Date? = nil,
        dueAcknowledgedAt: Date? = nil,
        onboardingStep: Int? = nil
    ) {
        self.id = id
        self.content = content
        self.color = color
        self.groupID = groupID
        self.isPinned = isPinned
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.dueAt = dueAt
        self.dueAcknowledgedAt = dueAcknowledgedAt
        self.onboardingStep = onboardingStep
    }

    enum CodingKeys: String, CodingKey {
        case id, content, color, groupID, isPinned, isCompleted, completedAt, createdAt, updatedAt, dueAt, dueAcknowledgedAt, onboardingStep
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        content = try container.decodeIfPresent(String.self, forKey: .content) ?? ""
        color = try container.decodeIfPresent(NoteColor.self, forKey: .color) ?? .yuanshan
        groupID = try container.decodeIfPresent(String.self, forKey: .groupID)
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
        let now = Date()
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? now
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
        dueAt = try container.decodeIfPresent(Date.self, forKey: .dueAt)
        dueAcknowledgedAt = try container.decodeIfPresent(Date.self, forKey: .dueAcknowledgedAt)
        onboardingStep = try container.decodeIfPresent(Int.self, forKey: .onboardingStep)
    }

    /// Recognizes explicit `onboardingStep` or legacy seeded welcome notes by title.
    public var effectiveOnboardingStep: Int? {
        if let onboardingStep {
            return onboardingStep
        }
        switch title {
        case "欢迎展阅「浮笺」山水笺匣":
            return 1
        case "一键落印「已毕」":
            return 2
        case "随手记自动归入「拾遗」", "Markdown 富文本与贴图":
            return 3
        default:
            return nil
        }
    }

    public var title: String {
        NoteText.title(from: content)
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }
        if hasImages {
            return "图片便笺"
        }
        return "空白宣笺"
    }

    public var imageReferences: [NoteImageRef] {
        NoteText.imageReferences(in: content)
    }

    public var hasImages: Bool {
        !imageReferences.isEmpty
    }

    /// Concise title used on the edge title slip (宣纸题签耳).
    public var slipTitle: String {
        let base = displayTitle
        if base.count <= 10 { return base }
        return String(base.prefix(10)) + "…"
    }

    public var excerpt: String {
        NoteText.excerpt(from: content)
    }

    /// Clean body lines beneath the title line for structured card typography.
    public var cardBodyText: String {
        NoteText.bodyDisplayText(from: content)
    }

    public var displayText: String {
        NoteText.displayText(from: content)
    }

    public var plainText: String {
        NoteText.plainText(from: content)
    }

    public var isEmpty: Bool {
        content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Completed notes are settled (`已毕`) and no longer trigger overdue alerts.
    public var isOverdue: Bool {
        guard !isCompleted, let dueAt else { return false }
        return dueAt <= Date()
    }

    /// True when the note has reached its due time and has not yet been acknowledged for the current `dueAt`.
    public var needsDueAlert: Bool {
        guard !isCompleted, let dueAt, dueAt <= Date() else { return false }
        if let ack = dueAcknowledgedAt, ack >= dueAt {
            return false
        }
        return true
    }

    public var isEmptyIgnoringTags: Bool {
        NoteText.isEffectivelyEmpty(content)
    }

    public var hasDueDate: Bool {
        dueAt != nil
    }
}

public struct NoteImageRef: Identifiable, Equatable, Sendable {
    public let id: String
    public let alt: String
    public let path: String
    public let markdownToken: String

    public init(id: String, alt: String, path: String, markdownToken: String) {
        self.id = id
        self.alt = alt
        self.path = path
        self.markdownToken = markdownToken
    }
}

public enum NoteLineKind: Equatable, Sendable {
    case heading(Int)
    case checkbox(Bool)
    case bullet
    case numbered(String)
    case quote
    case code
    case image(alt: String, path: String)
    case divider
    case empty
    case text
}

public struct NoteLine: Identifiable, Equatable, Sendable {
    public let id: Int
    public let kind: NoteLineKind
    public let text: String

    public init(id: Int, kind: NoteLineKind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }
}

public enum NoteText {
    public static func lines(from content: String) -> [NoteLine] {
        let rawLines = content.components(separatedBy: .newlines)
        var result: [NoteLine] = []
        var inCodeBlock = false

        for (index, raw) in rawLines.enumerated() {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                inCodeBlock.toggle()
                continue
            }
            if inCodeBlock {
                result.append(NoteLine(id: index, kind: .code, text: raw))
                continue
            }
            if trimmed.isEmpty {
                if result.last?.kind != .empty {
                    result.append(NoteLine(id: index, kind: .empty, text: ""))
                }
                continue
            }
            if let heading = headingParts(trimmed) {
                result.append(NoteLine(id: index, kind: .heading(heading.level), text: heading.text))
                continue
            }
            if isDivider(trimmed) {
                result.append(NoteLine(id: index, kind: .divider, text: ""))
                continue
            }
            if let img = standaloneImageParts(trimmed) {
                result.append(NoteLine(id: index, kind: .image(alt: img.alt, path: img.path), text: img.alt))
                continue
            }
            if let checkbox = checkboxParts(trimmed) {
                result.append(NoteLine(id: index, kind: .checkbox(checkbox.checked), text: checkbox.text))
                continue
            }
            if let numbered = numberedParts(trimmed) {
                result.append(NoteLine(id: index, kind: .numbered(numbered.prefix), text: numbered.text))
                continue
            }
            if let bullet = bulletText(trimmed) {
                result.append(NoteLine(id: index, kind: .bullet, text: bullet))
                continue
            }
            if trimmed.hasPrefix(">") {
                let text = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                result.append(NoteLine(id: index, kind: .quote, text: text))
                continue
            }
            result.append(NoteLine(id: index, kind: .text, text: trimmed))
        }

        while result.last?.kind == .empty {
            result.removeLast()
        }
        return result
    }

    private static func isMeaningfulContentLine(_ line: NoteLine) -> Bool {
        guard line.kind != .empty, line.kind != .divider else { return false }
        switch line.kind {
        case .image:
            return false
        case .text, .bullet, .numbered, .quote:
            return !isOnlyTags(line.text) && !cleanInline(line.text).isEmpty
        default:
            return !cleanInline(line.text).isEmpty
        }
    }

    public static func title(from content: String) -> String {
        let parsed = lines(from: content)
        if let first = parsed.first(where: isMeaningfulContentLine) {
            return cleanInline(first.text)
        }
        if let fallback = parsed.first(where: {
            if case .image = $0.kind { return false }
            return $0.kind != .empty && $0.kind != .divider && !cleanInline($0.text).isEmpty
        }) {
            return cleanInline(fallback.text)
        }
        return ""
    }

    public static func bodyLines(from content: String) -> [NoteLine] {
        let all = lines(from: content)
        guard let titleIndex = all.firstIndex(where: isMeaningfulContentLine) else {
            return all.filter { $0.kind != .empty }
        }
        var body = Array(all.dropFirst(titleIndex + 1))
        while body.first?.kind == .empty { body.removeFirst() }
        return body
    }

    public static func bodyLinesForDisplay(from content: String) -> [NoteLine] {
        var result = bodyLines(from: content).filter { line in
            switch line.kind {
            case .text, .bullet, .numbered, .quote:
                return !isOnlyTags(line.text)
            default:
                return true
            }
        }
        while result.last?.kind == .empty { result.removeLast() }
        return result
    }

    public static func bodyDisplayText(from content: String) -> String {
        var output: [String] = []
        for line in bodyLinesForDisplay(from: content) {
            switch line.kind {
            case .heading, .text, .quote:
                let cleaned = cleanInline(line.text)
                if !cleaned.isEmpty { output.append(cleaned) }
            case .checkbox(let checked):
                output.append((checked ? "☑ " : "☐ ") + cleanInline(line.text))
            case .bullet:
                output.append("• " + cleanInline(line.text))
            case .numbered(let prefix):
                output.append("\(prefix) " + cleanInline(line.text))
            case .image(let alt, _):
                let label = alt.trimmingCharacters(in: .whitespacesAndNewlines)
                output.append(label.isEmpty || label == "图片" || label == "插图" ? "[图片]" : "[图片: \(label)]")
            case .divider, .empty:
                continue
            case .code:
                output.append(line.text)
            }
        }
        return output.joined(separator: "\n")
    }

    public static func excerpt(from content: String) -> String {
        guard let first = bodyLinesForDisplay(from: content).first(where: {
            $0.kind != .empty && $0.kind != .divider
        }) else {
            return ""
        }
        return cleanInline(first.text)
    }

    public static func plainText(from content: String) -> String {
        let normalized = content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")
        var output: [String] = []
        var inCodeBlock = false

        for raw in rawLines {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                inCodeBlock.toggle()
                continue
            }
            if inCodeBlock {
                output.append(raw)
                continue
            }
            if trimmed.isEmpty {
                output.append("")
                continue
            }
            if let heading = headingParts(trimmed) {
                output.append(cleanInline(heading.text))
                continue
            }
            if isDivider(trimmed) {
                output.append("")
                continue
            }
            if let checkbox = checkboxParts(trimmed) {
                output.append((checkbox.checked ? "☑ " : "☐ ") + cleanInline(checkbox.text))
                continue
            }
            if let bullet = bulletText(trimmed) {
                output.append("• " + cleanInline(bullet))
                continue
            }
            if trimmed.hasPrefix(">") {
                output.append(cleanInline(String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)))
                continue
            }
            output.append(cleanInline(trimmed))
        }

        while output.first == "" { output.removeFirst() }
        while output.last == "" { output.removeLast() }
        return output.joined(separator: "\n")
    }

    public static func displayText(from content: String) -> String {
        var output: [String] = []
        for line in lines(from: content) {
            switch line.kind {
            case .heading, .text, .quote:
                guard !isOnlyTags(line.text) else { continue }
                output.append(cleanInline(line.text))
            case .checkbox(let checked):
                output.append((checked ? "☑ " : "☐ ") + cleanInline(line.text))
            case .bullet:
                guard !isOnlyTags(line.text) else { continue }
                output.append("• " + cleanInline(line.text))
            case .numbered(let prefix):
                guard !isOnlyTags(line.text) else { continue }
                output.append("\(prefix) " + cleanInline(line.text))
            case .image(let alt, _):
                let label = alt.trimmingCharacters(in: .whitespacesAndNewlines)
                output.append(label.isEmpty ? "[图片]" : "[图片: \(label)]")
            case .divider, .empty:
                output.append("")
            case .code:
                output.append(line.text)
            }
        }
        while output.first == "" { output.removeFirst() }
        while output.last == "" { output.removeLast() }
        var collapsed: [String] = []
        for line in output {
            if line.isEmpty, collapsed.last?.isEmpty == true { continue }
            collapsed.append(line)
        }
        return collapsed.joined(separator: "\n")
    }

    public static func isOnlyTags(_ text: String) -> Bool {
        let found = tags(in: text)
        guard !found.isEmpty else { return false }
        var remainder = text
        for tag in found {
            remainder = remainder.replacingOccurrences(of: tag, with: "")
        }
        return remainder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public static func cleanInline(_ value: String) -> String {
        var text = value
        let replacements: [(String, String)] = [
            ("!\\[([^\\]]*)\\]\\([^)]*\\)", "$1"),
            ("\\[([^\\]]+)\\]\\([^)]*\\)", "$1"),
            ("`([^`]*)`", "$1"),
            ("\\*\\*([^*]+)\\*\\*", "$1"),
            ("__([^_]+)__", "$1"),
            ("\\*([^*]+)\\*", "$1"),
            ("_([^_]+)_", "$1"),
            ("~~([^~]+)~~", "$1"),
            ("^#{1,6}\\s+", ""),
            ("^>\\s*", "")
        ]
        for (pattern, template) in replacements {
            text = text.replacingOccurrences(of: pattern, with: template, options: .regularExpression)
        }
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func tags(in content: String) -> [String] {
        var seen = Set<String>()
        var tags: [String] = []
        for match in hashtagMatches(in: content) {
            let key = match.token.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            tags.append("#" + match.token)
        }
        return tags
    }

    public static func primaryTag(in content: String) -> String? {
        tags(in: content).first
    }

    public static func primaryTagName(in content: String) -> String? {
        primaryTag(in: content).map { String($0.dropFirst()) }
    }

    public static func isEffectivelyEmpty(_ content: String) -> Bool {
        var text = content
        for tag in tags(in: content) {
            text = text.replacingOccurrences(of: tag, with: "")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static let hashtagRegex = try? NSRegularExpression(
        pattern: "#[\\p{L}\\p{N}_\\-]{1,32}"
    )

    private static func hashtagMatches(in content: String) -> [(range: NSRange, token: String)] {
        guard let regex = hashtagRegex else { return [] }
        let text = content as NSString
        let range = NSRange(location: 0, length: text.length)
        return regex.matches(in: content, range: range).compactMap { match in
            let token = String(text.substring(with: match.range).dropFirst())
            guard !isHexColor(token) else { return nil }
            return (match.range, token)
        }
    }

    private static func isHexColor(_ token: String) -> Bool {
        let isHex = token.range(of: "^[0-9A-Fa-f]{3,8}$", options: .regularExpression) != nil
        return isHex && token.contains(where: \.isNumber)
    }

    private static func headingParts(_ line: String) -> (level: Int, text: String)? {
        var level = 0
        for character in line {
            if character == "#" { level += 1 } else { break }
        }
        guard level > 0, level <= 6 else { return nil }
        let rest = line.dropFirst(level)
        guard rest.hasPrefix(" ") else { return nil }
        return (level, String(rest).trimmingCharacters(in: .whitespaces))
    }

    private static func checkboxParts(_ line: String) -> (checked: Bool, text: String)? {
        for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
            let rest = line.dropFirst(marker.count)
            guard rest.hasPrefix("["), rest.count >= 4 else { continue }
            let characters = Array(rest)
            guard characters[0] == "[", characters[2] == "]", characters[3] == " " else { continue }
            let state = characters[1]
            guard state == " " || state == "x" || state == "X" else { continue }
            let text = String(characters.dropFirst(4)).trimmingCharacters(in: .whitespaces)
            return (state != " ", text)
        }
        return nil
    }

    private static let imageMarkdownRegex = try? NSRegularExpression(
        pattern: #"!\[([^\]]*)\]\(([^)\s]+)\)"#
    )

    public static func imageReferences(in content: String) -> [NoteImageRef] {
        guard let regex = imageMarkdownRegex else { return [] }
        let ns = content as NSString
        let range = NSRange(location: 0, length: ns.length)
        return regex.matches(in: content, range: range).enumerated().compactMap { idx, match in
            guard match.numberOfRanges >= 3 else { return nil }
            let token = ns.substring(with: match.range)
            let alt = ns.substring(with: match.range(at: 1))
            let rawPath = ns.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !rawPath.isEmpty else { return nil }
            return NoteImageRef(
                id: "\(idx)-\(rawPath)",
                alt: alt,
                path: rawPath,
                markdownToken: token
            )
        }
    }

    public static func toggleCheckbox(in content: String, atLineIndex lineIndex: Int) -> String {
        var rawLines = content.components(separatedBy: "\n")
        guard rawLines.indices.contains(lineIndex) else { return content }
        let line = rawLines[lineIndex]
        if let r = line.range(of: "[ ] ") {
            rawLines[lineIndex].replaceSubrange(r, with: "[x] ")
        } else if let r = line.range(of: "[x] ") {
            rawLines[lineIndex].replaceSubrange(r, with: "[ ] ")
        } else if let r = line.range(of: "[X] ") {
            rawLines[lineIndex].replaceSubrange(r, with: "[ ] ")
        }
        return rawLines.joined(separator: "\n")
    }

    private static func standaloneImageParts(_ line: String) -> (alt: String, path: String)? {
        guard let regex = imageMarkdownRegex else { return nil }
        let ns = line as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard let match = regex.firstMatch(in: line, range: full),
              match.range.location == 0,
              match.range.length == ns.length,
              match.numberOfRanges >= 3 else {
            return nil
        }
        let alt = ns.substring(with: match.range(at: 1))
        let path = ns.substring(with: match.range(at: 2))
        return (alt, path)
    }

    private static func numberedParts(_ line: String) -> (prefix: String, text: String)? {
        guard let range = line.range(of: #"^\d{1,3}\.\s+"#, options: .regularExpression) else {
            return nil
        }
        let prefix = String(line[..<range.upperBound]).trimmingCharacters(in: .whitespaces)
        let text = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        return (prefix, text)
    }

    private static func bulletText(_ line: String) -> String? {
        for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
            return String(line.dropFirst(marker.count)).trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    private static func isDivider(_ line: String) -> Bool {
        let compact = line.replacingOccurrences(of: " ", with: "")
        return compact == "---" || compact == "***" || compact == "___"
    }
}
