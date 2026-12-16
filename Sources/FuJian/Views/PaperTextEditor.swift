import AppKit
import FuJianCore
import SwiftUI

/// Custom `NSTextView` that preserves native text selection on written lines while allowing
/// dragging the note window from any blank Xuan-paper area below the text (plain clicks still focus & place cursor).
private final class DraggablePaperTextView: NSTextView {
    var onWindowDragEnded: (() -> Void)?

    private struct BlankPaperDragSession {
        let downEvent: NSEvent
        let startScreen: NSPoint
        let startOrigin: NSPoint
        var didDrag: Bool
    }

    private var blankSession: BlankPaperDragSession?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    /// Returns true only when the pointer lands directly on rendered text glyphs (preserving native text selection),
    /// while any blank Xuan-paper area (below lines OR to the right of short lines) can be dragged to move the window.
    private func hitsRenderedTextGlyphs(_ event: NSEvent) -> Bool {
        guard !string.isEmpty,
              let layoutManager,
              let textContainer else {
            return false
        }
        layoutManager.ensureLayout(for: textContainer)
        guard layoutManager.numberOfGlyphs > 0 else { return false }

        let used = layoutManager.usedRect(for: textContainer)
        let local = convert(event.locationInWindow, from: nil)
        let pt = NSPoint(
            x: local.x - textContainerOrigin.x,
            y: local.y - textContainerOrigin.y
        )
        guard pt.y >= -4, pt.y <= (used.maxY + 6) else {
            return false
        }

        let glyphIdx = layoutManager.glyphIndex(for: pt, in: textContainer)
        guard glyphIdx < layoutManager.numberOfGlyphs else {
            return false
        }
        let lineUsed = layoutManager.lineFragmentUsedRect(forGlyphAt: glyphIdx, effectiveRange: nil)
        return lineUsed.insetBy(dx: -10, dy: -4).contains(pt)
    }

    override func mouseDown(with event: NSEvent) {
        blankSession = nil
        if event.clickCount > 1 || hitsRenderedTextGlyphs(event) {
            super.mouseDown(with: event)
            return
        }
        guard let window else {
            super.mouseDown(with: event)
            return
        }
        blankSession = BlankPaperDragSession(
            downEvent: event,
            startScreen: window.convertPoint(toScreen: event.locationInWindow),
            startOrigin: window.frame.origin,
            didDrag: false
        )
    }

    override func mouseDragged(with event: NSEvent) {
        guard var session = blankSession, let window else {
            super.mouseDragged(with: event)
            return
        }
        let currentScreen = window.convertPoint(toScreen: event.locationInWindow)
        let dx = currentScreen.x - session.startScreen.x
        let dy = currentScreen.y - session.startScreen.y

        if !session.didDrag, hypot(dx, dy) >= 2.5 {
            session.didDrag = true
            NSCursor.closedHand.push()
        }

        if session.didDrag {
            blankSession = session
            window.setFrameOrigin(NSPoint(
                x: session.startOrigin.x + dx,
                y: session.startOrigin.y + dy
            ))
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard let session = blankSession else {
            super.mouseUp(with: event)
            return
        }
        blankSession = nil

        if session.didDrag {
            NSCursor.pop()
            onWindowDragEnded?()
        } else {
            window?.makeFirstResponder(self)
            if let layoutManager, let textContainer, !string.isEmpty {
                let local = convert(session.downEvent.locationInWindow, from: nil)
                let pt = NSPoint(
                    x: local.x - textContainerOrigin.x,
                    y: local.y - textContainerOrigin.y
                )
                var fraction: CGFloat = 0
                var charIdx = layoutManager.characterIndex(
                    for: pt,
                    in: textContainer,
                    fractionOfDistanceBetweenInsertionPoints: &fraction
                )
                let len = (string as NSString).length
                if fraction > 0.5, charIdx < len {
                    let ch = (string as NSString).character(at: charIdx)
                    if ch != 10 && ch != 13 {
                        charIdx += 1
                    }
                }
                setSelectedRange(NSRange(location: min(charIdx, len), length: 0))
            } else {
                let end = (string as NSString).length
                setSelectedRange(NSRange(location: end, length: 0))
            }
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
    var onWindowDragEnded: (() -> Void)? = nil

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

        let textView = DraggablePaperTextView()
        textView.onWindowDragEnded = onWindowDragEnded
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
        guard let textView = scrollView.documentView as? DraggablePaperTextView else { return }
        textView.onWindowDragEnded = onWindowDragEnded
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
