import AppKit
import FuJianCore

// MARK: - Custom Attributed String Keys & Block Metadata

extension NSAttributedString.Key {
    static let fujianBlock = NSAttributedString.Key("FuJianRichBlockKind")
    static let fujianBold = NSAttributedString.Key("FuJianRichInlineBold")
    static let fujianItalic = NSAttributedString.Key("FuJianRichInlineItalic")
    static let fujianCode = NSAttributedString.Key("FuJianRichInlineCode")
    static let fujianStrike = NSAttributedString.Key("FuJianRichInlineStrike")
    static let fujianLink = NSAttributedString.Key("FuJianRichInlineLink")
}

enum RichBlockKind: Equatable {
    case paragraph
    case heading(Int)
    case quote
    case bullet
    case numbered(Int)
    case checkbox(Bool)
    case codeBlock(String)
    case divider
    case image(alt: String, path: String)

    var hasLeadingAttachment: Bool {
        switch self {
        case .bullet, .numbered, .checkbox:
            return true
        default:
            return false
        }
    }

    var isStandaloneAttachment: Bool {
        switch self {
        case .divider, .image:
            return true
        default:
            return false
        }
    }
}

/// `NSObject` wrapper with value equality so `NSTextStorage` coalesces adjacent character runs cleanly.
final class RichBlockBox: NSObject {
    let kind: RichBlockKind

    init(_ kind: RichBlockKind) {
        self.kind = kind
    }

    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? RichBlockBox else { return false }
        return kind == other.kind
    }

    override var hash: Int {
        switch kind {
        case .paragraph: return 1
        case .heading(let lvl): return 10 + lvl
        case .quote: return 20
        case .bullet: return 30
        case .numbered(let n): return 1000 + n
        case .checkbox(let c): return c ? 41 : 40
        case .codeBlock(let lang): return 2000 ^ lang.hashValue
        case .divider: return 50
        case .image(let alt, let path): return 3000 ^ alt.hashValue ^ path.hashValue
        }
    }
}

// MARK: - Theme-Aware Style Snapshot

struct RichMarkdownStyle: Equatable {
    let fontSize: CGFloat
    let fontMode: TypographyMode
    let isKawaii: Bool
    let isManga: Bool
    let isDark: Bool
    let titleColor: NSColor
    let bodyColor: NSColor
    let mutedColor: NSColor
    let accentColor: NSColor
    let linkColor: NSColor
    let inlineCodeBg: NSColor
    let inlineCodeColor: NSColor
    let quoteWashColor: NSColor
    let quoteBarColor: NSColor
    let codeCardBg: NSColor
    let codeCardBorder: NSColor
    let dividerColor: NSColor

    init(palette: ShanshuiPalette, fontSize: CGFloat, fontMode: TypographyMode) {
        self.fontSize = fontSize
        self.fontMode = fontMode
        self.isKawaii = palette.isKawaii
        self.isManga = palette.isManga
        self.isDark = palette.isDark
        self.titleColor = palette.nsInkJiao
        self.bodyColor = palette.nsInkNong
        self.mutedColor = palette.nsInkDan
        self.accentColor = palette.nsSealRed
        self.linkColor = palette.isManga
            ? NSColor(hex: 0x0B6BCB)
            : (palette.isKawaii
                ? NSColor(hex: 0xD94873)
                : (palette.isDark ? NSColor(hex: 0x7EB0C7) : NSColor(hex: 0x2B5F75)))
        self.inlineCodeBg = palette.isManga
            ? NSColor(hex: 0xEFEAD8, alpha: 0.95)
            : (palette.isKawaii
                ? NSColor(hex: 0xFFE6EE, alpha: 0.85)
                : palette.nsInkDan.withAlphaComponent(palette.isDark ? 0.24 : 0.12))
        self.inlineCodeColor = palette.isManga
            ? NSColor(hex: 0xB81D3A)
            : (palette.isKawaii ? NSColor(hex: 0xC43B64) : palette.nsSealRed)
        self.quoteWashColor = palette.isManga
            ? NSColor(hex: 0xF3EFE2, alpha: 0.92)
            : (palette.isKawaii
                ? NSColor(hex: 0xFFF0F5, alpha: 0.85)
                : palette.nsInkDan.withAlphaComponent(palette.isDark ? 0.16 : 0.08))
        self.quoteBarColor = palette.isManga
            ? NSColor(hex: 0x111111)
            : palette.nsSealRed.withAlphaComponent(0.82)
        self.codeCardBg = NSColor(hex: palette.seamBgHex, alpha: palette.isDark ? 0.88 : 0.92)
        self.codeCardBorder = NSColor(hex: palette.boardBorderHex, alpha: palette.isManga ? 1.0 : 0.65)
        self.dividerColor = NSColor(hex: palette.boardBorderHex, alpha: palette.isManga ? 0.85 : 0.55)
    }
}

// MARK: - Inline Vector & Image Attachment Cells

final class BulletAttachmentCell: NSTextAttachmentCell {
    var style: RichMarkdownStyle

    init(style: RichMarkdownStyle) {
        self.style = style
        super.init(textCell: "")
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError() }

    override func cellSize() -> NSSize {
        NSSize(width: 16, height: max(16, style.fontSize))
    }

    override func cellBaselineOffset() -> NSPoint {
        NSPoint(x: 0, y: -3)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let diameter: CGFloat = style.isManga ? 6.0 : 5.4
        let dotRect = NSRect(
            x: cellFrame.minX + 3.5,
            y: cellFrame.midY - diameter * 0.5 + 0.5,
            width: diameter,
            height: diameter
        )
        let path = NSBezierPath(ovalIn: dotRect)
        style.accentColor.setFill()
        path.fill()
    }
}

final class NumberedAttachmentCell: NSTextAttachmentCell {
    var number: Int
    var style: RichMarkdownStyle

    init(number: Int, style: RichMarkdownStyle) {
        self.number = number
        self.style = style
        super.init(textCell: "")
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError() }

    var indentWidth: CGFloat {
        number >= 10 ? 27 : 22
    }

    override func cellSize() -> NSSize {
        NSSize(width: indentWidth, height: max(16, style.fontSize + 1))
    }

    override func cellBaselineOffset() -> NSPoint {
        NSPoint(x: 0, y: -3)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let font = NSFont.monospacedDigitSystemFont(ofSize: max(11.5, style.fontSize - 1.5), weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: style.accentColor
        ]
        let label = "\(number)." as NSString
        let size = label.size(withAttributes: attrs)
        let pt = NSPoint(
            x: cellFrame.minX + 1,
            y: cellFrame.midY - size.height * 0.5 + 0.5
        )
        label.draw(at: pt, withAttributes: attrs)
    }
}

final class CheckboxAttachmentCell: NSTextAttachmentCell {
    var isChecked: Bool
    var style: RichMarkdownStyle

    init(isChecked: Bool, style: RichMarkdownStyle) {
        self.isChecked = isChecked
        self.style = style
        super.init(textCell: "")
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError() }

    override func cellSize() -> NSSize {
        NSSize(width: 22, height: max(16, style.fontSize + 1))
    }

    override func cellBaselineOffset() -> NSPoint {
        NSPoint(x: 0, y: -3)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let side: CGFloat = 14.5
        let boxRect = NSRect(
            x: cellFrame.minX + 1.5,
            y: cellFrame.midY - side * 0.5 + 0.5,
            width: side,
            height: side
        )
        let radius: CGFloat = style.isKawaii ? 4.8 : 3.2
        let boxPath = NSBezierPath(roundedRect: boxRect, xRadius: radius, yRadius: radius)

        if isChecked {
            if style.isManga {
                NSColor(hex: 0xFFE600).setFill()
                boxPath.fill()
                NSColor(hex: 0x111111).setStroke()
                boxPath.lineWidth = 1.6
                boxPath.stroke()
            } else {
                style.accentColor.setFill()
                boxPath.fill()
            }

            let check = NSBezierPath()
            check.lineWidth = 1.85
            check.lineCapStyle = .round
            check.lineJoinStyle = .round
            check.move(to: NSPoint(x: boxRect.minX + 3.4, y: boxRect.midY + 0.2))
            check.line(to: NSPoint(x: boxRect.minX + 6.1, y: boxRect.midY + 3.0))
            check.line(to: NSPoint(x: boxRect.minX + 11.1, y: boxRect.midY - 2.7))
            (style.isManga ? NSColor(hex: 0x111111) : NSColor.white).setStroke()
            check.stroke()
        } else {
            style.quoteWashColor.setFill()
            boxPath.fill()
            (style.isManga ? NSColor(hex: 0x111111) : style.mutedColor.withAlphaComponent(0.75)).setStroke()
            boxPath.lineWidth = style.isManga ? 1.5 : 1.15
            boxPath.stroke()
        }
    }
}

