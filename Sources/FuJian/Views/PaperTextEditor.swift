import AppKit
import FuJianCore
import SwiftUI

/// WYSIWYG Rich Markdown `NSTextView` (TextKit 1):
/// - Renders pasted or typed Markdown (`##`, `>`, `**bold**`, `` `code` ``, `[label](url)`, `- [ ]`, `-`, `1.`, `---`, ```` ``` ````, `![img](path)`)
///   directly in visual form without exposing raw Markdown syntax characters,
/// - Draws cohesive block backgrounds for blockquotes (left accent bar + tinted wash) and code blocks,
/// - Supports inline clickable checkboxes, clickable links, inline scaled images, and 100% native bottom-up text drag-selection.
fileprivate final class WritingPaperTextView: NSTextView {
    private static let supportedImageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "tiff", "tif", "bmp"
    ]

    var richStyle: RichMarkdownStyle?
    var onSaveImageAttachment: ((Data, String) -> String?)?
    var onResolveImageURL: ((String) -> URL?)?
    var onSyncMarkdown: ((String) -> Void)?

    var suppressCursorRects = false {
        didSet {
            if suppressCursorRects != oldValue {
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func resetCursorRects() {
        if suppressCursorRects {
            addCursorRect(visibleRect, cursor: .arrow)
            return
        }
        super.resetCursorRects()
    }

    // MARK: - Custom Blockquote, Code Card & H1 Divider Backgrounds

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let storage = textStorage,
              let lm = layoutManager,
              let tc = textContainer,
              let style = richStyle,
              storage.length > 0 else {
            return
        }

        let nsString = storage.string as NSString
        let origin = textContainerOrigin
        let contentWidth = max(80, bounds.width - textContainerInset.width * 2)

        enum GroupKind: Equatable {
            case quote
            case code
            case h1
        }

        var groups: [(kind: GroupKind, range: NSRange)] = []
        var index = 0
        while index < nsString.length {
            let pRange = nsString.paragraphRange(for: NSRange(location: index, length: 0))
            let bKind = RichMarkdownCodec.blockKind(in: storage, paragraphRange: pRange)
            let gKind: GroupKind? = {
                switch bKind {
                case .quote: return .quote
                case .codeBlock: return .code
                case .heading(1): return .h1
                default: return nil
                }
            }()

            if let gKind {
                if (gKind == .quote || gKind == .code),
                   let last = groups.last,
                   last.kind == gKind,
                   NSMaxRange(last.range) == pRange.location {
                    groups[groups.count - 1].range = NSUnionRange(last.range, pRange)
                } else {
                    groups.append((gKind, pRange))
                }
            }
            index = NSMaxRange(pRange)
        }

        for grp in groups {
            var trimmed = grp.range
            if trimmed.length > 1 {
                let lastChar = nsString.character(at: NSMaxRange(trimmed) - 1)
                if lastChar == 10 || lastChar == 13 {
                    trimmed.length -= 1
                }
            }
            let glyphRange = lm.glyphRange(forCharacterRange: trimmed, actualCharacterRange: nil)
            var bRect = lm.boundingRect(forGlyphRange: glyphRange, in: tc)
            if bRect.height < 14 {
                bRect.size.height = max(18, style.fontSize * 1.25)
            }

            switch grp.kind {
            case .quote:
                let cardRect = NSRect(
                    x: origin.x,
                    y: origin.y + bRect.minY - 3,
                    width: contentWidth,
                    height: bRect.height + 4
                )
                let radius: CGFloat = style.isKawaii ? 8 : 5
                let bgPath = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)
                style.quoteWashColor.setFill()
                bgPath.fill()

                let barRect = NSRect(
                    x: cardRect.minX + 3,
                    y: cardRect.minY + 4,
                    width: 3.2,
                    height: max(8, cardRect.height - 8)
                )
                let barPath = NSBezierPath(roundedRect: barRect, xRadius: 1.6, yRadius: 1.6)
                style.quoteBarColor.setFill()
                barPath.fill()

            case .code:
                let cardRect = NSRect(
                    x: origin.x - 2,
                    y: origin.y + bRect.minY - 5,
                    width: contentWidth + 4,
                    height: bRect.height + 8
                )
                let radius: CGFloat = style.isKawaii ? 10 : 6
                let bgPath = NSBezierPath(roundedRect: cardRect, xRadius: radius, yRadius: radius)
                style.codeCardBg.setFill()
                bgPath.fill()
                style.codeCardBorder.setStroke()
                bgPath.lineWidth = style.isManga ? 1.5 : 0.85
                bgPath.stroke()

            case .h1:
                let y = floor(origin.y + bRect.maxY - 2) + 0.5
                let rule = NSBezierPath()
                rule.move(to: NSPoint(x: origin.x, y: y))
                rule.line(to: NSPoint(x: origin.x + contentWidth, y: y))
                rule.lineWidth = 0.9
                style.dividerColor.setStroke()
                rule.stroke()
            }
        }
    }

    // MARK: - Interactive Checkboxes & Inline Images

    override func mouseDown(with event: NSEvent) {
        if let storage = textStorage,
           let lm = layoutManager,
           let tc = textContainer,
           let style = richStyle,
           storage.length > 0 {
            let viewPt = convert(event.locationInWindow, from: nil)
            let tcPt = NSPoint(x: viewPt.x - textContainerOrigin.x, y: viewPt.y - textContainerOrigin.y)
            var fraction: CGFloat = 0
            let glyphIdx = lm.glyphIndex(for: tcPt, in: tc, fractionOfDistanceThroughGlyph: &fraction)
            if glyphIdx < lm.numberOfGlyphs {
                let glyphRect = lm.boundingRect(forGlyphRange: NSRange(location: glyphIdx, length: 1), in: tc)
                if glyphRect.insetBy(dx: -4, dy: -4).contains(tcPt) {
                    let charIdx = lm.characterIndexForGlyph(at: glyphIdx)
                    if charIdx < storage.length,
                       let att = storage.attribute(.attachment, at: charIdx, effectiveRange: nil) as? NSTextAttachment {
                        if let checkbox = att.attachmentCell as? CheckboxAttachmentCell {
                            let newState = !checkbox.isChecked
                            checkbox.isChecked = newState
                            let pRange = (storage.string as NSString).paragraphRange(for: NSRange(location: charIdx, length: 0))
                            storage.addAttribute(.fujianBlock, value: RichBlockBox(.checkbox(newState)), range: pRange)
                            RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                            didChangeText()
                            needsDisplay = true
                            return
                        } else if let imgCell = att.attachmentCell as? ImageAttachmentCell,
                                  let url = imgCell.resolvedURL ?? onResolveImageURL?(imgCell.relativePath) {
                            let badgeRect = imgCell.openBadgeRect(in: glyphRect)
                            if event.clickCount >= 2 || badgeRect.insetBy(dx: -4, dy: -4).contains(tcPt) {
                                NSWorkspace.shared.open(url)
                                return
                            }
                        }
                    }
                }
            }
        }
        super.mouseDown(with: event)
    }

    // MARK: - Smart Copy, Paste & Drag-Drop

    override func copy(_ sender: Any?) {
        guard let storage = textStorage else {
            super.copy(sender)
            return
        }
        let sel = selectedRange()
        guard sel.length > 0 else { return }

        let pb = NSPasteboard.general
        pb.clearContents()

        // Single selected image attachment -> copy NSImage directly
        if sel.length == 1,
           let att = storage.attribute(.attachment, at: sel.location, effectiveRange: nil) as? NSTextAttachment,
           let imgCell = att.attachmentCell as? ImageAttachmentCell,
           let image = imgCell.loadedImage {
            pb.writeObjects([image])
            return
        }

        let readable = RichMarkdownCodec.plainReadableText(from: storage, in: sel)
        let subAttr = storage.attributedSubstring(from: sel)
        if let rtf = try? subAttr.data(
            from: NSRange(location: 0, length: subAttr.length),
            documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]
        ) {
            pb.setData(rtf, forType: .rtf)
        }
        pb.setString(readable, forType: .string)
    }

    override func paste(_ sender: Any?) {
        let pb = NSPasteboard.general
        if insertImagesFromPasteboardIfPresent(pb) {
            return
        }

        guard let rawText = pb.string(forType: .string), !rawText.isEmpty,
              let storage = textStorage,
              let style = richStyle else {
            super.pasteAsPlainText(sender)
            return
        }

        let sel = selectedRange()
        let currentKind = currentParagraphBlockKind(at: sel.location)

        // Inside a code block, paste raw code lines literally
        if case .codeBlock(let lang) = currentKind {
            let normalized = rawText
                .replacingOccurrences(of: "\r\n", with: "\n")
                .replacingOccurrences(of: "\r", with: "\n")
            if shouldChangeText(in: sel, replacementString: normalized) {
                let codeAttr = NSAttributedString(
                    string: normalized,
                    attributes: [.fujianBlock: RichBlockBox(.codeBlock(lang))]
                )
                storage.beginEditing()
                storage.replaceCharacters(in: sel, with: codeAttr)
                storage.endEditing()
                RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                let endLoc = min(storage.length, sel.location + (normalized as NSString).length)
                setSelectedRange(NSRange(location: endLoc, length: 0))
                didChangeText()
            }
            return
        }

        // Rich auto-conversion when pasted text contains Markdown syntax!
        if RichMarkdownCodec.containsMarkdownSyntax(rawText) {
            let parsed = RichMarkdownCodec.attributedString(
                from: rawText,
                style: style,
                resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) }
            )
            let mut = NSMutableAttributedString(attributedString: parsed)

            // If pasting a multi-line block mid-line, split cleanly onto a new line
            let ns = storage.string as NSString
            let isMidLine = sel.location > 0 && sel.location <= ns.length && ns.character(at: sel.location - 1) != 10
            let isMultiLineBlock = rawText.contains("\n") || firstBlockIsStructural(in: mut)
            if isMidLine && isMultiLineBlock {
                mut.insert(NSAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(currentKind)]), at: 0)
            }

            if shouldChangeText(in: sel, replacementString: mut.string) {
                storage.beginEditing()
                storage.replaceCharacters(in: sel, with: mut)
                storage.endEditing()
                RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                let endLoc = min(storage.length, sel.location + mut.length)
                setSelectedRange(NSRange(location: endLoc, length: 0))
                RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: endLoc, style: style)
                scrollRangeToVisible(NSRange(location: endLoc, length: 0))
                didChangeText()
            }
            return
        }

        super.pasteAsPlainText(sender)
    }

    // MARK: - Smart Return, Backspace & Cmd+B / Cmd+I / Cmd+E Shortcuts

    override func insertNewline(_ sender: Any?) {
        guard !hasMarkedText(),
              let storage = textStorage,
              let style = richStyle else {
            super.insertNewline(sender)
            return
        }

        let ns = storage.string as NSString
        let sel = selectedRange()
        let probe = sel.location > 0 && sel.location == ns.length
            ? (ns.character(at: ns.length - 1) == 10 ? sel.location : sel.location - 1)
            : min(sel.location, max(0, ns.length - 1))

        if ns.length > 0 && probe < ns.length {
            let pRange = ns.paragraphRange(for: NSRange(location: probe, length: 0))
            let contentRange = RichMarkdownCodec.paragraphContentRange(nsString: ns, paragraphRange: pRange)
            let kind = RichMarkdownCodec.blockKind(in: storage, paragraphRange: pRange)
            let lineText = ns.substring(with: contentRange)
            let trimmed = lineText.trimmingCharacters(in: .whitespaces)

            // 1. `---` + Return -> horizontal divider + fresh paragraph line
            if kind == .paragraph && RichMarkdownCodec.isDividerLine(trimmed) {
                let att = NSTextAttachment()
                att.attachmentCell = DividerAttachmentCell(style: style)
                let rep = NSMutableAttributedString(attachment: att)
                rep.addAttribute(.fujianBlock, value: RichBlockBox(.divider), range: NSRange(location: 0, length: 1))
                rep.append(NSAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(.paragraph)]))
                if shouldChangeText(in: contentRange, replacementString: rep.string) {
                    storage.replaceCharacters(in: contentRange, with: rep)
                    RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                    let nextLoc = min(storage.length, contentRange.location + 2)
                    setSelectedRange(NSRange(location: nextLoc, length: 0))
                    RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: nextLoc, style: style)
                    didChangeText()
                }
                return
            }

            // 2. ` ```lang ` + Return -> open fenced code card immediately
            if kind == .paragraph && trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                if shouldChangeText(in: contentRange, replacementString: "") {
                    storage.replaceCharacters(in: contentRange, with: "")
                    let newNS = storage.string as NSString
                    if contentRange.location < newNS.length {
                        let newP = newNS.paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                        storage.addAttribute(.fujianBlock, value: RichBlockBox(.codeBlock(lang)), range: newP)
                    } else {
                        let nl = NSAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(.codeBlock(lang))])
                        storage.append(nl)
                    }
                    RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                    let loc = min(contentRange.location, storage.length)
                    setSelectedRange(NSRange(location: loc, length: 0))
                    RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: loc, style: style)
                    didChangeText()
                }
                return
            }

            // 3. List / Checkbox continuation or exit on empty item
            if kind.hasLeadingAttachment {
                let bodyText = lineText.replacingOccurrences(of: RichMarkdownCodec.attachmentCharString, with: "")
                    .trimmingCharacters(in: .whitespaces)
                if bodyText.isEmpty {
                    // Empty bullet / checkbox / numbered item -> exit back to plain paragraph
                    if shouldChangeText(in: contentRange, replacementString: "") {
                        storage.replaceCharacters(in: contentRange, with: "")
                        let newNS = storage.string as NSString
                        if contentRange.location < newNS.length {
                            let newP = newNS.paragraphRange(for: NSRange(location: contentRange.location, length: 0))
                            storage.addAttribute(.fujianBlock, value: RichBlockBox(.paragraph), range: newP)
                        }
                        RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                        setSelectedRange(NSRange(location: contentRange.location, length: 0))
                        RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: contentRange.location, style: style)
                        didChangeText()
                    }
                    return
                } else {
                    let nextKind: RichBlockKind
                    let nextAttachment = NSTextAttachment()
                    switch kind {
                    case .bullet:
                        nextKind = .bullet
                        nextAttachment.attachmentCell = BulletAttachmentCell(style: style)
                    case .checkbox:
                        nextKind = .checkbox(false)
                        nextAttachment.attachmentCell = CheckboxAttachmentCell(isChecked: false, style: style)
                    case .numbered(let n):
                        nextKind = .numbered(n + 1)
                        nextAttachment.attachmentCell = NumberedAttachmentCell(number: n + 1, style: style)
                    default:
                        nextKind = .paragraph
                    }

                    let ins = NSMutableAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(kind)])
                    let prefix = NSMutableAttributedString(attachment: nextAttachment)
                    prefix.addAttribute(.fujianBlock, value: RichBlockBox(nextKind), range: NSRange(location: 0, length: 1))
                    ins.append(prefix)

                    if shouldChangeText(in: sel, replacementString: ins.string) {
                        storage.replaceCharacters(in: sel, with: ins)
                        // Ensure the rest of the split line also carries `nextKind`
                        let newLoc = sel.location + ins.length
                        let newNS = storage.string as NSString
                        let nextP = newNS.paragraphRange(for: NSRange(location: min(newLoc - 1, newNS.length - 1), length: 0))
                        storage.addAttribute(.fujianBlock, value: RichBlockBox(nextKind), range: nextP)
                        RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                        setSelectedRange(NSRange(location: newLoc, length: 0))
                        RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: newLoc, style: style)
                        didChangeText()
                    }
                    return
                }
            }

            // 4. Empty Quote or trailing empty Code Block line -> exit back to plain paragraph
            if kind == .quote && trimmed.isEmpty {
                storage.addAttribute(.fujianBlock, value: RichBlockBox(.paragraph), range: pRange)
                RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: sel.location, style: style)
                didChangeText()
                needsDisplay = true
                return
            }

            if case .codeBlock = kind, trimmed.isEmpty {
                let nextPStart = NSMaxRange(pRange)
                let isLastLineOfCode: Bool = {
                    guard nextPStart < ns.length else { return true }
                    let nextP = ns.paragraphRange(for: NSRange(location: nextPStart, length: 0))
                    return !RichMarkdownCodec.isCodeBlock(RichMarkdownCodec.blockKind(in: storage, paragraphRange: nextP))
                }()
                if isLastLineOfCode {
                    storage.addAttribute(.fujianBlock, value: RichBlockBox(.paragraph), range: pRange)
                    RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                    RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: sel.location, style: style)
                    didChangeText()
                    needsDisplay = true
                    return
                }
            }

            // 5. Heading / Divider / Image + Return -> start normal body paragraph on the new line
            if case .heading = kind {
                if shouldChangeText(in: sel, replacementString: "\n") {
                    storage.replaceCharacters(in: sel, with: NSAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(kind)]))
                    let newLoc = sel.location + 1
                    let newNS = storage.string as NSString
                    if newLoc < newNS.length {
                        let nextP = newNS.paragraphRange(for: NSRange(location: newLoc, length: 0))
                        storage.addAttribute(.fujianBlock, value: RichBlockBox(.paragraph), range: nextP)
                    }
                    RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                    setSelectedRange(NSRange(location: newLoc, length: 0))
                    RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: newLoc, style: style)
                    didChangeText()
                }
                return
            }
        }

        super.insertNewline(sender)
    }

    override func deleteBackward(_ sender: Any?) {
        if !hasMarkedText(),
           let storage = textStorage,
           let style = richStyle,
           storage.length > 0 {
            let sel = selectedRange()
            if sel.length == 0 && sel.location <= storage.length {
                let ns = storage.string as NSString
                let probe = min(sel.location, max(0, ns.length - 1))
                let pRange = ns.paragraphRange(for: NSRange(location: probe, length: 0))
                let kind = RichMarkdownCodec.blockKind(in: storage, paragraphRange: pRange)

                // Backspace at column 0 of Heading / Quote / single Code line -> convert to plain paragraph first
                if sel.location == pRange.location {
                    switch kind {
                    case .heading, .quote, .codeBlock:
                        storage.addAttribute(.fujianBlock, value: RichBlockBox(.paragraph), range: pRange)
                        RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                        RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: sel.location, style: style)
                        didChangeText()
                        needsDisplay = true
                        return
                    default:
                        break
                    }
                }

                // Backspace right after leading bullet / checkbox / numbered marker -> convert to plain paragraph
                if kind.hasLeadingAttachment && sel.location == pRange.location + 1 {
                    let markerRange = NSRange(location: pRange.location, length: 1)
                    if shouldChangeText(in: markerRange, replacementString: "") {
                        storage.replaceCharacters(in: markerRange, with: "")
                        let newNS = storage.string as NSString
                        if pRange.location < newNS.length {
                            let newP = newNS.paragraphRange(for: NSRange(location: pRange.location, length: 0))
                            storage.addAttribute(.fujianBlock, value: RichBlockBox(.paragraph), range: newP)
                        }
                        RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
                        setSelectedRange(NSRange(location: pRange.location, length: 0))
                        RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: pRange.location, style: style)
                        didChangeText()
                    }
                    return
                }
            }
        }
        super.deleteBackward(sender)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags == .command, let chars = event.charactersIgnoringModifiers?.lowercased() {
            switch chars {
            case "b":
                toggleInlineAttribute(.fujianBold)
                return true
            case "i":
                toggleInlineAttribute(.fujianItalic)
                return true
            case "e":
                toggleInlineAttribute(.fujianCode)
                return true
            default:
                break
            }
        }
        return super.performKeyEquivalent(with: event)
    }

    private func toggleInlineAttribute(_ key: NSAttributedString.Key) {
        guard let storage = textStorage, let style = richStyle else { return }
        let sel = selectedRange()
        guard sel.length > 0 else { return }

        var allEnabled = true
        storage.enumerateAttribute(key, in: sel, options: []) { val, _, stop in
            if (val as? Bool) != true {
                allEnabled = false
                stop.pointee = true
            }
        }

        storage.beginEditing()
        if allEnabled {
            storage.removeAttribute(key, range: sel)
        } else {
            storage.addAttribute(key, value: true, range: sel)
        }
        storage.endEditing()
        RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
        setSelectedRange(sel)
        didChangeText()
    }

    // MARK: - Context Menu

    override func menu(for event: NSEvent) -> NSMenu? {
        let baseMenu = super.menu(for: event) ?? NSMenu()
        guard let storage = textStorage else { return baseMenu }

        // Check if right-clicking an inline image attachment
        if let lm = layoutManager, let tc = textContainer, storage.length > 0 {
            let viewPt = convert(event.locationInWindow, from: nil)
            let tcPt = NSPoint(x: viewPt.x - textContainerOrigin.x, y: viewPt.y - textContainerOrigin.y)
            var fraction: CGFloat = 0
            let glyphIdx = lm.glyphIndex(for: tcPt, in: tc, fractionOfDistanceThroughGlyph: &fraction)
            if glyphIdx < lm.numberOfGlyphs {
                let charIdx = lm.characterIndexForGlyph(at: glyphIdx)
                if charIdx < storage.length,
                   let att = storage.attribute(.attachment, at: charIdx, effectiveRange: nil) as? NSTextAttachment,
                   let imgCell = att.attachmentCell as? ImageAttachmentCell {
                    baseMenu.insertItem(NSMenuItem.separator(), at: 0)
                    if let url = imgCell.resolvedURL ?? onResolveImageURL?(imgCell.relativePath) {
                        let openItem = NSMenuItem(title: "使用系统预览打开原图", action: #selector(handleOpenImageMenuItem(_:)), keyEquivalent: "")
                        openItem.target = self
                        openItem.representedObject = url
                        baseMenu.insertItem(openItem, at: 0)
                    }
                    if let nsImg = imgCell.loadedImage {
                        let copyImgItem = NSMenuItem(title: "复制此图片", action: #selector(handleCopyImageMenuItem(_:)), keyEquivalent: "")
                        copyImgItem.target = self
                        copyImgItem.representedObject = nsImg
                        baseMenu.insertItem(copyImgItem, at: 0)
                    }
                }
            }
        }

        baseMenu.addItem(NSMenuItem.separator())
        let copyMDItem = NSMenuItem(title: "复制 Markdown 源码", action: #selector(handleCopyRawMarkdown), keyEquivalent: "")
        copyMDItem.target = self
        baseMenu.addItem(copyMDItem)
        return baseMenu
    }

    @objc private func handleCopyImageMenuItem(_ sender: NSMenuItem) {
        guard let img = sender.representedObject as? NSImage else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([img])
    }

    @objc private func handleOpenImageMenuItem(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        NSWorkspace.shared.open(url)
    }

    @objc private func handleCopyRawMarkdown() {
        guard let storage = textStorage else { return }
        let md = RichMarkdownCodec.markdown(from: storage)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
    }

    // MARK: - Drag & Paste Image Insertion

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if pasteboardContainsImage(sender.draggingPasteboard) {
            return .copy
        }
        return super.draggingEntered(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if insertImagesFromPasteboardIfPresent(sender.draggingPasteboard) {
            return true
        }
        return super.performDragOperation(sender)
    }

    private func pasteboardContainsImage(_ pb: NSPasteboard) -> Bool {
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           urls.contains(where: { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }) {
            return true
        }
        let hasPlainString = (pb.string(forType: .string)?.isEmpty == false)
        if !hasPlainString, NSImage(pasteboard: pb) != nil {
            return true
        }
        return false
    }

    private func insertImagesFromPasteboardIfPresent(_ pb: NSPasteboard) -> Bool {
        guard let saveAttachment = onSaveImageAttachment else { return false }

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
            let imageURLs = urls.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            if !imageURLs.isEmpty {
                var items: [(alt: String, rel: String)] = []
                for url in imageURLs {
                    if let data = try? Data(contentsOf: url),
                       let rel = saveAttachment(data, url.pathExtension.lowercased()) {
                        let name = url.deletingPathExtension().lastPathComponent
                        items.append((name.isEmpty ? "图片" : name, rel))
                    }
                }
                if !items.isEmpty {
                    insertInlineImageAttachments(items)
                    return true
                }
            }
        }

        if let plain = pb.string(forType: .string), !plain.isEmpty {
            return false
        }

        if let pngData = pb.data(forType: .png),
           let rel = saveAttachment(pngData, "png") {
            insertInlineImageAttachments([("图片", rel)])
            return true
        }

        if let image = NSImage(pasteboard: pb),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let pngData = rep.representation(using: .png, properties: [:]),
           let rel = saveAttachment(pngData, "png") {
            insertInlineImageAttachments([("图片", rel)])
            return true
        }

        return false
    }

    private func insertInlineImageAttachments(_ items: [(alt: String, rel: String)]) {
        guard !items.isEmpty, let storage = textStorage, let style = richStyle else { return }
        let ns = storage.string as NSString
        let sel = selectedRange()
        let safeLoc = min(sel.location, ns.length)
        let prefixNeedsNewline = safeLoc > 0 && ns.character(at: safeLoc - 1) != 10

        let insertion = NSMutableAttributedString()
        if prefixNeedsNewline {
            insertion.append(NSAttributedString(string: "\n", attributes: [.fujianBlock: RichBlockBox(currentParagraphBlockKind(at: safeLoc))]))
        }

        for item in items {
            let att = NSTextAttachment()
            att.attachmentCell = ImageAttachmentCell(
                alt: item.alt,
                relativePath: item.rel,
                resolvedURL: onResolveImageURL?(item.rel),
                style: style
            )
            let chunk = NSMutableAttributedString(attachment: att)
            chunk.append(NSAttributedString(string: "\n"))
            chunk.addAttribute(
                .fujianBlock,
                value: RichBlockBox(.image(alt: item.alt, path: item.rel)),
                range: NSRange(location: 0, length: chunk.length)
            )
            insertion.append(chunk)
        }

        if shouldChangeText(in: sel, replacementString: insertion.string) {
            storage.beginEditing()
            storage.replaceCharacters(in: sel, with: insertion)
            storage.endEditing()
            RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { [weak self] in self?.onResolveImageURL?($0) })
            let newCursor = min(storage.length, safeLoc + insertion.length)
            setSelectedRange(NSRange(location: newCursor, length: 0))
            RichMarkdownCodec.resetInlineTypingAttributes(on: self, at: newCursor, style: style)
            scrollRangeToVisible(NSRange(location: newCursor, length: 0))
            didChangeText()
        }
    }

    private func currentParagraphBlockKind(at location: Int) -> RichBlockKind {
        guard let storage = textStorage, storage.length > 0 else { return .paragraph }
        let ns = storage.string as NSString
        let probe = min(location, max(0, ns.length - 1))
        let pRange = ns.paragraphRange(for: NSRange(location: probe, length: 0))
        return RichMarkdownCodec.blockKind(in: storage, paragraphRange: pRange)
    }

    private func firstBlockIsStructural(in attr: NSAttributedString) -> Bool {
        guard attr.length > 0,
              let box = attr.attribute(.fujianBlock, at: 0, effectiveRange: nil) as? RichBlockBox else {
            return false
        }
        return box.kind != .paragraph
    }
}

