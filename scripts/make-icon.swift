import AppKit
import Foundation

// Draws the 1024 px master macOS app icon for 浮笺 (FuJian):
// Pure Song-dynasty Shanshui album leaf (宋韵山水册页 + 寒江孤舟 + 西泠朱砂白文方印「浮」), zero legacy UI skeleton.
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

// Apple HIG macOS squircle bounds (832x832 inside 1024x1024 with soft drop shadow)
let baseRect = NSRect(x: 96, y: 96, width: 832, height: 832)
let base = roundedPath(baseRect, radius: 188)

let outerShadow = NSShadow()
outerShadow.shadowColor = NSColor.black.withAlphaComponent(0.24)
outerShadow.shadowBlurRadius = 32
outerShadow.shadowOffset = NSSize(width: 0, height: -14)
NSGraphicsContext.saveGraphicsState()
outerShadow.set()
color(0xF6F4EC).setFill()
base.fill()
NSGraphicsContext.restoreGraphicsState()

NSGraphicsContext.saveGraphicsState()
base.addClip()

// 1. Aged raw Xuan paper background with subtle cyan-mist sky wash
NSGradient(colors: [
    color(0xEFF3F1),
    color(0xF8F6EF),
    color(0xEAE4D6)
])!.draw(
    from: NSPoint(x: 512, y: 928),
    to: NSPoint(x: 512, y: 96),
    options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)

// 2. Song-dynasty Wusilan double-line inner album border (宋版册页乌丝栏内框)
let outerBorder = roundedPath(baseRect.insetBy(dx: 34, dy: 34), radius: 156)
color(0x2A3337, alpha: 0.16).setStroke()
outerBorder.lineWidth = 3.5
outerBorder.stroke()

let innerBorder = roundedPath(baseRect.insetBy(dx: 46, dy: 46), radius: 146)
color(0x2A3337, alpha: 0.09).setStroke()
innerBorder.lineWidth = 2.0
innerBorder.stroke()

// 3. Distant Cinnabar sun softly veiled in mountain mist (远天朱砂朝日)
let sunGlow = NSBezierPath(ovalIn: NSRect(x: 608, y: 634, width: 132, height: 132))
NSGraphicsContext.saveGraphicsState()
sunGlow.addClip()
NSGradient(colors: [color(0xB83A28, alpha: 0.20), color(0xB83A28, alpha: 0.0)])!.draw(
    fromCenter: NSPoint(x: 674, y: 700),
    radius: 10,
    toCenter: NSPoint(x: 674, y: 700),
    radius: 66,
    options: []
)
NSGraphicsContext.restoreGraphicsState()

let sunCore = NSBezierPath(ovalIn: NSRect(x: 642, y: 668, width: 64, height: 64))
color(0xB53826, alpha: 0.82).setFill()
sunCore.fill()

// 4. Far misty cyan-ink peaks (第一重：远山青黛)
let farPeak = NSBezierPath()
farPeak.move(to: NSPoint(x: 96, y: 310))
farPeak.line(to: NSPoint(x: 96, y: 495))
farPeak.curve(to: NSPoint(x: 410, y: 585), controlPoint1: NSPoint(x: 210, y: 510), controlPoint2: NSPoint(x: 330, y: 650))
farPeak.curve(to: NSPoint(x: 675, y: 515), controlPoint1: NSPoint(x: 495, y: 520), controlPoint2: NSPoint(x: 585, y: 470))
farPeak.curve(to: NSPoint(x: 928, y: 575), controlPoint1: NSPoint(x: 760, y: 560), controlPoint2: NSPoint(x: 845, y: 635))
farPeak.line(to: NSPoint(x: 928, y: 310))
farPeak.close()
NSGraphicsContext.saveGraphicsState()
farPeak.addClip()
NSGradient(colors: [color(0x47616A, alpha: 0.26), color(0x47616A, alpha: 0.01)])!.draw(
    from: NSPoint(x: 512, y: 635),
    to: NSPoint(x: 512, y: 340),
    options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)
NSGraphicsContext.restoreGraphicsState()

// 5. Dramatic soaring Song-dynasty main mountain peak (第二重：溪山主峰浓淡晕染，山腰留白作云带)
let mainPeak = NSBezierPath()
mainPeak.move(to: NSPoint(x: 96, y: 240))
mainPeak.line(to: NSPoint(x: 96, y: 420))
mainPeak.curve(to: NSPoint(x: 340, y: 465), controlPoint1: NSPoint(x: 185, y: 455), controlPoint2: NSPoint(x: 265, y: 405))
mainPeak.curve(to: NSPoint(x: 568, y: 662), controlPoint1: NSPoint(x: 430, y: 535), controlPoint2: NSPoint(x: 505, y: 685))
mainPeak.curve(to: NSPoint(x: 790, y: 435), controlPoint1: NSPoint(x: 635, y: 638), controlPoint2: NSPoint(x: 705, y: 480))
mainPeak.curve(to: NSPoint(x: 928, y: 468), controlPoint1: NSPoint(x: 845, y: 405), controlPoint2: NSPoint(x: 888, y: 455))
mainPeak.line(to: NSPoint(x: 928, y: 240))
mainPeak.close()
NSGraphicsContext.saveGraphicsState()
mainPeak.addClip()
NSGradient(colors: [
    color(0x212D32, alpha: 0.72),
    color(0x35474E, alpha: 0.34),
    color(0xF6F4EC, alpha: 0.0)
])!.draw(
    from: NSPoint(x: 560, y: 670),
    to: NSPoint(x: 560, y: 270),
    options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)
