import AppKit
import FuJianCore

enum MenuBarIcon {
    /// Draws an 18x18pt template icon matching the active visual world:
    /// - `.shanshui`: hand-carved Xiling square seal stamp ("浮")
    /// - `.anime (.kawaii)`: cute cat-eared rounded sticky note with smile/whiskers
    /// - `.anime (.manga)`: bold tilted comic speech bubble with `!`
    static func make(
        style: VisualStyle = .shanshui,
        animeMode: AnimeThemeMode = .kawaii,
        hasUpdate: Bool = false
    ) -> NSImage {
        let base: NSImage
        if style == .anime {
            base = animeMode == .manga ? makeMangaIcon() : makeKawaiiIcon()
        } else {
            base = makeShanshuiIcon()
        }
        guard hasUpdate else { return base }

        let badged = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            base.draw(in: rect)
            // Punch a clean halo and draw a crisp top-right update dot within the template mask
            NSGraphicsContext.current?.cgContext.setBlendMode(.clear)
            NSBezierPath(ovalIn: NSRect(x: 12.2, y: 12.2, width: 5.8, height: 5.8)).fill()
            NSGraphicsContext.current?.cgContext.setBlendMode(.normal)
            NSColor.black.setFill()
            NSBezierPath(ovalIn: NSRect(x: 13.4, y: 13.4, width: 3.8, height: 3.8)).fill()
            return true
        }
        badged.isTemplate = true
        badged.accessibilityDescription = "浮笺（有新版本可更新）"
        return badged
    }

    private static func makeKawaiiIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // Rounded cat-head note frame
            let bodyRect = NSRect(x: 2.2, y: 1.8, width: 13.6, height: 11.4)
            let body = NSBezierPath(roundedRect: bodyRect, xRadius: 3.8, yRadius: 3.8)
            body.lineWidth = 1.45
            body.stroke()

            // Left & right pointy cat ears
            let leftEar = NSBezierPath()
            leftEar.move(to: NSPoint(x: 3.2, y: 12.6))
            leftEar.line(to: NSPoint(x: 4.8, y: 16.4))
            leftEar.line(to: NSPoint(x: 7.6, y: 13.1))
            leftEar.lineWidth = 1.4
            leftEar.lineJoinStyle = .round
            leftEar.stroke()

            let rightEar = NSBezierPath()
            rightEar.move(to: NSPoint(x: 10.4, y: 13.1))
            rightEar.line(to: NSPoint(x: 13.2, y: 16.4))
            rightEar.line(to: NSPoint(x: 14.8, y: 12.6))
            rightEar.lineWidth = 1.4
            rightEar.lineJoinStyle = .round
            rightEar.stroke()

            // Cute eyes & tiny cat mouth (ω)
            NSBezierPath(ovalIn: NSRect(x: 5.4, y: 7.5, width: 1.7, height: 1.9)).fill()
            NSBezierPath(ovalIn: NSRect(x: 10.9, y: 7.5, width: 1.7, height: 1.9)).fill()

            let mouth = NSBezierPath()
            mouth.move(to: NSPoint(x: 7.2, y: 5.3))
            mouth.curve(to: NSPoint(x: 9.0, y: 5.5), controlPoint1: NSPoint(x: 7.7, y: 4.3), controlPoint2: NSPoint(x: 8.6, y: 4.5))
            mouth.curve(to: NSPoint(x: 10.8, y: 5.3), controlPoint1: NSPoint(x: 9.4, y: 4.5), controlPoint2: NSPoint(x: 10.3, y: 4.3))
            mouth.lineWidth = 1.15
            mouth.lineCapStyle = .round
            mouth.stroke()

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "浮笺"
        return image
    }

    private static func makeMangaIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // Comic speech panel with bottom-left tail
            let bubble = NSBezierPath()
            bubble.move(to: NSPoint(x: 3.5, y: 15.6))
            bubble.line(to: NSPoint(x: 15.2, y: 15.6))
            bubble.line(to: NSPoint(x: 14.4, y: 4.8))
            bubble.line(to: NSPoint(x: 7.8, y: 4.8))
            bubble.line(to: NSPoint(x: 3.8, y: 1.8))
            bubble.line(to: NSPoint(x: 4.6, y: 4.8))
            bubble.line(to: NSPoint(x: 2.6, y: 4.8))
            bubble.close()
            bubble.lineWidth = 1.55
            bubble.lineJoinStyle = .round
            bubble.stroke()

            // Bold comic "!" inside
            let bang = NSBezierPath()
            bang.move(to: NSPoint(x: 9.4, y: 13.3))
            bang.line(to: NSPoint(x: 9.0, y: 8.8))
            bang.lineWidth = 2.0
            bang.lineCapStyle = .round
            bang.stroke()
            NSBezierPath(ovalIn: NSRect(x: 8.0, y: 6.2, width: 1.9, height: 1.9)).fill()

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "浮笺"
        return image
    }

    private static func makeShanshuiIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            let minC: CGFloat = 1.8
            let maxC: CGFloat = 16.2
            let r: CGFloat = 2.6

            // Carved stone seal frame with two subtle calligraphic corner breaks (篆刻刀口断笔)
            // Segment A: Top-left rounded corner + left edge + bottom-left corner up to bottom break
            let segA = NSBezierPath()
            segA.move(to: NSPoint(x: maxC - 3.6, y: maxC))
            segA.line(to: NSPoint(x: minC + r, y: maxC))
            segA.appendArc(
                withCenter: NSPoint(x: minC + r, y: maxC - r),
                radius: r,
                startAngle: 90,
                endAngle: 180,
                clockwise: false
            )
            segA.line(to: NSPoint(x: minC, y: minC + r))
            segA.appendArc(
                withCenter: NSPoint(x: minC + r, y: minC + r),
                radius: r,
                startAngle: 180,
                endAngle: 270,
                clockwise: false
            )
            segA.line(to: NSPoint(x: minC + 4.2, y: minC))
            segA.lineWidth = 1.4
            segA.lineCapStyle = .round
            segA.stroke()

            // Segment B: After top-right break -> top-right corner -> right edge -> bottom-right corner -> bottom edge
            let segB = NSBezierPath()
            segB.appendArc(
                withCenter: NSPoint(x: maxC - r, y: maxC - r),
                radius: r,
                startAngle: 62,
                endAngle: 0,
                clockwise: true
            )
            segB.line(to: NSPoint(x: maxC, y: minC + r))
            segB.appendArc(
                withCenter: NSPoint(x: maxC - r, y: minC + r),
                radius: r,
                startAngle: 0,
                endAngle: -90,
                clockwise: true
            )
            segB.line(to: NSPoint(x: minC + 6.2, y: minC))
            segB.lineWidth = 1.38
            segB.lineCapStyle = .round
            segB.stroke()

            // Bold Songti "浮" seal glyph optically centered inside the carved frame
            let baseFont = NSFont(name: "Songti SC", size: 10.3)
                .map { NSFontManager.shared.convert($0, toHaveTrait: .boldFontMask) }
                ?? NSFont.systemFont(ofSize: 10.2, weight: .bold)

            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: baseFont,
                .foregroundColor: NSColor.black,
                .paragraphStyle: paragraph
            ]
            let glyph = NSAttributedString(string: "浮", attributes: attrs)
            let size = glyph.size()
            let drawRect = NSRect(
                x: 9.0 - size.width * 0.5,
                y: 9.0 - size.height * 0.5 + 0.15,
                width: size.width,
                height: size.height
            )
            glyph.draw(in: drawRect)

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "浮笺"
        return image
    }
}
