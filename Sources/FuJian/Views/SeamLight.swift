import AppKit
import FuJianCore
import SwiftUI

struct SeamLightConfiguration: Equatable {
    var edge: EdgeSide
    var width: CGFloat
    var hasDue: Bool
    var noteCount: Int
    var animation: SeamAnimation
    var countSize: CGFloat = SeamSizing.defaultCountSize
    var isDark: Bool = false

    var cycle: CFTimeInterval {
        switch animation {
        case .flow: return hasDue ? 5.4 : 8.2
        case .breathe: return hasDue ? 4.6 : 6.6
        case .ripple: return hasDue ? 4.0 : 6.0
        }
    }
}

/// Core Animation ink-wash stroke along the screen edge ("水墨细锋" mode).
struct SeamLight: NSViewRepresentable {
    let configuration: SeamLightConfiguration
    let hovered: Bool

    func makeNSView(context: Context) -> SeamLightHostView { SeamLightHostView() }

    func updateNSView(_ view: SeamLightHostView, context: Context) {
        view.configure(configuration, hovered: hovered)
    }

    static func dismantleNSView(_ view: SeamLightHostView, coordinator: ()) {
        view.detachLight()
    }
}

final class SeamLightHostView: NSView {
    private(set) var lightPanel: NSPanel?
    private let light = SeamLightLayerView()
    private var configuration: SeamLightConfiguration?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(_ value: SeamLightConfiguration, hovered: Bool) {
        configuration = value
        light.configure(value, hovered: hovered)
        updateLightFrame()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        detachLight()
        guard let window else { return }
        let panel = PanelFactory.make(frame: .zero, keyable: false)
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.level = window.level
        panel.contentView = light
        lightPanel = panel
        updateLightFrame()
        window.addChildWindow(panel, ordered: .above)
    }

    override func layout() {
        super.layout()
        updateLightFrame()
    }

    func detachLight() {
        guard let panel = lightPanel else { return }
        panel.parent?.removeChildWindow(panel)
        panel.close()
        lightPanel = nil
    }

    private func updateLightFrame() {
        guard let configuration, let window, let lightPanel,
              bounds.width > 0, bounds.height > 0 else { return }
        let seamFrame = window.convertToScreen(convert(bounds, to: nil))
        let frame = SeamGlowGeometry(width: configuration.width)
            .frame(around: seamFrame, edge: configuration.edge)
        if lightPanel.frame != frame { lightPanel.setFrame(frame, display: true) }
        let lightFrame = CGRect(origin: .zero, size: frame.size)
        if light.frame != lightFrame { light.frame = lightFrame }
    }
}

struct SeamGlowGeometry {
    let width: CGFloat

    var scale: CGFloat { sqrt(width / SeamSizing.defaultWidth) }
    var haloLength: CGFloat { 180 * scale }
    var haloDepth: CGFloat { 80 * scale }
    var overflow: CGFloat { ceil(haloLength / 2 + 8) }
    var depth: CGFloat { ceil(haloDepth / 2 + 8) }

    func frame(around seam: CGRect, edge: EdgeSide) -> CGRect {
        switch edge {
        case .left:
            return CGRect(x: seam.minX, y: seam.minY - overflow,
                          width: max(seam.width, depth), height: seam.height + overflow * 2)
        case .right:
            let d = max(seam.width, depth)
            return CGRect(x: seam.maxX - d, y: seam.minY - overflow,
                          width: d, height: seam.height + overflow * 2)
        case .top:
            let d = max(seam.height, depth)
            return CGRect(x: seam.minX - overflow, y: seam.maxY - d,
                          width: seam.width + overflow * 2, height: d)
        case .bottom:
            return CGRect(x: seam.minX - overflow, y: seam.minY,
                          width: seam.width + overflow * 2, height: max(seam.height, depth))
        }
    }
}

final class SeamLightLayerView: NSView {
    private let base = CAGradientLayer()
    private let spot = CAGradientLayer()
    private let count = CATextLayer()
    private var configuration: SeamLightConfiguration?
    private var renderedSize = CGSize.zero

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.isGeometryFlipped = true
        layer?.masksToBounds = true
        for child in [base, spot, count] { layer?.addSublayer(child) }
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func configure(_ value: SeamLightConfiguration, hovered: Bool) {
        let needsRebuild = configuration?.edge != value.edge
            || configuration?.width != value.width
            || configuration?.animation != value.animation
            || configuration?.hasDue != value.hasDue
            || configuration?.isDark != value.isDark
        configuration = value
        if needsRebuild {
            renderedSize = .zero
            needsLayout = true
        }
        updateCount(value)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        base.opacity = value.hasDue ? 0.72 : (hovered ? 0.65 : 0.42)
        CATransaction.commit()
    }

