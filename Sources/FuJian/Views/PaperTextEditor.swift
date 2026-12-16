import AppKit
import FuJianCore
import SwiftUI

struct PaperTextEditor: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat = 16.5
    var fontMode: TypographyMode = .songTitlePingBody
    var titleColor: NSColor = NSColor(hex: 0x191C1D)
    var bodyColor: NSColor = NSColor(hex: 0x2E3336)
    var tagColor: NSColor = NSColor(hex: 0x666E73)
    var insertionColor: NSColor = NSColor(hex: 0xB53826)
    var autoFocus: Bool = true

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

        let textView = NSTextView()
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
        textView.textContainerInset = NSSize(width: 0, height: 4)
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
        guard let textView = scrollView.documentView as? NSTextView else { return }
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