final class DividerAttachmentCell: NSTextAttachmentCell {
    var style: RichMarkdownStyle

    init(style: RichMarkdownStyle) {
        self.style = style
        super.init(textCell: "")
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError() }

    override func cellFrame(
        for textContainer: NSTextContainer,
        proposedLineFragment lineFrag: NSRect,
        glyphPosition position: NSPoint,
        characterIndex charIndex: Int
    ) -> NSRect {
        let width = max(120, lineFrag.width - position.x - 2)
        return NSRect(x: 0, y: -3, width: width, height: 14)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let path = NSBezierPath()
        let y = floor(cellFrame.midY) + 0.5
        path.move(to: NSPoint(x: cellFrame.minX, y: y))
        path.line(to: NSPoint(x: cellFrame.maxX, y: y))
        path.lineWidth = style.isManga ? 1.6 : 1.0
        if style.isKawaii {
            let dashes: [CGFloat] = [5, 4]
            path.setLineDash(dashes, count: 2, phase: 0)
        }
        style.dividerColor.setStroke()
        path.stroke()
    }
}

final class ImageAttachmentCell: NSTextAttachmentCell {
    let alt: String
    let relativePath: String
    var resolvedURL: URL?
    var style: RichMarkdownStyle
    private var cachedImage: NSImage?
    private var didAttemptLoad = false

    init(alt: String, relativePath: String, resolvedURL: URL?, style: RichMarkdownStyle) {
        self.alt = alt
        self.relativePath = relativePath
        self.resolvedURL = resolvedURL
        self.style = style
        super.init(textCell: "")
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError() }

    var loadedImage: NSImage? {
        if !didAttemptLoad {
            didAttemptLoad = true
            if let url = resolvedURL {
                cachedImage = NSImage(contentsOf: url)
            }
        }
        return cachedImage
    }

    override func cellFrame(
        for textContainer: NSTextContainer,
        proposedLineFragment lineFrag: NSRect,
        glyphPosition position: NSPoint,
        characterIndex charIndex: Int
    ) -> NSRect {
        let maxWidth = max(140, lineFrag.width - position.x - 4)
        let maxHeight: CGFloat = 220
        guard let image = loadedImage, image.size.width > 1, image.size.height > 1 else {
            return NSRect(x: 0, y: -4, width: min(maxWidth, 240), height: 42)
        }
        let scale = min(1.0, min(maxWidth / image.size.width, maxHeight / image.size.height))
        let w = max(72, round(image.size.width * scale))
        let h = max(48, round(image.size.height * scale))
        return NSRect(x: 0, y: -4, width: w, height: h + 6)
    }

    func openBadgeRect(in cellFrame: NSRect) -> NSRect {
        let imgRect = cellFrame.insetBy(dx: 1, dy: 3)
        return NSRect(x: imgRect.maxX - 58, y: imgRect.minY + 6, width: 52, height: 20)
    }

    override func draw(withFrame cellFrame: NSRect, in controlView: NSView?) {
        let imgRect = cellFrame.insetBy(dx: 1, dy: 3)
        let corner: CGFloat = style.isKawaii ? 11 : 6.5
        let clipPath = NSBezierPath(roundedRect: imgRect, xRadius: corner, yRadius: corner)

        if let image = loadedImage {
            NSGraphicsContext.saveGraphicsState()
            clipPath.addClip()
            image.draw(
                in: imgRect,
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0,
                respectFlipped: true,
                hints: [.interpolation: NSImageInterpolation.high]
            )
            NSGraphicsContext.restoreGraphicsState()

            if style.isKawaii {
                NSColor.white.setStroke()
                clipPath.lineWidth = 2.2
                clipPath.stroke()
            }
            style.codeCardBorder.setStroke()
            clipPath.lineWidth = style.isManga ? 1.8 : 0.9
            clipPath.stroke()

            // Subtle "原图 ↗" action badge
            let badge = openBadgeRect(in: cellFrame)
            let badgePath = NSBezierPath(roundedRect: badge, xRadius: 4.5, yRadius: 4.5)
            style.codeCardBg.withAlphaComponent(0.9).setFill()
            badgePath.fill()
            style.codeCardBorder.setStroke()
            badgePath.lineWidth = 0.75
            badgePath.stroke()

            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9.8, weight: .semibold),
                .foregroundColor: style.titleColor
            ]
            let txt = "原图 ↗" as NSString
            let tSize = txt.size(withAttributes: badgeAttrs)
            txt.draw(
                at: NSPoint(x: badge.midX - tSize.width * 0.5, y: badge.midY - tSize.height * 0.5),
                withAttributes: badgeAttrs
            )
        } else {
            style.quoteWashColor.setFill()
            clipPath.fill()
            style.codeCardBorder.setStroke()
            clipPath.lineWidth = 0.9
            clipPath.stroke()

            let label = "🖼 \(alt.isEmpty ? relativePath : alt)" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
                .foregroundColor: style.mutedColor
            ]
            let sz = label.size(withAttributes: attrs)
            label.draw(
                at: NSPoint(x: imgRect.minX + 10, y: imgRect.midY - sz.height * 0.5),
                withAttributes: attrs
            )
        }
    }
}

// MARK: - Rich Markdown Codec (Parse, Restyle, Live Transform & Lossless Serialize)

enum RichMarkdownCodec {
    private static let attachmentScalar: UnicodeScalar = "\u{FFFC}"
    static let attachmentCharString = String(attachmentScalar)

    // MARK: 1. Fast Markdown Detection (for Smart Paste)

    static func containsMarkdownSyntax(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let patterns = [
            #"(?m)^#{1,6}\s+\S"#,
            #"(?m)^>\s*"#,
            #"(?m)^[-*+]\s+(\[[ xX]\]\s+)?\S"#,
            #"(?m)^\d{1,3}\.\s+\S"#,
            #"(?m)^(-{3,}|\*{3,}|_{3,})\s*$"#,
            #"(?m)^```"#,
            #"\*\*[^*\n]+\*\*"#,
            #"__[^_\n]+__"#,
            #"`[^`\n]+`"#,
            #"~~[^~\n]+~~"#,
            #"!?\[[^\]]*\]\([^)\s]+\)"#,
            #"(?<!\*)\*[^*\s\n][^*\n]*?\*(?!\*)"#
        ]
        for pat in patterns {
            if text.range(of: pat, options: .regularExpression) != nil {
                return true
            }
        }
        return false
    }

    // MARK: 2. Parse Markdown -> Rich NSAttributedString

    static func attributedString(
        from markdown: String,
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) -> NSAttributedString {
        guard !markdown.isEmpty else {
            return NSAttributedString(string: "")
        }

        let normalized = markdown
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let rawLines = normalized.components(separatedBy: "\n")

        var inCodeFence = false
        var codeLanguage = ""
        var codeLinesEmitted = 0
        var paragraphs: [(content: NSAttributedString, kind: RichBlockKind)] = []

        func appendParagraph(_ content: NSAttributedString, kind: RichBlockKind) {
            paragraphs.append((content, kind))
        }

        for rawLine in rawLines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                if inCodeFence {
                    if codeLinesEmitted == 0 {
                        appendParagraph(NSAttributedString(string: ""), kind: .codeBlock(codeLanguage))
                    }
                    inCodeFence = false
                    codeLanguage = ""
                    codeLinesEmitted = 0
                } else {
                    inCodeFence = true
                    codeLanguage = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    codeLinesEmitted = 0
                }
                continue
            }