// MARK: - SwiftUI Wrapper

struct PaperTextEditor: NSViewRepresentable {
    @Binding var text: String
    var palette: ShanshuiPalette
    var fontSize: CGFloat = 16.5
    var fontMode: TypographyMode = .songTitlePingBody
    var autoFocus: Bool = true
    var suppressCursorRects: Bool = false
    var onSaveImageAttachment: ((Data, String) -> String?)? = nil
    var onResolveImageURL: ((String) -> URL?)? = nil

    private var richStyle: RichMarkdownStyle {
        RichMarkdownStyle(palette: palette, fontSize: fontSize, fontMode: fontMode)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay
        scrollView.focusRingType = .none
        scrollView.contentView.drawsBackground = false

        // Explicit TextKit 1 stack so NSTextAttachmentCell and block background geometry run natively
        let textStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        textStorage.addLayoutManager(layoutManager)
        let textContainer = NSTextContainer(
            size: NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        )
        textContainer.lineFragmentPadding = 0
        textContainer.widthTracksTextView = true
        layoutManager.addTextContainer(textContainer)

        let textView = WritingPaperTextView(frame: .zero, textContainer: textContainer)
        let style = richStyle
        textView.richStyle = style
        textView.suppressCursorRects = suppressCursorRects
        textView.onSaveImageAttachment = onSaveImageAttachment
        textView.onResolveImageURL = onResolveImageURL
        textView.registerForDraggedTypes([.png, .tiff, .fileURL])
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.textColor = style.bodyColor
        textView.insertionPointColor = style.accentColor
        textView.linkTextAttributes = [
            .foregroundColor: style.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]
        textView.focusRingType = .none
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.usesFontPanel = false
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 22, height: 12)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )

        let rendered = RichMarkdownCodec.attributedString(
            from: text,
            style: style,
            resolveImageURL: { onResolveImageURL?($0) }
        )
        textStorage.setAttributedString(rendered)
        context.coordinator.lastSyncedMarkdown = text
        context.coordinator.lastAppliedStyle = style
        RichMarkdownCodec.resetInlineTypingAttributes(on: textView, at: textStorage.length, style: style)

        scrollView.documentView = textView
        context.coordinator.textView = textView

        if autoFocus {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { [weak textView] in
                guard let textView, let window = textView.window else { return }
                window.makeFirstResponder(textView)
                let length = (textView.string as NSString).length
                textView.setSelectedRange(NSRange(location: length, length: 0))
            }
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = scrollView.documentView as? WritingPaperTextView,
              let storage = textView.textStorage else { return }

        let style = richStyle
        textView.richStyle = style
        textView.suppressCursorRects = suppressCursorRects
        textView.onSaveImageAttachment = onSaveImageAttachment
        textView.onResolveImageURL = onResolveImageURL
        textView.insertionPointColor = style.accentColor
        textView.linkTextAttributes = [
            .foregroundColor: style.linkColor,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .cursor: NSCursor.pointingHand
        ]

        guard !textView.hasMarkedText() else { return }

        // Only re-parse from Markdown when an external mutation occurred (e.g. "插图" button, note switch, or disk watcher)
        if text != context.coordinator.lastSyncedMarkdown {
            let rendered = RichMarkdownCodec.attributedString(
                from: text,
                style: style,
                resolveImageURL: { onResolveImageURL?($0) }
            )
            storage.setAttributedString(rendered)
            context.coordinator.lastSyncedMarkdown = text
            context.coordinator.lastAppliedStyle = style
            let endLoc = storage.length
            textView.setSelectedRange(NSRange(location: endLoc, length: 0))
            RichMarkdownCodec.resetInlineTypingAttributes(on: textView, at: endLoc, style: style)
            textView.needsDisplay = true
        } else if style != context.coordinator.lastAppliedStyle {
            let sel = textView.selectedRange()
            RichMarkdownCodec.restyle(storage, style: style, resolveImageURL: { onResolveImageURL?($0) })
            context.coordinator.lastAppliedStyle = style
            let safeLoc = min(sel.location, storage.length)
            textView.setSelectedRange(NSRange(location: safeLoc, length: min(sel.length, max(0, storage.length - safeLoc))))
            textView.needsDisplay = true
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PaperTextEditor
        fileprivate weak var textView: WritingPaperTextView?
        var lastSyncedMarkdown: String = ""
        var lastAppliedStyle: RichMarkdownStyle?
        private var isHandlingChange = false

        init(_ parent: PaperTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard !isHandlingChange,
                  let textView = notification.object as? WritingPaperTextView,
                  let storage = textView.textStorage,
                  !textView.hasMarkedText() else {
                return
            }

            isHandlingChange = true
            defer { isHandlingChange = false }

            let style = parent.richStyle
            textView.undoManager?.disableUndoRegistration()
            let didTransform = RichMarkdownCodec.applyLiveTransforms(
                in: textView,
                style: style,
                resolveImageURL: { [weak self] in self?.parent.onResolveImageURL?($0) }
            )
            if !didTransform {
                let sel = textView.selectedRange()
                RichMarkdownCodec.restyle(
                    storage,
                    style: style,
                    resolveImageURL: { [weak self] in self?.parent.onResolveImageURL?($0) }
                )
                let safeLoc = min(sel.location, storage.length)
                let safeLen = min(sel.length, max(0, storage.length - safeLoc))
                textView.setSelectedRange(NSRange(location: safeLoc, length: safeLen))
            }
            textView.undoManager?.enableUndoRegistration()
            textView.needsDisplay = true

            let serialized = RichMarkdownCodec.markdown(from: storage)
            lastSyncedMarkdown = serialized
            lastAppliedStyle = style
            if parent.text != serialized {
                parent.text = serialized
            }
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? WritingPaperTextView,
                  let storage = textView.textStorage,
                  !textView.hasMarkedText() else {
                return
            }
            let sel = textView.selectedRange()
            guard sel.length == 0, sel.location > 0, sel.location <= storage.length else { return }

            // Prevent `.link` or `.fujianCode` from bleeding onto newly typed text at the trailing edge of a link/code token
            let prevAttrs = storage.attributes(at: sel.location - 1, effectiveRange: nil)
            let isAfterLinkOrCode = prevAttrs[.fujianLink] != nil || (prevAttrs[.fujianCode] as? Bool) == true
            let nextHasSame: Bool = {
                guard sel.location < storage.length else { return false }
                let nextAttrs = storage.attributes(at: sel.location, effectiveRange: nil)
                if prevAttrs[.fujianLink] != nil && nextAttrs[.fujianLink] != nil { return true }
                if (prevAttrs[.fujianCode] as? Bool) == true && (nextAttrs[.fujianCode] as? Bool) == true { return true }
                return false
            }()
            if isAfterLinkOrCode && !nextHasSame {
                RichMarkdownCodec.resetInlineTypingAttributes(on: textView, at: sel.location, style: parent.richStyle)
            }
        }

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            let targetURL: URL? = {
                if let url = link as? URL { return url }
                if let str = link as? String { return RichMarkdownCodec.resolvedLinkURL(from: str) }
                return nil
            }()
            guard let url = targetURL else { return false }
            if url.isFileURL {
                if !NSWorkspace.shared.open(url) {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            } else {
                NSWorkspace.shared.open(url)
            }
            return true
        }
    }
}
