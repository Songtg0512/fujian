import AppKit
import FuJianCore
import SwiftUI

/// Dedicated writing-canvas `NSTextView` that:
/// 1. Gives 100% of clicks and drags inside the paper body (including blank space below text) to native cursor placement & text selection,
/// 2. Suppresses its `.iBeam` cursor rect whenever an overlay (such as `ShanshuiDuePickerCard`) sits above it,
/// 3. Supports direct `Cmd+V` image pasting and image file drag-and-drop into Markdown (`![图片](attachments/...)`).
private final class WritingPaperTextView: NSTextView {
    private static let supportedImageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "tiff", "tif", "bmp"
    ]

    var suppressCursorRects = false {
        didSet {
            if suppressCursorRects != oldValue {
                window?.invalidateCursorRects(for: self)
            }
        }
    }

    var onSaveImageAttachment: ((Data, String) -> String?)?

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

    override func paste(_ sender: Any?) {
        let pb = NSPasteboard.general
        if insertImagesFromPasteboardIfPresent(pb) {
            return
        }
        super.pasteAsPlainText(sender)
    }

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

        // 1. Check copied/dragged local image file URLs first
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] {
            let imageURLs = urls.filter { Self.supportedImageExtensions.contains($0.pathExtension.lowercased()) }
            if !imageURLs.isEmpty {
                var tokens: [String] = []
                for url in imageURLs {
                    if let data = try? Data(contentsOf: url),
                       let rel = saveAttachment(data, url.pathExtension.lowercased()) {
                        let name = url.deletingPathExtension().lastPathComponent
                        let alt = name.isEmpty ? "图片" : name
                        tokens.append("![\(alt)](\(rel))")
                    }
                }
                if !tokens.isEmpty {
                    insertMarkdownTokens(tokens)
                    return true
                }
            }
        }

        // 2. If pasteboard has plain text (e.g. copied rich text/code), prefer text paste; otherwise check bitmap image
        if let plain = pb.string(forType: .string), !plain.isEmpty {
            return false
        }

        if let pngData = pb.data(forType: .png),
           let rel = saveAttachment(pngData, "png") {
            insertMarkdownTokens(["![图片](\(rel))"])
            return true
        }

        if let image = NSImage(pasteboard: pb),
           let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let pngData = rep.representation(using: .png, properties: [:]),
           let rel = saveAttachment(pngData, "png") {
            insertMarkdownTokens(["![图片](\(rel))"])
            return true
        }

        return false
    }

    private func insertMarkdownTokens(_ tokens: [String]) {
        guard !tokens.isEmpty else { return }
        let current = string as NSString
        let sel = selectedRange()
        let safeLoc = min(sel.location, current.length)
        let prefixNeedsNewline = safeLoc > 0 && current.character(at: safeLoc - 1) != 10
        let endLoc = min(sel.location + sel.length, current.length)
        let suffixNeedsNewline = endLoc < current.length && current.character(at: endLoc) != 10

        let joined = (prefixNeedsNewline ? "\n" : "")
            + tokens.joined(separator: "\n")
            + (suffixNeedsNewline ? "\n" : "\n")

        if shouldChangeText(in: sel, replacementString: joined) {
            replaceCharacters(in: sel, with: joined)
            didChangeText()
            let newCursor = min((string as NSString).length, safeLoc + (joined as NSString).length)
            setSelectedRange(NSRange(location: newCursor, length: 0))
            scrollRangeToVisible(NSRange(location: newCursor, length: 0))
        }
    }
}

struct PaperTextEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat = 16.5
    var fontMode: TypographyMode = .songTitlePingBody
    var titleColor: NSColor = NSColor(hex: 0x191C1D)
    var bodyColor: NSColor = NSColor(hex: 0x2E3336)
    var tagColor: NSColor = NSColor(hex: 0x666E73)
    var insertionColor: NSColor = NSColor(hex: 0xB53826)
    var autoFocus: Bool = true
    var suppressCursorRects: Bool = false
    var onSaveImageAttachment: ((Data, String) -> String?)? = nil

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

        let textView = WritingPaperTextView()
        textView.suppressCursorRects = suppressCursorRects
        textView.onSaveImageAttachment = onSaveImageAttachment
        textView.registerForDraggedTypes([.png, .tiff, .fileURL])
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.textColor = bodyColor
        textView.insertionPointColor = insertionColor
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
        textView.textContainer?.lineFragmentPadding = 0
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(
            width: 0,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        )
        textView.string = text
        applyStyles(to: textView)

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
        guard let textView = scrollView.documentView as? WritingPaperTextView else { return }
        textView.suppressCursorRects = suppressCursorRects
        textView.onSaveImageAttachment = onSaveImageAttachment
        textView.insertionPointColor = insertionColor
        guard !textView.hasMarkedText() else { return }

        if textView.string != text {
            let selection = textView.selectedRange()
            textView.string = text
            let length = (text as NSString).length
            let safeLoc = min(selection.location, length)
            textView.setSelectedRange(
                NSRange(location: safeLoc, length: min(selection.length, max(0, length - safeLoc)))
            )
        }
        applyStyles(to: textView)
    }

    fileprivate func applyStyles(to textView: NSTextView) {
        guard let storage = textView.textStorage, !textView.hasMarkedText() else { return }
        let length = storage.length
        let selection = textView.selectedRange()

        textView.undoManager?.disableUndoRegistration()
        FuJianTypography.applyEditorAttributes(
            to: storage,
            size: fontSize,
            mode: fontMode,
            titleColor: titleColor,
            bodyColor: bodyColor,
            tagColor: tagColor,
            lineSpacing: 6
        )
        textView.undoManager?.enableUndoRegistration()

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 6
        let defaultFont = length == 0
            ? FuJianTypography.nsTitleFont(fontSize + 2.5, mode: fontMode)
            : FuJianTypography.nsBodyFont(fontSize, mode: fontMode)
        textView.typingAttributes = [
            .font: defaultFont,
            .foregroundColor: length == 0 ? titleColor : bodyColor,
            .paragraphStyle: paragraph
        ]

        let safeLocation = min(selection.location, length)
        let safeLength = min(selection.length, max(0, length - safeLocation))
        textView.setSelectedRange(NSRange(location: safeLocation, length: safeLength))
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PaperTextEditor
        weak var textView: NSTextView?

        init(_ parent: PaperTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView,
                  !textView.hasMarkedText() else { return }
            parent.text = textView.string
            parent.applyStyles(to: textView)
        }
    }
}