            if inCodeFence {
                appendParagraph(NSAttributedString(string: rawLine), kind: .codeBlock(codeLanguage))
                codeLinesEmitted += 1
                continue
            }

            if isDividerLine(trimmed) {
                let att = NSTextAttachment()
                att.attachmentCell = DividerAttachmentCell(style: style)
                appendParagraph(NSAttributedString(attachment: att), kind: .divider)
                continue
            }

            if let img = parseStandaloneImage(trimmed) {
                let att = NSTextAttachment()
                att.attachmentCell = ImageAttachmentCell(
                    alt: img.alt,
                    relativePath: img.path,
                    resolvedURL: resolveImageURL(img.path),
                    style: style
                )
                appendParagraph(NSAttributedString(attachment: att), kind: .image(alt: img.alt, path: img.path))
                continue
            }

            if let heading = parseHeading(trimmed) {
                let inline = buildInlineAttributedString(from: heading.text, style: style, resolveImageURL: resolveImageURL)
                appendParagraph(inline, kind: .heading(heading.level))
                continue
            }

            if let cb = parseCheckbox(trimmed) {
                let para = NSMutableAttributedString()
                let att = NSTextAttachment()
                att.attachmentCell = CheckboxAttachmentCell(isChecked: cb.checked, style: style)
                para.append(NSAttributedString(attachment: att))
                para.append(buildInlineAttributedString(from: cb.text, style: style, resolveImageURL: resolveImageURL))
                appendParagraph(para, kind: .checkbox(cb.checked))
                continue
            }

            if let num = parseNumbered(trimmed) {
                let para = NSMutableAttributedString()
                let att = NSTextAttachment()
                att.attachmentCell = NumberedAttachmentCell(number: num.number, style: style)
                para.append(NSAttributedString(attachment: att))
                para.append(buildInlineAttributedString(from: num.text, style: style, resolveImageURL: resolveImageURL))
                appendParagraph(para, kind: .numbered(num.number))
                continue
            }

            if let bullet = parseBullet(trimmed) {
                let para = NSMutableAttributedString()
                let att = NSTextAttachment()
                att.attachmentCell = BulletAttachmentCell(style: style)
                para.append(NSAttributedString(attachment: att))
                para.append(buildInlineAttributedString(from: bullet, style: style, resolveImageURL: resolveImageURL))
                appendParagraph(para, kind: .bullet)
                continue
            }

            if let quote = parseQuote(rawLine) {
                let inline = buildInlineAttributedString(from: quote, style: style, resolveImageURL: resolveImageURL)
                appendParagraph(inline, kind: .quote)
                continue
            }

