import AppKit

enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            NSColor.black.setStroke()

            // Left ink spine (册页书口)
            let spine = NSBezierPath(
                roundedRect: NSRect(x: 2.6, y: 2.5, width: 3.0, height: 13.0),
                xRadius: 1.5,
                yRadius: 1.5
            )
            spine.fill()

            // Xuan album leaf frame
            let page = NSBezierPath(
                roundedRect: NSRect(x: 7.2, y: 3.0, width: 8.4, height: 12.0),
                xRadius: 1.8,
                yRadius: 1.8
            )
            page.lineWidth = 1.25
            page.stroke()

            // Small square seal mark inside the leaf
            let seal = NSBezierPath(
                roundedRect: NSRect(x: 9.6, y: 9.8, width: 3.6, height: 3.2),
                xRadius: 0.6,
                yRadius: 0.6
            )
            seal.fill()

            let inkLine = NSBezierPath(
                roundedRect: NSRect(x: 9.2, y: 6.2, width: 4.4, height: 1.2),
                xRadius: 0.6,
                yRadius: 0.6
            )
            inkLine.fill()

            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "浮笺"
        return image
    }
}
