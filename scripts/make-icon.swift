import AppKit
import Foundation

// Draws the 1024 px master icon for 浮笺 (FuJian) — Xuan paper + Ink-wash Shanshui + Cinnabar Seal.
let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Resources/icon-1024.png"

let scale: CGFloat = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(scale),
    pixelsHigh: Int(scale),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

rep.size = NSSize(width: scale, height: scale)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let context = NSGraphicsContext.current!.cgContext
context.setAllowsAntialiasing(true)
context.setShouldAntialias(true)

NSColor.clear.setFill()
NSRect(x: 0, y: 0, width: scale, height: scale).fill()

func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func roundedPath(_ rect: NSRect, radius: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
}

let baseRect = NSRect(x: 62, y: 62, width: 900, height: 900)
let base = roundedPath(baseRect, radius: 210)

let outerShadow = NSShadow()
outerShadow.shadowColor = NSColor.black.withAlphaComponent(0.22)
outerShadow.shadowBlurRadius = 34
outerShadow.shadowOffset = NSSize(width: 0, height: -14)
NSGraphicsContext.saveGraphicsState()
outerShadow.set()
color(0xF6F5EE).setFill()
base.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
base.addClip()

// Warm raw Xuan paper gradient
NSGradient(colors: [color(0xFAF9F4), color(0xEAE8DF)])!.draw(
    from: NSPoint(x: 200, y: 960),
    to: NSPoint(x: 820, y: 60),
    options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)

// Distant misty mountain ridge (远山清墨)
let farMt = NSBezierPath()
farMt.move(to: NSPoint(x: 60, y: 60))
farMt.line(to: NSPoint(x: 60, y: 420))
farMt.curve(to: NSPoint(x: 420, y: 470), controlPoint1: NSPoint(x: 190, y: 530), controlPoint2: NSPoint(x: 310, y: 390))
farMt.curve(to: NSPoint(x: 964, y: 495), controlPoint1: NSPoint(x: 560, y: 560), controlPoint2: NSPoint(x: 780, y: 390))
farMt.line(to: NSPoint(x: 964, y: 60))
farMt.close()
NSGraphicsContext.saveGraphicsState()
farMt.addClip()
NSGradient(colors: [color(0x425158, alpha: 0.18), color(0x425158, alpha: 0.02)])!.draw(
    from: NSPoint(x: 512, y: 540), to: NSPoint(x: 512, y: 120), options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)
NSGraphicsContext.restoreGraphicsState()

// Midground ink mountain (中山淡墨)
let midMt = NSBezierPath()
midMt.move(to: NSPoint(x: 60, y: 60))
midMt.line(to: NSPoint(x: 60, y: 310))
midMt.curve(to: NSPoint(x: 530, y: 335), controlPoint1: NSPoint(x: 220, y: 430), controlPoint2: NSPoint(x: 370, y: 240))
midMt.curve(to: NSPoint(x: 964, y: 365), controlPoint1: NSPoint(x: 690, y: 430), controlPoint2: NSPoint(x: 840, y: 310))
midMt.line(to: NSPoint(x: 964, y: 60))
midMt.close()
NSGraphicsContext.saveGraphicsState()
midMt.addClip()
NSGradient(colors: [color(0x2A3439, alpha: 0.30), color(0x2A3439, alpha: 0.05)])!.draw(
    from: NSPoint(x: 512, y: 420), to: NSPoint(x: 512, y: 80), options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)
NSGraphicsContext.restoreGraphicsState()

// Foreground dark ink cliff (近岸浓墨)
let nearMt = NSBezierPath()
nearMt.move(to: NSPoint(x: 60, y: 60))
nearMt.line(to: NSPoint(x: 60, y: 215))
nearMt.curve(to: NSPoint(x: 620, y: 185), controlPoint1: NSPoint(x: 240, y: 280), controlPoint2: NSPoint(x: 450, y: 135))
nearMt.curve(to: NSPoint(x: 964, y: 235), controlPoint1: NSPoint(x: 780, y: 235), controlPoint2: NSPoint(x: 880, y: 245))
nearMt.line(to: NSPoint(x: 964, y: 60))
nearMt.close()
color(0x1D2225, alpha: 0.52).setFill()
nearMt.fill()

// Left edge dark ink spine & bookmark title slip (贴边题签意象)
let edgeBar = roundedPath(NSRect(x: 132, y: 250, width: 22, height: 524), radius: 11)
color(0x1D2225, alpha: 0.88).setFill()
edgeBar.fill()

// Floating Xuan note card in center-right
let cardRect = NSRect(x: 218, y: 286, width: 576, height: 468)
let cardPath = roundedPath(cardRect, radius: 34)
let cardShadow = NSShadow()
cardShadow.shadowColor = NSColor.black.withAlphaComponent(0.16)
cardShadow.shadowBlurRadius = 28
cardShadow.shadowOffset = NSSize(width: 0, height: -10)
NSGraphicsContext.saveGraphicsState()
cardShadow.set()
color(0xFCFBF7, alpha: 0.96).setFill()
cardPath.fill()
NSGraphicsContext.restoreGraphicsState()

color(0x2B3336, alpha: 0.16).setStroke()
cardPath.lineWidth = 3
cardPath.stroke()

// Ink brushstroke top header on card
NSGraphicsContext.saveGraphicsState()
cardPath.addClip()
let brushRect = NSRect(x: 218, y: 734, width: 520, height: 20)
NSGradient(colors: [color(0x1E2427), color(0x526066, alpha: 0.5), color(0x526066, alpha: 0.0)])!.draw(
    in: brushRect, angle: 0
)
NSGraphicsContext.restoreGraphicsState()

// Subtle ink text lines inside floating card
for (y, w, alpha): (CGFloat, CGFloat, CGFloat) in [(634, 240, 0.82), (552, 340, 0.42), (484, 290, 0.34), (416, 210, 0.28)] {
    let line = roundedPath(NSRect(x: 282, y: y, width: w, height: 20), radius: 10)
    color(0x22272A, alpha: alpha).setFill()
    line.fill()
}

// Xiling Cinnabar Seal Stamp (西泠朱砂白文方印：「浮」)
let sealRect = NSRect(x: 618, y: 548, width: 124, height: 124)
let sealPath = roundedPath(sealRect, radius: 14)
color(0xB53826).setFill()
sealPath.fill()

let innerSeal = roundedPath(sealRect.insetBy(dx: 9, dy: 9), radius: 8)
color(0xFAF8F2, alpha: 0.78).setStroke()
innerSeal.lineWidth = 4
innerSeal.stroke()

let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center
let sealFont = NSFont(name: "Songti SC", size: 72) ?? NSFont.boldSystemFont(ofSize: 70)
let attrs: [NSAttributedString.Key: Any] = [
    .font: sealFont,
    .foregroundColor: color(0xFAF8F2),
    .paragraphStyle: paragraph
]
let glyph = NSAttributedString(string: "浮", attributes: attrs)
let glyphSize = glyph.size()
glyph.draw(in: NSRect(
    x: sealRect.midX - glyphSize.width / 2,
    y: sealRect.midY - glyphSize.height / 2 - 3,
    width: glyphSize.width,
    height: glyphSize.height
))

NSGraphicsContext.restoreGraphicsState()

// Crisp outer border
let rim = roundedPath(baseRect.insetBy(dx: 1.5, dy: 1.5), radius: 209)
color(0x22272A, alpha: 0.14).setStroke()
rim.lineWidth = 3
rim.stroke()

NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else {
    fputs("Could not render icon.\n", stderr)
    exit(1)
}
let url = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
try data.write(to: url)
print("Wrote \(outputPath)")