            let inline = buildInlineAttributedString(from: rawLine, style: style, resolveImageURL: resolveImageURL)
            appendParagraph(inline, kind: .paragraph)
        }

        let output = NSMutableAttributedString()
        for (pIdx, item) in paragraphs.enumerated() {
            let chunk = NSMutableAttributedString(attributedString: item.content)
            if pIdx < paragraphs.count - 1 {
                chunk.append(NSAttributedString(string: "\n"))
            }
            if chunk.length > 0 {
                chunk.addAttribute(.fujianBlock, value: RichBlockBox(item.kind), range: NSRange(location: 0, length: chunk.length))
            }
            output.append(chunk)
        }

        let storage = NSTextStorage(attributedString: output)
        restyle(storage, style: style, resolveImageURL: resolveImageURL)
        return storage
    }

    // MARK: 3. Restyle NSTextStorage In-Place (Fonts, Paragraph Indents, Colors & Attachments)

    static func restyle(
        _ storage: NSTextStorage,
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) {
        guard storage.length > 0 else { return }
        let nsString = storage.string as NSString

        // Determine if the document has explicit headings; if not, only elevate the very first line if it is a plain paragraph.
        var hasExplicitRichStructure = false
        var scanIdx = 0
        while scanIdx < nsString.length {
            let pRange = nsString.paragraphRange(for: NSRange(location: scanIdx, length: 0))
            let kind = blockKind(in: storage, paragraphRange: pRange)
            if kind != .paragraph {
                hasExplicitRichStructure = true
                break
            }
            scanIdx = NSMaxRange(pRange)
        }

        var didStyleImplicitTitle = false
        storage.beginEditing()

        var index = 0
        while index < nsString.length {
            let pRange = nsString.paragraphRange(for: NSRange(location: index, length: 0))
            var kind = blockKind(in: storage, paragraphRange: pRange)

            // Guard against orphaned list/checkbox block kind if the user deleted its leading attachment
            if kind.hasLeadingAttachment {
                if !paragraphStartsWithExpectedAttachment(storage, paragraphRange: pRange, kind: kind) {
                    kind = .paragraph
                }
            } else if kind.isStandaloneAttachment {
                if !paragraphHasStandaloneAttachment(storage, paragraphRange: pRange) {
                    kind = .paragraph
                }
            }

            storage.addAttribute(.fujianBlock, value: RichBlockBox(kind), range: pRange)

            let contentRange = paragraphContentRange(nsString: nsString, paragraphRange: pRange)
            let rawText = nsString.substring(with: contentRange).trimmingCharacters(in: .whitespacesAndNewlines)

            var isImplicitTitle = false
            if !hasExplicitRichStructure, !didStyleImplicitTitle, kind == .paragraph, !rawText.isEmpty {
                isImplicitTitle = true
                didStyleImplicitTitle = true
            }

            let pStyle = paragraphStyle(for: kind, isImplicitTitle: isImplicitTitle, style: style)
            let baseFont = blockBaseFont(for: kind, isImplicitTitle: isImplicitTitle, style: style)
            let baseColor = blockBaseColor(for: kind, isImplicitTitle: isImplicitTitle, style: style)

            storage.addAttributes(
                [
                    .paragraphStyle: pStyle,
                    .font: baseFont,
                    .foregroundColor: baseColor
                ],
                range: pRange
            )

            // Clear stale strikethrough on unchecked checkbox or normal lines before re-applying inline runs
            storage.removeAttribute(.strikethroughStyle, range: pRange)
            storage.removeAttribute(.strikethroughColor, range: pRange)
            storage.removeAttribute(.obliqueness, range: pRange)
            storage.removeAttribute(.backgroundColor, range: pRange)
            storage.removeAttribute(.underlineStyle, range: pRange)

            if case .checkbox(true) = kind, contentRange.length > 1 {
                let textAfterBox = NSRange(location: contentRange.location + 1, length: contentRange.length - 1)
                storage.addAttributes(
                    [
                        .foregroundColor: style.mutedColor,
                        .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                        .strikethroughColor: style.mutedColor
                    ],
                    range: textAfterBox
                )
            }

            // Re-apply inline span styles & refresh attachment cells to active palette
            if contentRange.length > 0 {
                storage.enumerateAttributes(in: contentRange, options: []) { attrs, runRange, _ in
                    if let attachment = attrs[.attachment] as? NSTextAttachment {
                        refreshAttachmentCell(attachment, style: style, resolveImageURL: resolveImageURL)
                        return
                    }

                    guard !isCodeBlock(kind) else { return }

                    var runFont = baseFont
                    var runColor = (kind == .checkbox(true)) ? style.mutedColor : baseColor

                    let isBold = (attrs[.fujianBold] as? Bool) == true
                    let isItalic = (attrs[.fujianItalic] as? Bool) == true
                    let isCode = (attrs[.fujianCode] as? Bool) == true
                    let isStrike = (attrs[.fujianStrike] as? Bool) == true
                    let linkString = attrs[.fujianLink] as? String

                    if isCode {
                        runFont = NSFont.monospacedSystemFont(ofSize: max(12, style.fontSize - 1.5), weight: .medium)
                        runColor = style.inlineCodeColor
                        storage.addAttribute(.backgroundColor, value: style.inlineCodeBg, range: runRange)
                    } else if isBold {
                        let ptSize = baseFont.pointSize
                        runFont = FuJianTypography.nsTitleFont(ptSize, mode: style.fontMode)
                        if kind != .checkbox(true) {
                            runColor = style.titleColor
                        }
                    }

                    if isItalic {
                        storage.addAttribute(.obliqueness, value: 0.16, range: runRange)
                    }

                    if isStrike {
                        storage.addAttributes(
                            [
                                .strikethroughStyle: NSUnderlineStyle.single.rawValue,
                                .strikethroughColor: style.mutedColor
                            ],
                            range: runRange
                        )
                    }

                    if let linkString, !linkString.isEmpty {
                        runColor = style.linkColor
                        var linkAttrs: [NSAttributedString.Key: Any] = [
                            .underlineStyle: NSUnderlineStyle.single.rawValue,
                            .toolTip: linkString
                        ]
                        if let url = resolvedLinkURL(from: linkString) {
                            linkAttrs[.link] = url
                        }
                        storage.addAttributes(linkAttrs, range: runRange)
                    }

                    storage.addAttributes(
                        [
                            .font: runFont,
                            .foregroundColor: runColor
                        ],
                        range: runRange
                    )
                }
            }

            // Highlight inline `#tag` tokens inside non-code paragraphs
            if !isCodeBlock(kind), contentRange.length > 0,
               let tagRegex = try? NSRegularExpression(pattern: "(?<![#\\p{L}\\p{N}])#[\\p{L}\\p{N}_\\-]{1,32}") {
                for match in tagRegex.matches(in: storage.string, range: contentRange) {
                    let token = nsString.substring(with: match.range)
                    let body = token.dropFirst()
                    let isHex = body.range(of: "^[0-9A-Fa-f]{3,8}$", options: .regularExpression) != nil
                        && body.contains(where: \.isNumber)
                    if !isHex {
                        storage.addAttribute(.foregroundColor, value: style.accentColor, range: match.range)
                    }
                }
            }

            index = NSMaxRange(pRange)
        }

        storage.endEditing()
    }

    // MARK: 4. Live Auto-Markdown Transforms While Typing

    /// Converts newly completed Markdown prefixes (`## `, `> `, `- `, `- [ ] `, `1. `, `--- `) and
    /// inline spans (`**bold**`, `` `code` ``, `~~strike~~`, `*italic*`, `[label](url)`) in-place.
    @discardableResult
    static func applyLiveTransforms(
        in textView: NSTextView,
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) -> Bool {
        guard let storage = textView.textStorage, !textView.hasMarkedText(), storage.length > 0 else {
            return false
        }

        let nsString = storage.string as NSString
        var cursor = min(textView.selectedRange().location, nsString.length)
        let probeLoc = cursor > 0 && cursor == nsString.length ? cursor - 1 : min(cursor, max(0, nsString.length - 1))
        let pRange = nsString.paragraphRange(for: NSRange(location: probeLoc, length: 0))
        let contentRange = paragraphContentRange(nsString: nsString, paragraphRange: pRange)
        guard contentRange.length > 0 else { return false }

        let currentKind = blockKind(in: storage, paragraphRange: pRange)
        guard !isCodeBlock(currentKind) else { return false }

        let lineStr = nsString.substring(with: contentRange)
        var didTransform = false

        // A. Block-level prefix triggers (only on plain `.paragraph` lines)
        if currentKind == .paragraph {
            // 1. Heading `# ` .. `###### `
            if let match = lineStr.range(of: #"^(#{1,6})\s"#, options: .regularExpression) {
                let prefixLen = lineStr.distance(from: lineStr.startIndex, to: match.upperBound)
                let level = prefixLen - 1
                let delRange = NSRange(location: contentRange.location, length: prefixLen)
                storage.beginEditing()
                storage.replaceCharacters(in: delRange, with: "")
                let newPRange = (storage.string as NSString).paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                storage.addAttribute(.fujianBlock, value: RichBlockBox(.heading(level)), range: newPRange)
                storage.endEditing()
                cursor = max(contentRange.location, cursor - prefixLen)
                didTransform = true
            }
            // 2. Quote `> `
            else if lineStr.hasPrefix("> ") {
                let delRange = NSRange(location: contentRange.location, length: 2)
                storage.beginEditing()
                storage.replaceCharacters(in: delRange, with: "")
                let newPRange = (storage.string as NSString).paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                storage.addAttribute(.fujianBlock, value: RichBlockBox(.quote), range: newPRange)
                storage.endEditing()
                cursor = max(contentRange.location, cursor - 2)
                didTransform = true
            }
            // 3. Checkbox `- [ ] `, `* [ ] `, `[ ] `, `[] `, `- [x] `, `[x] `
            else if let cbPrefix = matchLiveCheckboxPrefix(lineStr) {
                let delRange = NSRange(location: contentRange.location, length: cbPrefix.length)
                let att = NSTextAttachment()
                att.attachmentCell = CheckboxAttachmentCell(isChecked: cbPrefix.checked, style: style)
                storage.beginEditing()
                storage.replaceCharacters(in: delRange, with: NSAttributedString(attachment: att))
                let newPRange = (storage.string as NSString).paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                storage.addAttribute(.fujianBlock, value: RichBlockBox(.checkbox(cbPrefix.checked)), range: newPRange)
                storage.endEditing()
                cursor = max(contentRange.location + 1, cursor - cbPrefix.length + 1)
                didTransform = true
            }
            // 4. Bullet `- `, `* `, `+ `
            else if lineStr.hasPrefix("- ") || lineStr.hasPrefix("* ") || lineStr.hasPrefix("+ ") {
                let delRange = NSRange(location: contentRange.location, length: 2)
                let att = NSTextAttachment()
                att.attachmentCell = BulletAttachmentCell(style: style)
                storage.beginEditing()
                storage.replaceCharacters(in: delRange, with: NSAttributedString(attachment: att))
                let newPRange = (storage.string as NSString).paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                storage.addAttribute(.fujianBlock, value: RichBlockBox(.bullet), range: newPRange)
                storage.endEditing()
                cursor = max(contentRange.location + 1, cursor - 1)
                didTransform = true
            }
            // 5. Numbered `1. `
            else if let numMatch = lineStr.range(of: #"^(\d{1,3})\.\s"#, options: .regularExpression) {
                let prefixStr = String(lineStr[numMatch])
                let digits = prefixStr.prefix(while: \.isNumber)
                let n = Int(digits) ?? 1
                let prefixLen = (prefixStr as NSString).length
                let delRange = NSRange(location: contentRange.location, length: prefixLen)
                let att = NSTextAttachment()
                att.attachmentCell = NumberedAttachmentCell(number: n, style: style)
                storage.beginEditing()
                storage.replaceCharacters(in: delRange, with: NSAttributedString(attachment: att))
                let newPRange = (storage.string as NSString).paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                storage.addAttribute(.fujianBlock, value: RichBlockBox(.numbered(n)), range: newPRange)
                storage.endEditing()
                cursor = max(contentRange.location + 1, cursor - prefixLen + 1)
                didTransform = true
            }
            // 6. Divider `--- ` / `*** `
            else if lineStr == "--- " || lineStr == "*** " {
                let att = NSTextAttachment()
                att.attachmentCell = DividerAttachmentCell(style: style)
                let rep = NSMutableAttributedString(attachment: att)
                rep.addAttribute(.fujianBlock, value: RichBlockBox(.divider), range: NSRange(location: 0, length: 1))
                let nl = NSMutableAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(.paragraph)])
                rep.append(nl)
                storage.beginEditing()
                storage.replaceCharacters(in: contentRange, with: rep)
                storage.endEditing()
                cursor = contentRange.location + 2
                didTransform = true
            }
            // 7. Code fence ` ```lang ` (with trailing space)
            else if lineStr.hasPrefix("```"), lineStr.hasSuffix(" "), lineStr.count >= 4 {
                let lang = String(lineStr.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                storage.beginEditing()
                storage.replaceCharacters(in: contentRange, with: "")
                let newPRange = (storage.string as NSString).paragraphRange(for: NSRange(location: min(contentRange.location, max(0, storage.length - 1)), length: 0))
                if newPRange.length > 0 {
                    storage.addAttribute(.fujianBlock, value: RichBlockBox(.codeBlock(lang)), range: newPRange)
                }
                storage.endEditing()
                cursor = contentRange.location
                didTransform = true
            }
        }

        // B. Inline completion triggers on the active paragraph
        let refreshedNS = storage.string as NSString
        if refreshedNS.length > 0 {
            let safeProbe = min(max(0, cursor - 1), refreshedNS.length - 1)
            let activePRange = refreshedNS.paragraphRange(for: NSRange(location: safeProbe, length: 0))
            let activeKind = blockKind(in: storage, paragraphRange: activePRange)
            if !isCodeBlock(activeKind) {
                let activeContent = paragraphContentRange(nsString: refreshedNS, paragraphRange: activePRange)
                if let newCursor = applyInlineCompletionIfMatched(
                    in: storage,
                    range: activeContent,
                    cursor: cursor,
                    style: style,
                    resolveImageURL: resolveImageURL
                ) {
                    cursor = newCursor
                    didTransform = true
                }
            }
        }

        if didTransform {
            restyle(storage, style: style, resolveImageURL: resolveImageURL)
            let clamped = min(max(0, cursor), storage.length)
            textView.setSelectedRange(NSRange(location: clamped, length: 0))
            resetInlineTypingAttributes(on: textView, at: clamped, style: style)
        }
        return didTransform
    }

    static func resetInlineTypingAttributes(on textView: NSTextView, at location: Int, style: RichMarkdownStyle) {
        guard let storage = textView.textStorage else { return }
        let ns = storage.string as NSString
        var kind: RichBlockKind = .paragraph
        if ns.length > 0 {
            let probe = min(location, ns.length - 1)
            let pRange = ns.paragraphRange(for: NSRange(location: probe, length: 0))
            kind = blockKind(in: storage, paragraphRange: pRange)
        }
        let pStyle = paragraphStyle(for: kind, isImplicitTitle: false, style: style)
        let font = blockBaseFont(for: kind, isImplicitTitle: false, style: style)
        let color = (kind == .checkbox(true)) ? style.mutedColor : blockBaseColor(for: kind, isImplicitTitle: false, style: style)
        textView.typingAttributes = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: pStyle,
            .fujianBlock: RichBlockBox(kind)
        ]
    }

    // MARK: 5. Serialize Rich NSTextStorage -> Markdown & Readable Plain Text

    static func markdown(from storage: NSTextStorage) -> String {
        guard storage.length > 0 else { return "" }
        let nsString = storage.string as NSString
        var lines: [String] = []
        var activeCodeFenceLang: String?

        func closeCodeFenceIfNeeded() {
            if activeCodeFenceLang != nil {
                lines.append("```")
                activeCodeFenceLang = nil
            }
        }

        var index = 0
        while index < nsString.length {
            let pRange = nsString.paragraphRange(for: NSRange(location: index, length: 0))
            let kind = blockKind(in: storage, paragraphRange: pRange)
            let contentRange = paragraphContentRange(nsString: nsString, paragraphRange: pRange)

            if case .codeBlock(let lang) = kind {
                if activeCodeFenceLang == nil {
                    lines.append("```\(lang)")
                    activeCodeFenceLang = lang
                }
                let rawCode = nsString.substring(with: contentRange)
                    .replacingOccurrences(of: attachmentCharString, with: "")
                lines.append(rawCode)
                index = NSMaxRange(pRange)
                continue
            } else {
                closeCodeFenceIfNeeded()
            }

            switch kind {
            case .divider:
                lines.append("---")

            case .image(let alt, let path):
                lines.append("![\(alt)](\(path))")

            case .heading(let level):
                let hashes = String(repeating: "#", count: min(max(level, 1), 6))
                lines.append("\(hashes) \(serializeInlineMarkdown(in: storage, range: contentRange))")

            case .quote:
                let inner = serializeInlineMarkdown(in: storage, range: contentRange)
                lines.append(inner.isEmpty ? ">" : "> \(inner)")

            case .bullet:
                let bodyRange = stripLeadingAttachment(in: storage, range: contentRange)
                lines.append("- \(serializeInlineMarkdown(in: storage, range: bodyRange))")

            case .numbered(let n):
                let bodyRange = stripLeadingAttachment(in: storage, range: contentRange)
                lines.append("\(n). \(serializeInlineMarkdown(in: storage, range: bodyRange))")

            case .checkbox(let checked):
                let bodyRange = stripLeadingAttachment(in: storage, range: contentRange)
                let box = checked ? "- [x]" : "- [ ]"
                lines.append("\(box) \(serializeInlineMarkdown(in: storage, range: bodyRange))")

            case .paragraph:
                lines.append(serializeInlineMarkdown(in: storage, range: contentRange))

            case .codeBlock:
                break
            }

            index = NSMaxRange(pRange)
        }

        if nsString.length > 0 && nsString.character(at: nsString.length - 1) == 10 {
            if activeCodeFenceLang != nil {
                lines.append("")
                closeCodeFenceIfNeeded()
            } else {
                lines.append("")
            }
        } else {
            closeCodeFenceIfNeeded()
        }

        return lines.joined(separator: "\n")
    }

    static func plainReadableText(from storage: NSTextStorage, in selectionRange: NSRange? = nil) -> String {
        let fullRange = selectionRange ?? NSRange(location: 0, length: storage.length)
        guard fullRange.length > 0 else { return "" }
        let sub = storage.attributedSubstring(from: fullRange)
        let subStorage = NSTextStorage(attributedString: sub)
        let nsString = subStorage.string as NSString
        var output: [String] = []

        var index = 0
        while index < nsString.length {
            let pRange = nsString.paragraphRange(for: NSRange(location: index, length: 0))
            let kind = blockKind(in: subStorage, paragraphRange: pRange)
            let contentRange = paragraphContentRange(nsString: nsString, paragraphRange: pRange)

            switch kind {
            case .divider:
                output.append("────────")
            case .image(let alt, _):
                output.append(alt.isEmpty ? "[图片]" : "[图片: \(alt)]")
            case .bullet:
                let bodyRange = stripLeadingAttachment(in: subStorage, range: contentRange)
                output.append("• " + plainInlineText(in: subStorage, range: bodyRange))
            case .numbered(let n):
                let bodyRange = stripLeadingAttachment(in: subStorage, range: contentRange)
                output.append("\(n). " + plainInlineText(in: subStorage, range: bodyRange))
            case .checkbox(let checked):
                let bodyRange = stripLeadingAttachment(in: subStorage, range: contentRange)
                output.append((checked ? "☑ " : "☐ ") + plainInlineText(in: subStorage, range: bodyRange))
            default:
                output.append(plainInlineText(in: subStorage, range: contentRange))
            }
            index = NSMaxRange(pRange)
        }
        return output.joined(separator: "\n")
    }

    // MARK: - Block & Paragraph Helpers

    static func blockKind(in storage: NSTextStorage, paragraphRange: NSRange) -> RichBlockKind {
        guard paragraphRange.length > 0, paragraphRange.location < storage.length else {
            return .paragraph
        }
        if let box = storage.attribute(.fujianBlock, at: paragraphRange.location, effectiveRange: nil) as? RichBlockBox {
            return box.kind
        }
        return .paragraph
    }

    static func paragraphContentRange(nsString: NSString, paragraphRange: NSRange) -> NSRange {
        var len = paragraphRange.length
        while len > 0 {
            let ch = nsString.character(at: paragraphRange.location + len - 1)
            if ch == 10 || ch == 13 {
                len -= 1
            } else {
                break
            }
        }
        return NSRange(location: paragraphRange.location, length: len)
    }

    static func isCodeBlock(_ kind: RichBlockKind) -> Bool {
        if case .codeBlock = kind { return true }
        return false
    }

    static func resolvedLinkURL(from raw: String) -> URL? {
        if let direct = URL(string: raw) {
            return direct
        }
        if let encoded = raw.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
           let url = URL(string: encoded) {
            return url
        }
        if raw.hasPrefix("/") {
            return URL(fileURLWithPath: raw)
        }
        return nil
    }

    // MARK: - Private Inline Token Scanner & Builder

    private indirect enum InlineNode {
        case text(String)
        case code(String)
        case bold([InlineNode])
        case italic([InlineNode])
        case boldItalic([InlineNode])
        case strike([InlineNode])
        case link(label: [InlineNode], url: String)
        case image(alt: String, path: String)
    }

    private static func buildInlineAttributedString(
        from raw: String,
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) -> NSAttributedString {
        guard !raw.isEmpty else { return NSAttributedString(string: "") }
        let nodes = scanInlineNodes(raw)
        let result = NSMutableAttributedString()
        appendInlineNodes(nodes, into: result, inheritedAttrs: [:], style: style, resolveImageURL: resolveImageURL)
        return result
    }

    private static func appendInlineNodes(
        _ nodes: [InlineNode],
        into target: NSMutableAttributedString,
        inheritedAttrs: [NSAttributedString.Key: Any],
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) {
        for node in nodes {
            switch node {
            case .text(let s):
                target.append(NSAttributedString(string: s, attributes: inheritedAttrs))

            case .code(let c):
                var attrs = inheritedAttrs
                attrs[.fujianCode] = true
                target.append(NSAttributedString(string: c, attributes: attrs))

            case .bold(let children):
                var attrs = inheritedAttrs
                attrs[.fujianBold] = true
                appendInlineNodes(children, into: target, inheritedAttrs: attrs, style: style, resolveImageURL: resolveImageURL)

            case .italic(let children):
                var attrs = inheritedAttrs
                attrs[.fujianItalic] = true
                appendInlineNodes(children, into: target, inheritedAttrs: attrs, style: style, resolveImageURL: resolveImageURL)

            case .boldItalic(let children):
                var attrs = inheritedAttrs
                attrs[.fujianBold] = true
                attrs[.fujianItalic] = true
                appendInlineNodes(children, into: target, inheritedAttrs: attrs, style: style, resolveImageURL: resolveImageURL)

            case .strike(let children):
                var attrs = inheritedAttrs
                attrs[.fujianStrike] = true
                appendInlineNodes(children, into: target, inheritedAttrs: attrs, style: style, resolveImageURL: resolveImageURL)

            case .link(let label, let url):
                var attrs = inheritedAttrs
                attrs[.fujianLink] = url
                if let resolved = resolvedLinkURL(from: url) {
                    attrs[.link] = resolved
                }
                attrs[.toolTip] = url
                appendInlineNodes(label, into: target, inheritedAttrs: attrs, style: style, resolveImageURL: resolveImageURL)

            case .image(let alt, let path):
                let att = NSTextAttachment()
                att.attachmentCell = ImageAttachmentCell(
                    alt: alt,
                    relativePath: path,
                    resolvedURL: resolveImageURL(path),
                    style: style
                )
                target.append(NSAttributedString(attachment: att))
            }
        }
    }

    private static func scanInlineNodes(_ text: String) -> [InlineNode] {
        let chars = Array(text)
        let count = chars.count
        var nodes: [InlineNode] = []
        var buffer = ""
        var i = 0

        func flushBuffer() {
            if !buffer.isEmpty {
                nodes.append(.text(buffer))
                buffer.removeAll(keepingCapacity: true)
            }
        }

        while i < count {
            // 1. Inline Image `![alt](url)`
            if chars[i] == "!", i + 1 < count, chars[i + 1] == "[",
               let parsed = matchBracketParen(chars: chars, bracketStart: i + 1) {
                flushBuffer()
                nodes.append(.image(alt: parsed.label, path: parsed.url))
                i = parsed.nextIndex
                continue
            }

            // 2. Inline Code `` `code` ``
            if chars[i] == "`" {
                if let closeIdx = findClosingSingle(chars: chars, from: i + 1, marker: "`"), closeIdx > i + 1 {
                    flushBuffer()
                    nodes.append(.code(String(chars[(i + 1)..<closeIdx])))
                    i = closeIdx + 1
                    continue
                }
            }

            // 3. Link `[label](url)`
            if chars[i] == "[",
               let parsed = matchBracketParen(chars: chars, bracketStart: i),
               !parsed.label.isEmpty,
               !parsed.url.isEmpty {
                flushBuffer()
                nodes.append(.link(label: scanInlineNodes(parsed.label), url: parsed.url))
                i = parsed.nextIndex
                continue
            }

            // 4. Bold + Italic `***text***`
            if i + 5 < count, chars[i] == "*", chars[i + 1] == "*", chars[i + 2] == "*",
               let closeIdx = findClosingTriple(chars: chars, from: i + 3, marker: "*"), closeIdx > i + 3 {
                flushBuffer()
                let inner = String(chars[(i + 3)..<closeIdx])
                nodes.append(.boldItalic(scanInlineNodes(inner)))
                i = closeIdx + 3
                continue
            }

            // 5. Bold `**text**` or `__text__`
            if i + 3 < count,
               (chars[i] == "*" && chars[i + 1] == "*") || (chars[i] == "_" && chars[i + 1] == "_") {
                let marker = chars[i]
                let allowOpen = marker == "*" || i == 0 || (!chars[i - 1].isLetter && !chars[i - 1].isNumber)
                if allowOpen,
                   let closeIdx = findClosingDouble(chars: chars, from: i + 2, marker: marker),
                   closeIdx > i + 2 {
                    flushBuffer()
                    let inner = String(chars[(i + 2)..<closeIdx])
                    nodes.append(.bold(scanInlineNodes(inner)))
                    i = closeIdx + 2
                    continue
                }
            }

            // 6. Strikethrough `~~text~~`
            if i + 3 < count, chars[i] == "~", chars[i + 1] == "~",
               let closeIdx = findClosingDouble(chars: chars, from: i + 2, marker: "~"),
               closeIdx > i + 2 {
                flushBuffer()
                let inner = String(chars[(i + 2)..<closeIdx])
                nodes.append(.strike(scanInlineNodes(inner)))
                i = closeIdx + 2
                continue
            }

            // 7. Italic `*text*` (single `*`, non-whitespace adjacent)
            if chars[i] == "*",
               i + 2 < count,
               chars[i + 1] != "*",
               !chars[i + 1].isWhitespace,
               let closeIdx = findClosingItalicStar(chars: chars, from: i + 1),
               closeIdx > i + 1 {
                flushBuffer()
                let inner = String(chars[(i + 1)..<closeIdx])
                nodes.append(.italic(scanInlineNodes(inner)))
                i = closeIdx + 1
                continue
            }

            buffer.append(chars[i])
            i += 1
        }

        flushBuffer()
        return nodes
    }

    private static func matchBracketParen(chars: [Character], bracketStart: Int) -> (label: String, url: String, nextIndex: Int)? {
        let count = chars.count
        var j = bracketStart + 1
        var bracketDepth = 1
        while j < count && bracketDepth > 0 {
            if chars[j] == "[" { bracketDepth += 1 }
            else if chars[j] == "]" { bracketDepth -= 1 }
            j += 1
        }
        guard bracketDepth == 0, j < count, chars[j] == "(" else { return nil }
        let label = String(chars[(bracketStart + 1)..<(j - 1)])

        var k = j + 1
        var parenDepth = 1
        while k < count && parenDepth > 0 {
            if chars[k].isNewline || chars[k] == " " || chars[k] == "\t" {
                return nil
            }
            if chars[k] == "(" { parenDepth += 1 }
            else if chars[k] == ")" { parenDepth -= 1 }
            k += 1
        }
        guard parenDepth == 0 else { return nil }
        let url = String(chars[(j + 1)..<(k - 1)])
        return (label, url, k)
    }

    private static func findClosingSingle(chars: [Character], from start: Int, marker: Character) -> Int? {
        var idx = start
        while idx < chars.count {
            if chars[idx] == marker { return idx }
            idx += 1
        }
        return nil
    }

    private static func findClosingDouble(chars: [Character], from start: Int, marker: Character) -> Int? {
        var idx = start
        while idx + 1 < chars.count {
            if chars[idx] == marker, chars[idx + 1] == marker {
                return idx
            }
            idx += 1
        }
        return nil
    }

    private static func findClosingTriple(chars: [Character], from start: Int, marker: Character) -> Int? {
        var idx = start
        while idx + 2 < chars.count {
            if chars[idx] == marker, chars[idx + 1] == marker, chars[idx + 2] == marker {
                return idx
            }
            idx += 1
        }
        return nil
    }

    private static func findClosingItalicStar(chars: [Character], from start: Int) -> Int? {
        var idx = start
        while idx < chars.count {
            if chars[idx] == "*" {
                if idx + 1 < chars.count && chars[idx + 1] == "*" {
                    idx += 2
                    continue
                }
                if idx > start && !chars[idx - 1].isWhitespace {
                    return idx
                }
            }
            idx += 1
        }
        return nil
    }

    // MARK: - Live Inline Completion Matcher

    private static func applyInlineCompletionIfMatched(
        in storage: NSTextStorage,
        range: NSRange,
        cursor: Int,
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) -> Int? {
        guard range.length >= 3 else { return nil }
        let sub = (storage.string as NSString).substring(with: range)

        enum CompletionKind {
            case image
            case code
            case link
            case boldItalic
            case bold
            case strike
            case italic
        }

        let rules: [(String, CompletionKind)] = [
            (#"!\[([^\]]*)\]\(([^)\s]+)\)"#, .image),
            (#"`([^`\n]+)`"#, .code),
            (#"(?<!!)\[([^\]]+)\]\(([^)\s]+)\)"#, .link),
            (#"\*\*\*([^*\n]+)\*\*\*"#, .boldItalic),
            (#"\*\*([^*\n]+)\*\*"#, .bold),
            (#"~~([^~\n]+)~~"#, .strike),
            (#"(?<!\*)\*([^*\s\n][^*\n]*?)\*(?!\*)"#, .italic)
        ]

        let nsSub = sub as NSString
        for (pattern, kind) in rules {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: sub, range: NSRange(location: 0, length: nsSub.length)) else {
                continue
            }

            let replacement: NSAttributedString?
            switch kind {
            case .image:
                let alt = nsSub.substring(with: match.range(at: 1))
                let path = nsSub.substring(with: match.range(at: 2))
                let att = NSTextAttachment()
                att.attachmentCell = ImageAttachmentCell(
                    alt: alt,
                    relativePath: path,
                    resolvedURL: resolveImageURL(path),
                    style: style
                )
                replacement = NSAttributedString(attachment: att)

            case .code:
                let inner = nsSub.substring(with: match.range(at: 1))
                replacement = NSAttributedString(string: inner, attributes: [.fujianCode: true])

            case .link:
                let label = nsSub.substring(with: match.range(at: 1))
                let url = nsSub.substring(with: match.range(at: 2))
                if url.isEmpty {
                    replacement = nil
                } else {
                    let built = NSMutableAttributedString(
                        attributedString: buildInlineAttributedString(from: label, style: style, resolveImageURL: resolveImageURL)
                    )
                    let r = NSRange(location: 0, length: built.length)
                    built.addAttribute(.fujianLink, value: url, range: r)
                    built.addAttribute(.toolTip, value: url, range: r)
                    if let resolved = resolvedLinkURL(from: url) {
                        built.addAttribute(.link, value: resolved, range: r)
                    }
                    replacement = built
                }

            case .boldItalic:
                let inner = nsSub.substring(with: match.range(at: 1))
                replacement = NSAttributedString(string: inner, attributes: [.fujianBold: true, .fujianItalic: true])

            case .bold:
                let inner = nsSub.substring(with: match.range(at: 1))
                replacement = NSAttributedString(string: inner, attributes: [.fujianBold: true])

            case .strike:
                let inner = nsSub.substring(with: match.range(at: 1))
                replacement = NSAttributedString(string: inner, attributes: [.fujianStrike: true])

            case .italic:
                let inner = nsSub.substring(with: match.range(at: 1))
                replacement = inner.hasSuffix(" ") ? nil : NSAttributedString(string: inner, attributes: [.fujianItalic: true])
            }

            guard let replacement else { continue }

            let absRange = NSRange(location: range.location + match.range.location, length: match.range.length)
            // Preserve paragraph's `.fujianBlock` attribute on the replacement span
            let blockVal = storage.attribute(.fujianBlock, at: absRange.location, effectiveRange: nil)
                ?? RichBlockBox(.paragraph)
            let mutRep = NSMutableAttributedString(attributedString: replacement)
            mutRep.addAttribute(.fujianBlock, value: blockVal, range: NSRange(location: 0, length: mutRep.length))

            storage.beginEditing()
            storage.replaceCharacters(in: absRange, with: mutRep)
            storage.endEditing()

            let delta = absRange.length - mutRep.length
            if cursor >= NSMaxRange(absRange) {
                return cursor - delta
            } else if cursor > absRange.location {
                return absRange.location + mutRep.length
            }
            return cursor
        }
        return nil
    }

    // MARK: - Inline Serialization Helpers

    private static func serializeInlineMarkdown(in storage: NSTextStorage, range: NSRange) -> String {
        guard range.length > 0 else { return "" }
        let nsString = storage.string as NSString
        var out = ""

        storage.enumerateAttributes(in: range, options: []) { attrs, runRange, _ in
            if let attachment = attrs[.attachment] as? NSTextAttachment {
                if let img = attachment.attachmentCell as? ImageAttachmentCell {
                    out += "![\(img.alt)](\(img.relativePath))"
                } else if attachment.attachmentCell is DividerAttachmentCell {
                    out += "---"
                }
                return
            }

            let text = nsString.substring(with: runRange)
                .replacingOccurrences(of: attachmentCharString, with: "")
            guard !text.isEmpty else { return }

            let isCode = (attrs[.fujianCode] as? Bool) == true
            let isBold = (attrs[.fujianBold] as? Bool) == true
            let isItalic = (attrs[.fujianItalic] as? Bool) == true
            let isStrike = (attrs[.fujianStrike] as? Bool) == true
            let linkURL = attrs[.fujianLink] as? String

            var formatted = text
            if isCode {
                formatted = "`\(formatted)`"
            } else {
                if isBold && isItalic {
                    formatted = wrapPreservingEdgeSpaces(formatted, marker: "***")
                } else if isBold {
                    formatted = wrapPreservingEdgeSpaces(formatted, marker: "**")
                } else if isItalic {
                    formatted = wrapPreservingEdgeSpaces(formatted, marker: "*")
                }
                if isStrike {
                    formatted = wrapPreservingEdgeSpaces(formatted, marker: "~~")
                }
            }

            if let linkURL, !linkURL.isEmpty {
                formatted = "[\(formatted)](\(linkURL))"
            }
            out += formatted
        }
        return out
    }

    private static func plainInlineText(in storage: NSTextStorage, range: NSRange) -> String {
        guard range.length > 0 else { return "" }
        let nsString = storage.string as NSString
        var out = ""
        storage.enumerateAttributes(in: range, options: []) { attrs, runRange, _ in
            if let attachment = attrs[.attachment] as? NSTextAttachment {
                if let img = attachment.attachmentCell as? ImageAttachmentCell {
                    out += img.alt.isEmpty ? "[图片]" : "[图片: \(img.alt)]"
                }
                return
            }
            out += nsString.substring(with: runRange).replacingOccurrences(of: attachmentCharString, with: "")
        }
        return out
    }

    private static func wrapPreservingEdgeSpaces(_ text: String, marker: String) -> String {
        let leadingCount = text.prefix(while: { $0 == " " }).count
        let trailingCount = text.reversed().prefix(while: { $0 == " " }).count
        let core = text.trimmingCharacters(in: CharacterSet(charactersIn: " "))
        guard !core.isEmpty else { return text }
        let lead = String(repeating: " ", count: leadingCount)
        let trail = String(repeating: " ", count: trailingCount)
        return "\(lead)\(marker)\(core)\(marker)\(trail)"
    }

    private static func stripLeadingAttachment(in storage: NSTextStorage, range: NSRange) -> NSRange {
        guard range.length > 0,
              storage.attribute(.attachment, at: range.location, effectiveRange: nil) != nil else {
            return range
        }
        return NSRange(location: range.location + 1, length: range.length - 1)
    }

    private static func paragraphStartsWithExpectedAttachment(
        _ storage: NSTextStorage,
        paragraphRange: NSRange,
        kind: RichBlockKind
    ) -> Bool {
        guard paragraphRange.length > 0,
              let att = storage.attribute(.attachment, at: paragraphRange.location, effectiveRange: nil) as? NSTextAttachment else {
            return false
        }
        switch kind {
        case .bullet:
            return att.attachmentCell is BulletAttachmentCell
        case .numbered:
            return att.attachmentCell is NumberedAttachmentCell
        case .checkbox:
            return att.attachmentCell is CheckboxAttachmentCell
        default:
            return false
        }
    }

    private static func paragraphHasStandaloneAttachment(_ storage: NSTextStorage, paragraphRange: NSRange) -> Bool {
        guard paragraphRange.length > 0,
              let att = storage.attribute(.attachment, at: paragraphRange.location, effectiveRange: nil) as? NSTextAttachment else {
            return false
        }
        return att.attachmentCell is DividerAttachmentCell || att.attachmentCell is ImageAttachmentCell
    }

    private static func refreshAttachmentCell(
        _ attachment: NSTextAttachment,
        style: RichMarkdownStyle,
        resolveImageURL: (String) -> URL?
    ) {
        if let bullet = attachment.attachmentCell as? BulletAttachmentCell {
            bullet.style = style
        } else if let num = attachment.attachmentCell as? NumberedAttachmentCell {
            num.style = style
        } else if let cb = attachment.attachmentCell as? CheckboxAttachmentCell {
            cb.style = style
        } else if let div = attachment.attachmentCell as? DividerAttachmentCell {
            div.style = style
        } else if let img = attachment.attachmentCell as? ImageAttachmentCell {
            img.style = style
            if img.resolvedURL == nil {
                img.resolvedURL = resolveImageURL(img.relativePath)
            }
        }
    }

    // MARK: - Block Typography & Paragraph Styles

    private static func paragraphStyle(
        for kind: RichBlockKind,
        isImplicitTitle: Bool,
        style: RichMarkdownStyle
    ) -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.lineBreakMode = .byWordWrapping
        p.lineSpacing = 5.5

        if isImplicitTitle {
            p.paragraphSpacing = 8
            return p
        }

        switch kind {
        case .paragraph:
            p.paragraphSpacing = 4

        case .heading(let level):
            p.lineSpacing = 4
            p.paragraphSpacingBefore = level == 1 ? 6 : 4
            p.paragraphSpacing = level == 1 ? 7 : 5

        case .quote:
            p.firstLineHeadIndent = 14
            p.headIndent = 14
            p.tailIndent = -8
            p.lineSpacing = 5
            p.paragraphSpacing = 4

        case .bullet:
            p.firstLineHeadIndent = 0
            p.headIndent = 16
            p.paragraphSpacing = 3.5

        case .numbered(let n):
            let indent: CGFloat = n >= 10 ? 27 : 22
            p.firstLineHeadIndent = 0
            p.headIndent = indent
            p.paragraphSpacing = 3.5

        case .checkbox:
            p.firstLineHeadIndent = 0
            p.headIndent = 22
            p.paragraphSpacing = 3.5

        case .codeBlock:
            p.firstLineHeadIndent = 11
            p.headIndent = 11
            p.tailIndent = -10
            p.lineSpacing = 3.2
            p.paragraphSpacing = 1.5

        case .divider:
            p.lineSpacing = 2
            p.paragraphSpacingBefore = 2
            p.paragraphSpacing = 2

        case .image:
            p.lineSpacing = 2
            p.paragraphSpacingBefore = 5
            p.paragraphSpacing = 5
        }
        return p
    }

    private static func blockBaseFont(
        for kind: RichBlockKind,
        isImplicitTitle: Bool,
        style: RichMarkdownStyle
    ) -> NSFont {
        if isImplicitTitle {
            return FuJianTypography.nsTitleFont(style.fontSize + 2.5, mode: style.fontMode)
        }
        switch kind {
        case .heading(let level):
            let extra: CGFloat = level == 1 ? 4.2 : (level == 2 ? 2.4 : (level == 3 ? 1.2 : 0.4))
            return FuJianTypography.nsTitleFont(style.fontSize + extra, mode: style.fontMode)
        case .codeBlock:
            return NSFont.monospacedSystemFont(ofSize: max(12, style.fontSize - 2.0), weight: .regular)
        default:
            return FuJianTypography.nsBodyFont(style.fontSize, mode: style.fontMode)
        }
    }

    private static func blockBaseColor(
        for kind: RichBlockKind,
        isImplicitTitle: Bool,
        style: RichMarkdownStyle
    ) -> NSColor {
        if isImplicitTitle {
            return style.titleColor
        }
        switch kind {
        case .heading, .codeBlock:
            return style.titleColor
        case .quote:
            return style.bodyColor
        default:
            return style.bodyColor
        }
    }

    // MARK: - Line Block Parsers

    static func isDividerLine(_ trimmed: String) -> Bool {
        let compact = trimmed.replacingOccurrences(of: " ", with: "")
        return compact == "---" || compact == "***" || compact == "___"
    }

    private static func parseStandaloneImage(_ trimmed: String) -> (alt: String, path: String)? {
        let refs = NoteText.imageReferences(in: trimmed)
        guard refs.count == 1, refs[0].markdownToken == trimmed else { return nil }
        return (refs[0].alt, refs[0].path)
    }

    private static func parseHeading(_ trimmed: String) -> (level: Int, text: String)? {
        var level = 0
        for ch in trimmed {
            if ch == "#" { level += 1 } else { break }
        }
        guard level >= 1, level <= 6 else { return nil }
        let rest = trimmed.dropFirst(level)
        guard rest.hasPrefix(" ") else { return nil }
        return (level, String(rest).trimmingCharacters(in: .whitespaces))
    }

    private static func parseCheckbox(_ trimmed: String) -> (checked: Bool, text: String)? {
        for marker in ["- ", "* ", "+ "] where trimmed.hasPrefix(marker) {
            let rest = Array(trimmed.dropFirst(marker.count))
            guard rest.count >= 3, rest[0] == "[", rest[2] == "]" else { continue }
            let state = rest[1]
            guard state == " " || state == "x" || state == "X" else { continue }
            if rest.count == 3 {
                return (state != " ", "")
            }
            guard rest[3] == " " else { continue }
            return (state != " ", String(rest.dropFirst(4)))
        }
        return nil
    }

    private static func matchLiveCheckboxPrefix(_ line: String) -> (checked: Bool, length: Int)? {
        let candidates: [(String, Bool)] = [
            ("- [ ] ", false), ("* [ ] ", false), ("+ [ ] ", false),
            ("[ ] ", false), ("[] ", false),
            ("- [x] ", true), ("- [X] ", true), ("* [x] ", true),
            ("[x] ", true), ("[X] ", true)
        ]
        for (prefix, checked) in candidates where line.hasPrefix(prefix) {
            return (checked, (prefix as NSString).length)
        }
        return nil
    }

    private static func parseNumbered(_ trimmed: String) -> (number: Int, text: String)? {
        guard let r = trimmed.range(of: #"^\d{1,3}\.\s+"#, options: .regularExpression) else { return nil }
        let prefix = trimmed[..<r.upperBound]
        let digits = prefix.prefix(while: \.isNumber)
        let n = Int(digits) ?? 1
        let text = String(trimmed[r.upperBound...])
        return (n, text)
    }

    private static func parseBullet(_ trimmed: String) -> String? {
        for marker in ["- ", "* ", "+ "] where trimmed.hasPrefix(marker) {
            return String(trimmed.dropFirst(marker.count))
        }
        return nil
    }

    private static func parseQuote(_ rawLine: String) -> String? {
        let ltrimmed = rawLine.drop(while: { $0 == " " || $0 == "\t" })
        guard ltrimmed.first == ">" else { return nil }
        var rest = ltrimmed.dropFirst()
        if rest.first == " " {
            rest = rest.dropFirst()
        }
        return String(rest)
    }
}