NSGraphicsContext.restoreGraphicsState()

// 6. Foreground ink cliff & calm river shoal (第三重：近岸焦墨坡石)
let nearCliff = NSBezierPath()
nearCliff.move(to: NSPoint(x: 96, y: 96))
nearCliff.line(to: NSPoint(x: 96, y: 316))
nearCliff.curve(to: NSPoint(x: 465, y: 238), controlPoint1: NSPoint(x: 225, y: 355), controlPoint2: NSPoint(x: 350, y: 275))
nearCliff.curve(to: NSPoint(x: 928, y: 205), controlPoint1: NSPoint(x: 615, y: 192), controlPoint2: NSPoint(x: 785, y: 242))
nearCliff.line(to: NSPoint(x: 928, y: 96))
nearCliff.close()
NSGraphicsContext.saveGraphicsState()
nearCliff.addClip()
NSGradient(colors: [color(0x182023, alpha: 0.88), color(0x253035, alpha: 0.62)])!.draw(
    from: NSPoint(x: 320, y: 345),
    to: NSPoint(x: 620, y: 96),
    options: [.drawsBeforeStartingLocation, .drawsAfterEndingLocation]
)
NSGraphicsContext.restoreGraphicsState()

// 7. Solitary skiff & distant wild geese (寒江一叶扁舟 + 天际双鸿)
let boat = NSBezierPath()
boat.move(to: NSPoint(x: 628, y: 282))
boat.curve(to: NSPoint(x: 742, y: 285), controlPoint1: NSPoint(x: 664, y: 266), controlPoint2: NSPoint(x: 708, y: 268))
color(0x1B2225, alpha: 0.85).setStroke()
boat.lineWidth = 7.5
boat.lineCapStyle = .round
boat.stroke()

let canopy = roundedPath(NSRect(x: 670, y: 281, width: 34, height: 17), radius: 8)
color(0x1B2225, alpha: 0.82).setFill()
canopy.fill()

let ripple = NSBezierPath()
ripple.move(to: NSPoint(x: 606, y: 260))
ripple.line(to: NSPoint(x: 720, y: 260))
color(0x2D3B40, alpha: 0.24).setStroke()
ripple.lineWidth = 3.5
ripple.lineCapStyle = .round
ripple.stroke()

for (gx, gy, span): (CGFloat, CGFloat, CGFloat) in [(468, 728, 22), (512, 756, 16)] {
    let bird = NSBezierPath()
    bird.move(to: NSPoint(x: gx - span, y: gy - 6))
    bird.curve(to: NSPoint(x: gx, y: gy + 4), controlPoint1: NSPoint(x: gx - span * 0.6, y: gy + 5), controlPoint2: NSPoint(x: gx - span * 0.2, y: gy + 5))
    bird.curve(to: NSPoint(x: gx + span, y: gy - 6), controlPoint1: NSPoint(x: gx + span * 0.2, y: gy + 5), controlPoint2: NSPoint(x: gx + span * 0.6, y: gy + 5))
    color(0x222B2F, alpha: 0.62).setStroke()
    bird.lineWidth = 4.2
    bird.lineCapStyle = .round
    bird.stroke()
}

// 8. Authentic Xiling Cinnabar Carved Seal Stamp in upper-left sky (西泠白文名章「浮笺」)
let sealRect = NSRect(x: 174, y: 584, width: 204, height: 204)
let sealPath = roundedPath(sealRect, radius: 22)
let sealShadow = NSShadow()
sealShadow.shadowColor = color(0x7A1E12, alpha: 0.28)
sealShadow.shadowBlurRadius = 18
sealShadow.shadowOffset = NSSize(width: 0, height: -6)
NSGraphicsContext.saveGraphicsState()
sealShadow.set()
color(0xB53826).setFill()
sealPath.fill()
NSGraphicsContext.restoreGraphicsState()

let sealInner = roundedPath(sealRect.insetBy(dx: 13, dy: 13), radius: 13)
color(0xFAF8F2, alpha: 0.72).setStroke()
sealInner.lineWidth = 4.5
sealInner.stroke()

let sealFont = NSFont(name: "Songti SC", size: 118)
    .map { NSFontManager.shared.convert($0, toHaveTrait: .boldFontMask) }
    ?? NSFont.systemFont(ofSize: 116, weight: .bold)

let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center
let sealAttrs: [NSAttributedString.Key: Any] = [
    .font: sealFont,
    .foregroundColor: color(0xFAF8F2),
    .paragraphStyle: paragraph
]
let glyph = NSAttributedString(string: "浮", attributes: sealAttrs)
let glyphSize = glyph.size()
let glyphRect = NSRect(
    x: sealRect.midX - glyphSize.width / 2,
    y: sealRect.midY - glyphSize.height / 2 - 4,
    width: glyphSize.width,
    height: glyphSize.height
)
glyph.draw(in: glyphRect)

NSGraphicsContext.restoreGraphicsState()

// Subtle outer squircle rim
color(0x222A2D, alpha: 0.14).setStroke()
base.lineWidth = 2.5
base.stroke()

NSGraphicsContext.restoreGraphicsState()

let pngData = rep.representation(using: .png, properties: [:])!
let outURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try pngData.write(to: outURL, options: .atomic)
