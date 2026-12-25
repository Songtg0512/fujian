import AppKit
import FuJianCore
import SwiftUI

private struct TypographyModeKey: EnvironmentKey {
    static let defaultValue: TypographyMode = .songTitlePingBody
}

extension EnvironmentValues {
    var typographyMode: TypographyMode {
        get { self[TypographyModeKey.self] }
        set { self[TypographyModeKey.self] = newValue }
    }
}

/// Clean macOS native Chinese typography ("宋标苹文" by default) with zero eroded bitmap glyphs.
enum FuJianTypography {
    private static let songName = "Songti SC"
    private static let kaiName = "Kaiti SC"
    private static let pingFangSemibold = "PingFangSC-Semibold"
    private static let pingFangRegular = "PingFangSC-Regular"

    static func sealFont(_ size: CGFloat, style: VisualStyle = .shanshui) -> Font {
        if style == .anime {
            return .system(size: size, weight: .heavy, design: .rounded)
        }
        if NSFont(name: songName, size: size) != nil {
            return .custom(songName, size: size).weight(.bold)
        }
        return .system(size: size, weight: .bold, design: .serif)
    }

    static func titleFont(_ size: CGFloat, mode: TypographyMode, weight: Font.Weight = .bold) -> Font {
        switch mode {
        case .songTitlePingBody, .songTi:
            if NSFont(name: songName, size: size) != nil {
                return .custom(songName, size: size).weight(weight)
            }
            return .system(size: size, weight: weight, design: .serif)
        case .pingFang:
            return .system(size: size, weight: weight, design: .default)
        case .kaiTi:
            if NSFont(name: kaiName, size: size) != nil {
                return .custom(kaiName, size: size).weight(weight)
            }
            return .system(size: size, weight: weight, design: .serif)
        case .roundedCartoon:
            return .system(size: size, weight: weight == .regular ? .semibold : weight, design: .rounded)
        }
    }

    static func bodyFont(_ size: CGFloat, mode: TypographyMode, weight: Font.Weight = .regular) -> Font {
        switch mode {
        case .songTitlePingBody, .pingFang:
            return .system(size: size, weight: weight, design: .default)
        case .songTi:
            if NSFont(name: songName, size: size) != nil {
                return .custom(songName, size: size).weight(weight)
            }
            return .system(size: size, weight: weight, design: .serif)
        case .kaiTi:
            if NSFont(name: kaiName, size: size) != nil {
                return .custom(kaiName, size: size).weight(weight)
            }
            return .system(size: size, weight: weight, design: .serif)
        case .roundedCartoon:
            return .system(size: size, weight: weight, design: .rounded)
        }
    }