    private func updateCount(_ style: SeamLightConfiguration) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        count.string = "\(style.noteCount)"
        count.font = NSFont.monospacedSystemFont(ofSize: style.countSize, weight: .bold)
        count.fontSize = style.countSize
        count.alignmentMode = .center
        let cinnabar = NSColor(hex: 0xB53826).cgColor
        let inkColor = style.isDark ? NSColor(hex: 0xECEFED).cgColor : NSColor(hex: 0x1D2225).cgColor
        count.foregroundColor = style.hasDue ? cinnabar : inkColor
        count.backgroundColor = (style.isDark ? NSColor(hex: 0x181D1F, alpha: 0.90) : NSColor(hex: 0xFAF9F5, alpha: 0.92)).cgColor
        count.cornerRadius = 3
        count.borderWidth = 0.8
        count.borderColor = style.hasDue ? cinnabar : NSColor(hex: 0x526066, alpha: 0.35).cgColor
        count.contentsScale = window?.backingScaleFactor ?? 2
        count.isHidden = style.noteCount == 0
    }

    override func layout() {
        super.layout()
        guard let style = configuration, bounds.width > 0, bounds.height > 0,
              renderedSize != bounds.size else { return }
        renderedSize = bounds.size
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        base.removeAllAnimations()
        spot.removeAllAnimations()

        let geometry = SeamGlowGeometry(width: style.width)
        let vertical = style.edge.isVertical
        let length = max(1, (vertical ? bounds.height : bounds.width) - geometry.overflow * 2)
        let center = SeamMetrics.lineCenter(edge: style.edge, size: bounds.size, width: style.width)
        let baseSize = vertical
            ? CGSize(width: style.width, height: max(1, length - 14))
            : CGSize(width: max(1, length - 14), height: style.width)
        base.frame = CGRect(
            x: center.x - baseSize.width / 2,
            y: center.y - baseSize.height / 2,
            width: baseSize.width,
            height: baseSize.height
        )
        base.cornerRadius = style.width / 2

        let strokeMain = style.hasDue
            ? NSColor(hex: 0xB53826)
            : (style.isDark ? NSColor(hex: 0xB8C6CA) : NSColor(hex: 0x262E32))
        let strokeMid = style.isDark ? NSColor(hex: 0x6E8288) : NSColor(hex: 0x5C6B70)
        base.colors = [
            strokeMid.withAlphaComponent(0).cgColor,
            strokeMid.withAlphaComponent(0.65).cgColor,
            strokeMain.withAlphaComponent(0.95).cgColor,
            strokeMid.withAlphaComponent(0.65).cgColor,
            strokeMid.withAlphaComponent(0).cgColor
        ]
        base.startPoint = vertical ? CGPoint(x: 0.5, y: 0) : CGPoint(x: 0, y: 0.5)
        base.endPoint = vertical ? CGPoint(x: 0.5, y: 1) : CGPoint(x: 1, y: 0.5)

        let spotSpan: CGFloat = 96
        let spotSize = vertical
            ? CGSize(width: style.width * 1.6, height: spotSpan)
            : CGSize(width: spotSpan, height: style.width * 1.6)
        spot.frame = CGRect(
            x: center.x - spotSize.width / 2,
            y: center.y - spotSize.height / 2,
            width: spotSize.width,
            height: spotSize.height
        )
        spot.colors = [
            strokeMain.withAlphaComponent(0).cgColor,
            strokeMain.withAlphaComponent(0.95).cgColor,
            strokeMain.withAlphaComponent(0).cgColor
        ]
        spot.startPoint = base.startPoint
        spot.endPoint = base.endPoint

        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 0.25
        anim.toValue = 0.95
        anim.duration = style.cycle / 2
        anim.autoreverses = true
        anim.repeatCount = .infinity
        anim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        spot.add(anim, forKey: "inkBreath")

        let offset = SeamMetrics.countOffset(width: style.width) + style.width / 2
        var countPos = center
        switch style.edge {
        case .left: countPos.x += offset
        case .right: countPos.x -= offset
        case .top: countPos.y += offset
        case .bottom: countPos.y -= offset
        }
        let halfW = SeamMetrics.countHalfExtent(countSize: style.countSize)
        let h = SeamMetrics.countHeight(countSize: style.countSize)
        count.frame = CGRect(x: countPos.x - halfW, y: countPos.y - h / 2, width: halfW * 2, height: h)
        updateCount(style)
    }
}
