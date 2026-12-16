import AppKit

enum MenuBarIcon {
    /// Draws an 18x18pt template icon styled as a hand-carved Xiling square seal stamp ("浮")
    /// with authentic seal-cut broken corner notches (篆刻残边方印「浮」).
    static func make() -> NSImage {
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