    static func monoFont(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    private static func nsRoundedFont(_ size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let sys = NSFont.systemFont(ofSize: size, weight: weight)
        if let desc = sys.fontDescriptor.withDesign(.rounded),
           let rounded = NSFont(descriptor: desc, size: size) {
            return rounded
        }
        return NSFont(name: "Hiragino Maru Gothic ProN W4", size: size) ?? sys
    }

    static func nsTitleFont(_ size: CGFloat, mode: TypographyMode) -> NSFont {
        switch mode {
        case .songTitlePingBody, .songTi:
            if let base = NSFont(name: songName, size: size) {
                return NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask)
            }
            return NSFont.systemFont(ofSize: size, weight: .bold)
        case .pingFang:
            return NSFont(name: pingFangSemibold, size: size) ?? NSFont.systemFont(ofSize: size, weight: .semibold)
        case .kaiTi:
            if let base = NSFont(name: kaiName, size: size) {
                return NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask)
            }
            return NSFont.systemFont(ofSize: size, weight: .semibold)
        case .roundedCartoon:
            return nsRoundedFont(size, weight: .bold)
        }
    }

    static func nsBodyFont(_ size: CGFloat, mode: TypographyMode) -> NSFont {
        switch mode {
        case .songTitlePingBody, .pingFang:
            return NSFont(name: pingFangRegular, size: size) ?? NSFont.systemFont(ofSize: size, weight: .regular)
        case .songTi:
            return NSFont(name: songName, size: size) ?? NSFont.systemFont(ofSize: size, weight: .regular)
        case .kaiTi:
            return NSFont(name: kaiName, size: size) ?? NSFont.systemFont(ofSize: size, weight: .regular)
        case .roundedCartoon:
            return nsRoundedFont(size, weight: .regular)
        }
    }

    static func lineHeight(
        size: CGFloat,
        mode: TypographyMode,
        isTitle: Bool = false,
        spacing: CGFloat = 0
    ) -> CGFloat {
        let font = isTitle ? nsTitleFont(size, mode: mode) : nsBodyFont(size, mode: mode)
        return max(font.ascender - font.descender + font.leading, size * 1.32) + spacing
    }

    /// Styles the WYSIWYG Xuan paper editor: bold serif/chosen title on the first non-empty line,
    /// crisp body copy below, and ink-tinted hashtags.
    static func applyEditorAttributes(
        to storage: NSTextStorage,
        size: CGFloat,
        mode: TypographyMode,
        titleColor: NSColor,
        bodyColor: NSColor,
        tagColor: NSColor,
        lineSpacing: CGFloat = 6
    ) {
        let string = storage.string
        guard !string.isEmpty else { return }

        let bodyParagraph = NSMutableParagraphStyle()
        bodyParagraph.lineSpacing = lineSpacing
        bodyParagraph.paragraphSpacing = 3
        bodyParagraph.lineBreakMode = .byWordWrapping

        let titleParagraph = NSMutableParagraphStyle()
        titleParagraph.lineSpacing = lineSpacing
        titleParagraph.paragraphSpacing = 8
        titleParagraph.lineBreakMode = .byWordWrapping

        let fullRange = NSRange(location: 0, length: storage.length)
        let bodyFont = nsBodyFont(size, mode: mode)
        let titleFont = nsTitleFont(size + 2.5, mode: mode)

        storage.beginEditing()
        storage.setAttributes(
            [
                .font: bodyFont,
                .foregroundColor: bodyColor,
                .paragraphStyle: bodyParagraph
            ],
            range: fullRange
        )

        // Elevate first non-empty line as the album leaf title
        let nsString = string as NSString
        var searchIndex = 0
        while searchIndex < nsString.length {
            let lineRange = nsString.lineRange(for: NSRange(location: searchIndex, length: 0))
            let lineText = nsString.substring(with: lineRange).trimmingCharacters(in: .whitespacesAndNewlines)
            if !lineText.isEmpty && !lineText.hasPrefix("![") {
                storage.addAttributes(
                    [
                        .font: titleFont,
                        .foregroundColor: titleColor,
                        .paragraphStyle: titleParagraph
                    ],
                    range: lineRange
                )
                break
            }
            searchIndex = NSMaxRange(lineRange)
        }

        // Live Markdown syntax highlighting (headings, inline code, bold, quotes, image tokens)
        if let headingRegex = try? NSRegularExpression(pattern: "^#{1,6}\\s+.+$", options: [.anchorsMatchLines]) {
            let headingFont = nsTitleFont(size + 1.5, mode: mode)
            for match in headingRegex.matches(in: string, range: fullRange) {
                storage.addAttributes([.font: headingFont, .foregroundColor: titleColor], range: match.range)
            }
        }

        if let boldRegex = try? NSRegularExpression(pattern: "\\*\\*[^*\\n]+\\*\\*") {
            let boldFont = nsTitleFont(size, mode: mode)
            for match in boldRegex.matches(in: string, range: fullRange) {
                storage.addAttributes([.font: boldFont, .foregroundColor: titleColor], range: match.range)
            }
        }

        if let codeRegex = try? NSRegularExpression(pattern: "`[^`\\n]+`") {
            let mono = NSFont.monospacedSystemFont(ofSize: max(12, size - 1.5), weight: .medium)
            for match in codeRegex.matches(in: string, range: fullRange) {
                storage.addAttributes(
                    [
                        .font: mono,
                        .backgroundColor: tagColor.withAlphaComponent(0.12)
                    ],
                    range: match.range
                )
            }
        }

        if let quoteRegex = try? NSRegularExpression(pattern: "^>\\s*.+$", options: [.anchorsMatchLines]) {
            for match in quoteRegex.matches(in: string, range: fullRange) {
                storage.addAttribute(.foregroundColor, value: tagColor, range: match.range)
            }
        }

        if let imageRegex = try? NSRegularExpression(pattern: #"!\[[^\]]*\]\([^)\s]+\)"#) {
            let mono = NSFont.monospacedSystemFont(ofSize: max(11.5, size - 2.5), weight: .regular)
            for match in imageRegex.matches(in: string, range: fullRange) {
                storage.addAttributes([.font: mono, .foregroundColor: tagColor], range: match.range)
            }
        }

        if let regex = try? NSRegularExpression(pattern: "(?<![#\\p{L}\\p{N}])#[\\p{L}\\p{N}_\\-]{1,32}") {
            for match in regex.matches(in: string, range: fullRange) {
                let token = nsString.substring(with: match.range)
                let body = token.dropFirst()
                let isHex = body.range(of: "^[0-9A-Fa-f]{3,8}$", options: .regularExpression) != nil
                    && body.contains(where: \.isNumber)
                if !isHex {
                    storage.addAttribute(.foregroundColor, value: tagColor, range: match.range)
                }
            }
        }
        storage.endEditing()
    }
}
