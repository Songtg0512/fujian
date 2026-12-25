import AppKit
import FuJianCore
import SwiftUI

/// AppKit-backed click & hover surface that works reliably on the very first click inside a
/// `.nonactivatingPanel` even when another app owns keyboard focus (`NSApp.isActive == false`).
private struct FirstMouseActionSurface: NSViewRepresentable {
    var showPointingHand: Bool = true
    let onHoverChanged: (Bool) -> Void
    let onTrigger: () -> Void

    func makeNSView(context: Context) -> ActionSurfaceNSView {
        let view = ActionSurfaceNSView()
        view.showPointingHand = showPointingHand
        view.onHoverChanged = onHoverChanged
        view.onTrigger = onTrigger
        return view
    }

    func updateNSView(_ nsView: ActionSurfaceNSView, context: Context) {
        nsView.showPointingHand = showPointingHand
        nsView.onHoverChanged = onHoverChanged
        nsView.onTrigger = onTrigger
    }

    final class ActionSurfaceNSView: NSView {
        var showPointingHand: Bool = true
        var onHoverChanged: ((Bool) -> Void)?
        var onTrigger: (() -> Void)?
        private var trackingAreaRef: NSTrackingArea?
        private var isPressedInside = false

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
            true
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let trackingAreaRef {
                removeTrackingArea(trackingAreaRef)
            }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self,
                userInfo: nil
            )
            addTrackingArea(area)
            trackingAreaRef = area
        }

        override func resetCursorRects() {
            super.resetCursorRects()
            if showPointingHand {
                addCursorRect(bounds, cursor: .pointingHand)
            }
        }

        override func mouseEntered(with event: NSEvent) {
            onHoverChanged?(true)
        }

        override func mouseExited(with event: NSEvent) {
            onHoverChanged?(false)
        }

        override func mouseDown(with event: NSEvent) {
            isPressedInside = true
        }

        override func mouseUp(with event: NSEvent) {
            defer { isPressedInside = false }
            guard isPressedInside else { return }
            let local = convert(event.locationInWindow, from: nil)
            if bounds.insetBy(dx: -4, dy: -4).contains(local) {
                onTrigger?()
            }
        }
    }
}

// MARK: - Oriental Nature-and-Scroll Silhouettes

/// 1. Asymmetric Song-dynasty drifting mist cloud with broadened upper shoulders
/// so rubric text and the completion seal always sit comfortably inside the Xuan cloud belly.
struct SongDriftingCloudShape: Shape {
    let tailOnLeft: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 352.0
        let sy = rect.height / 176.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let rx = tailOnLeft ? (352.0 - x) : x
            return CGPoint(x: rect.minX + rx * sx, y: rect.minY + y * sy)
        }

        var p = Path()
        p.move(to: pt(16, 98))
        p.addCurve(to: pt(36, 30), control1: pt(4, 74), control2: pt(12, 36))
        p.addCurve(to: pt(122, 12), control1: pt(56, 25), control2: pt(76, 12))
        p.addCurve(to: pt(246, 20), control1: pt(168, 12), control2: pt(198, 23))
        p.addCurve(to: pt(322, 52), control1: pt(286, 17), control2: pt(312, 27))
        p.addCurve(to: pt(344, 86), control1: pt(329, 71), control2: pt(336, 82))
        p.addCurve(to: pt(310, 128), control1: pt(333, 96), control2: pt(324, 110))
        p.addCurve(to: pt(198, 153), control1: pt(290, 150), control2: pt(250, 156))
        p.addCurve(to: pt(58, 150), control1: pt(148, 150), control2: pt(100, 158))
        p.addCurve(to: pt(16, 98), control1: pt(26, 144), control2: pt(25, 116))
        p.closeSubpath()
        return p
    }
}

struct SongCompanionCloudShape: Shape {
    let tailOnLeft: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 352.0
        let sy = rect.height / 176.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let rx = tailOnLeft ? (352.0 - x) : x
            return CGPoint(x: rect.minX + rx * sx, y: rect.minY + y * sy)
        }

        var p = Path()
        p.move(to: pt(16, 113))
        p.addCurve(to: pt(42, 53), control1: pt(5, 94), control2: pt(14, 59))
        p.addCurve(to: pt(122, 28), control1: pt(64, 49), control2: pt(84, 28))
        p.addCurve(to: pt(262, 39), control1: pt(168, 28), control2: pt(210, 41))
        p.addCurve(to: pt(324, 82), control1: pt(296, 38), control2: pt(318, 57))
        p.addCurve(to: pt(214, 155), control1: pt(318, 117), control2: pt(280, 156))
        p.addCurve(to: pt(50, 152), control1: pt(146, 154), control2: pt(90, 162))
        p.addCurve(to: pt(16, 113), control1: pt(26, 146), control2: pt(24, 127))
        p.closeSubpath()
        return p
    }
}

/// 2. Song-dynasty soaring multi-peak mountain range silhouette with broad side ridges
/// so all interior text and the completion seal sit strictly inside the mountain body.
struct SongMountainRangeShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 352.0
        let sy = rect.height / 182.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy)
        }

        var p = Path()
        p.move(to: pt(12, 158))
        p.addCurve(to: pt(18, 76), control1: pt(6, 142), control2: pt(8, 102))
        p.addCurve(to: pt(56, 38), control1: pt(26, 54), control2: pt(38, 41))
        p.addCurve(to: pt(112, 41), control1: pt(76, 34), control2: pt(92, 49))
        p.addCurve(to: pt(180, 9), control1: pt(134, 31), control2: pt(154, 9))
        p.addCurve(to: pt(252, 39), control1: pt(206, 9), control2: pt(226, 35))
        p.addCurve(to: pt(308, 33), control1: pt(272, 43), control2: pt(290, 29))
        p.addCurve(to: pt(342, 112), control1: pt(328, 37), control2: pt(340, 72))
        p.addCurve(to: pt(318, 164), control1: pt(344, 146), control2: pt(336, 161))
        p.addCurve(to: pt(128, 166), control1: pt(258, 169), control2: pt(196, 163))
        p.addCurve(to: pt(12, 158), control1: pt(68, 168), control2: pt(20, 169))
        p.closeSubpath()
        return p
    }
}

/// 3. Sweeping bamboo-leaf / skiff silhouette with a fuller central blade belly for comfortable multi-line text.
struct FloatingBambooLeafShape: Shape {
    let stemOnLeft: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 358.0
        let sy = rect.height / 178.0
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let rx = stemOnLeft ? (358.0 - x) : x
            return CGPoint(x: rect.minX + rx * sx, y: rect.minY + y * sy)
        }

        var p = Path()
        p.move(to: pt(6, 50))
        p.addCurve(to: pt(184, 13), control1: pt(34, 18), control2: pt(104, 12))
        p.addCurve(to: pt(340, 78), control1: pt(264, 14), control2: pt(318, 34))
        p.addCurve(to: pt(351, 85), control1: pt(344, 83), control2: pt(347, 85))
        p.addCurve(to: pt(330, 105), control1: pt(343, 90), control2: pt(338, 95))
        p.addCurve(to: pt(168, 159), control1: pt(304, 148), control2: pt(246, 161))
        p.addCurve(to: pt(14, 70), control1: pt(84, 157), control2: pt(32, 126))
        p.addCurve(to: pt(6, 50), control1: pt(9, 60), control2: pt(7, 55))
        p.closeSubpath()
        return p
    }
}

/// Action button on hover peek cards (`☐ 完结` neutral action -> `✓ 已毕` Cinnabar completed).
/// Never displays `✓ 已毕` on an uncompleted note so users never mistake it for a completed status badge (需求 2).
struct CarvedCompleteSealButton: View {
    let isCompleted: Bool
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        let fgColor: Color = isCompleted
            ? Color(hex: 0xFAF8F2)
            : (isHovered ? palette.sealRed : palette.inkNong)
        let bgFill: Color = isCompleted
            ? palette.sealRed
            : (isHovered ? palette.sealRedWash : palette.inkWash.opacity(0.65))
        let strokeColor: Color = isCompleted
            ? palette.sealRed
            : (isHovered ? palette.sealRed.opacity(0.78) : palette.boardBorder)

        HStack(spacing: 3.5) {
            Image(systemName: isCompleted ? "checkmark.square.fill" : (isHovered ? "checkmark.square" : "square"))
                .font(.system(size: 10.2, weight: .medium))
            Text(isCompleted ? "已毕" : "完结")
                .font(FuJianTypography.titleFont(10.6, mode: fontMode, weight: .semibold))
        }
        .foregroundStyle(fgColor)
        .padding(.horizontal, 7.5)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                .fill(bgFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                .strokeBorder(strokeColor, lineWidth: isHovered || isCompleted ? 1.0 : 0.8)
        )
        .scaleEffect(isHovered ? 1.03 : 1.0)
        .animation(Theme.quickSpring, value: isHovered)
        .animation(Theme.quickSpring, value: isCompleted)
        .overlay {
            FirstMouseActionSurface(
                showPointingHand: true,
                onHoverChanged: { hovering in
                    isHovered = hovering
                },
                onTrigger: action
            )
        }
        .help(isCompleted ? "已落印「已毕」（点击撤回为待办）" : "点击将此笺标记为「已毕」")
    }
}

// MARK: - Cartoon/Anime 1-Click First-Mouse Completion Button

private struct AnimeCompleteStickerButton: View {
    let isCompleted: Bool
    let palette: ShanshuiPalette
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Group {
            if palette.isManga {
                mangaButton
            } else {
                kawaiiButton
            }
        }
        .scaleEffect(isHovered ? 1.05 : 1.0)
        .animation(Theme.quickSpring, value: isHovered)
        .animation(Theme.quickSpring, value: isCompleted)
        .overlay {
            FirstMouseActionSurface(
                showPointingHand: true,
                onHoverChanged: { isHovered = $0 },
                onTrigger: action
            )
        }
        .help(isCompleted ? palette.copy.uncompleteAction : palette.copy.completeAction)
    }

    private var kawaiiButton: some View {
        let filled = isCompleted || isHovered
        return HStack(spacing: 3.5) {
            Image(systemName: isCompleted ? "checkmark.circle.fill" : (isHovered ? "checkmark.circle" : "square"))
                .font(.system(size: 10.2, weight: .bold))
            Text(isCompleted ? "已搞定" : "搞定")
                .font(.system(size: 11.0, weight: .heavy, design: .rounded))
        }
        .foregroundStyle(filled ? Color.white : palette.inkNong)
        .padding(.horizontal, 9.5)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(filled ? palette.sealRed : Color.white.opacity(0.88))
        )
        .overlay(
            Capsule()
                .strokeBorder(filled ? Color.white : palette.boardBorder, lineWidth: 1.4)
        )
        .shadow(color: palette.shadow.opacity(0.14), radius: 2.5, y: 1)
    }

    private var mangaButton: some View {
        let black = Color(hex: 0x111111)
        let bg = isCompleted ? palette.sealRed : (isHovered ? Color(hex: 0xFF3355) : Color(hex: 0xFFE600))
        let fg: Color = (isCompleted || isHovered) ? .white : black

        return HStack(spacing: 3) {
            Image(systemName: isCompleted ? "checkmark.square.fill" : "square")
                .font(.system(size: 10.0, weight: .black))
            Text(isCompleted ? "K.O.!" : "完结")
                .font(.system(size: 10.8, weight: .black, design: .rounded))
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 8.5)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(bg)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(black)
                        .offset(x: 2.2, y: 2.2)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(black, lineWidth: 1.8)
        )
    }
}

struct PeekOnboardingContext {
    let currentStep: Int
    let totalSteps: Int
    let isLastStep: Bool
    let onNext: () -> Void
}

// MARK: - SingleNotePeekView (Five Classical Shanshui Forms + Four Cartoon/Anime Forms)

struct SingleNotePeekView: View {
    let note: StickyNote
    let group: TagGroup
    let edge: EdgeSide
    let peekStyle: NotePeekStyle
    var visualStyle: VisualStyle = .shanshui
    var animePeekStyle: AnimePeekStyle = .washiSticker
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let fontSize: NoteFontSize
    let mountainDensity: ShanshuiMountainDensity
    var onboardingContext: PeekOnboardingContext? = nil
    let onHover: (Bool) -> Void
    let onOpenEditor: () -> Void
    let onToggleComplete: () -> Void

    private var pigment: Color {
        note.isOverdue ? palette.sealRed : palette.cardStyle(for: note.color).capsuleColor
    }

    private var paperTop: Color {
        palette.isDark ? Color(hex: 0x1E262B) : Color(hex: 0xFAF8F1)
    }

    private var paperBottom: Color {
        palette.isDark ? Color(hex: 0x151B1F) : Color(hex: 0xEFEBE0)
    }

    var body: some View {
        if visualStyle == .anime {
            let size = SeamMetrics.animePeekSize(for: animePeekStyle)
            Group {
                switch animePeekStyle {
                case .washiSticker:
                    animeWashiStickerForm
                case .mangaSpeech:
                    animeMangaSpeechForm
                case .catNotebook:
                    animeCatNotebookForm
                case .comicEpisode:
                    animeComicEpisodeForm
                }
            }
            .overlay(alignment: .bottom) {
                if let ctx = onboardingContext {
                    onboardingPeekPill(ctx)
                        .padding(.bottom, 10)
                }
            }
            .frame(width: size.width, height: size.height)
            .onHover(perform: onHover)
        } else {
            let size = SeamMetrics.peekSize(for: peekStyle)
            Group {
                switch peekStyle {
                case .driftingCloud:
                    driftingCloudForm
                case .hangingScroll:
                    hangingScrollForm
                case .mountainRange:
                    mountainRangeForm
                case .bambooLeaf:
                    bambooLeafForm
                case .moonBamboo:
                    moonBambooForm
                }
            }
            .overlay(alignment: .bottom) {
                if let ctx = onboardingContext {
                    onboardingPeekPill(ctx)
                        .padding(.bottom, peekStyle == .moonBamboo ? 22 : (peekStyle == .bambooLeaf ? 14 : 10))
                }
            }
            .frame(width: size.width, height: size.height)
            .onHover(perform: onHover)
        }
    }

    @ViewBuilder
    private func onboardingPeekPill(_ ctx: PeekOnboardingContext) -> some View {
        HStack(spacing: 5) {
            Text("引导 \(ctx.currentStep)/\(ctx.totalSteps)")
                .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: .semibold))
                .foregroundStyle(palette.inkDan)

            Text(ctx.isLastStep ? "完成引导 ✓" : "下一步 →")
                .font(FuJianTypography.titleFont(10.6, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                .padding(.horizontal, 8)
                .padding(.vertical, 2.5)
                .background(
                    Capsule()
                        .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                )
        }
        .padding(.leading, 8)
        .padding(.trailing, 3)
        .padding(.vertical, 2.5)
        .background(
            Capsule()
                .fill(palette.seamBg.opacity(0.95))
        )
        .overlay(
            Capsule()
                .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.5 : 0.85)
        )
        .shadow(color: palette.shadow.opacity(0.16), radius: 4, y: 1.5)
        .overlay {
            FirstMouseActionSurface(
                showPointingHand: true,
                onHoverChanged: { _ in },
                onTrigger: ctx.onNext
            )
        }
    }

    // MARK: - Cartoon / Anime Single-Note Hover Peek Forms (4 Forms)

    /// 1. 胶带贴纸卡 (Strawberry Washi Tape + White Die-Cut Sticker Rim + Creamy Dot-Grid)
    private var animeWashiStickerForm: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText
        let outerShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let innerShape = RoundedRectangle(cornerRadius: 19, style: .continuous)

        return ZStack(alignment: .top) {
            ZStack {
                outerShape
                    .fill(Color.white)
                    .shadow(color: palette.shadow.opacity(0.24), radius: 14, y: 6)
                    .overlay(outerShape.strokeBorder(wash.border, lineWidth: 1.8))

                ZStack(alignment: .topLeading) {
                    wash.background
                    KawaiiNotebookBackdrop(dotOpacity: 0.40, showCloudsAndPaw: true)

                    animePeekCardContent(bodyCopy: bodyCopy, badgeStyle: .kawaii)
                        .padding(.horizontal, 16)
                        .padding(.top, 16)
                        .padding(.bottom, 13)
                }
                .clipShape(innerShape)
                .padding(5)
            }
            .padding(.top, 8)

            // Diagonal candy-striped Washi Tape across top center
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                context.fill(Path(roundedRect: rect, cornerSize: CGSize(width: 2, height: 2)), with: .color(wash.tabFill.opacity(0.94)))
                var x: CGFloat = -size.height
                while x < size.width + size.height {
                    var stripe = Path()
                    stripe.move(to: CGPoint(x: x, y: size.height))
                    stripe.addLine(to: CGPoint(x: x + 6, y: size.height))
                    stripe.addLine(to: CGPoint(x: x + size.height + 6, y: 0))
                    stripe.addLine(to: CGPoint(x: x + size.height, y: 0))
                    stripe.closeSubpath()
                    context.fill(stripe, with: .color(wash.capsuleColor.opacity(0.55)))
                    x += 12
                }
            }
            .frame(width: 96, height: 15)
            .rotationEffect(.degrees(-2))
            .shadow(color: wash.capsuleColor.opacity(0.18), radius: 2, y: 1)
            .allowsHitTesting(false)
        }
        .padding(6)
    }

    /// 2. 漫画台词框 (Pop Manga Speech Bubble + Directional Tail + 2.5pt Black G-Pen Ink + Hard Offset Shadow)
    private var animeMangaSpeechForm: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText
        let black = Color(hex: 0x111111)
        let cardShape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return ZStack {
            ZStack(alignment: .topLeading) {
                // Hard offset block shadow
                cardShape
                    .fill(black)
                    .offset(x: 5.5, y: 5.5)

                ZStack(alignment: .topLeading) {
                    Color(hex: 0xFFFDF6)
                    MangaHalftoneBackdrop(accentColor: wash.capsuleColor, showSpeedLines: true)

                    animePeekCardContent(bodyCopy: bodyCopy, badgeStyle: .manga)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 13)
                }
                .clipShape(cardShape)
                .overlay(cardShape.strokeBorder(black, lineWidth: 2.5))
            }
            .padding(.leading, edge == .left ? 12 : 4)
            .padding(.trailing, edge == .right ? 12 : 10)
            .padding(.top, edge == .top ? 12 : 4)
            .padding(.bottom, edge == .bottom ? 12 : 10)

            // Speech bubble pointer pointing directly toward the docked edge slip
            Canvas { context, size in
                var tail = Path()
                var border = Path()
                switch edge {
                case .right:
                    let y = size.height * 0.48
                    tail.move(to: CGPoint(x: size.width - 13, y: y - 8))
                    tail.addLine(to: CGPoint(x: size.width - 2, y: y))
                    tail.addLine(to: CGPoint(x: size.width - 13, y: y + 8))
                    tail.closeSubpath()
                    border.move(to: CGPoint(x: size.width - 12.5, y: y - 7.5))
                    border.addLine(to: CGPoint(x: size.width - 2, y: y))
                    border.addLine(to: CGPoint(x: size.width - 12.5, y: y + 7.5))
                case .left:
                    let y = size.height * 0.48
                    tail.move(to: CGPoint(x: 13, y: y - 8))
                    tail.addLine(to: CGPoint(x: 2, y: y))
                    tail.addLine(to: CGPoint(x: 13, y: y + 8))
                    tail.closeSubpath()
                    border.move(to: CGPoint(x: 12.5, y: y - 7.5))
                    border.addLine(to: CGPoint(x: 2, y: y))
                    border.addLine(to: CGPoint(x: 12.5, y: y + 7.5))
                case .top:
                    let x = size.width * 0.5
                    tail.move(to: CGPoint(x: x - 8, y: 13))
                    tail.addLine(to: CGPoint(x: x, y: 2))
                    tail.addLine(to: CGPoint(x: x + 8, y: 13))
                    tail.closeSubpath()
                    border.move(to: CGPoint(x: x - 7.5, y: 12.5))
                    border.addLine(to: CGPoint(x: x, y: 2))
                    border.addLine(to: CGPoint(x: x + 7.5, y: 12.5))
                case .bottom:
                    let x = size.width * 0.5
                    tail.move(to: CGPoint(x: x - 8, y: size.height - 13))
                    tail.addLine(to: CGPoint(x: x, y: size.height - 2))
                    tail.addLine(to: CGPoint(x: x + 8, y: size.height - 13))
                    tail.closeSubpath()
                    border.move(to: CGPoint(x: x - 7.5, y: size.height - 12.5))
                    border.addLine(to: CGPoint(x: x, y: size.height - 2))
                    border.addLine(to: CGPoint(x: x + 7.5, y: size.height - 12.5))
                }
                context.fill(tail, with: .color(Color(hex: 0xFFFDF6)))
                context.stroke(border, with: .color(black), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
            .allowsHitTesting(false)
        }
    }

    /// 3. 猫耳手账笺 (Peeking Cat-Eared Pastel Notebook Card)
    private var animeCatNotebookForm: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)

        return ZStack(alignment: .top) {
            // Twin cat ears rising from upper card shoulders
            HStack {
                catEarTriangle(fill: wash.capsuleColor)
                Spacer()
                catEarTriangle(fill: wash.capsuleColor)
            }
            .padding(.horizontal, 34)
            .allowsHitTesting(false)

            ZStack(alignment: .topLeading) {
                wash.background
                KawaiiNotebookBackdrop(dotOpacity: 0.36, showCloudsAndPaw: true)

                animePeekCardContent(bodyCopy: bodyCopy, badgeStyle: .kawaii)
                    .padding(.horizontal, 17)
                    .padding(.top, 15)
                    .padding(.bottom, 13)
            }
            .clipShape(shape)
            .overlay(
                ZStack {
                    shape.inset(by: 1.5).strokeBorder(Color.white, lineWidth: 2.5)
                    shape.strokeBorder(wash.capsuleColor.opacity(0.65), lineWidth: 1.8)
                }
            )
            .shadow(color: palette.shadow.opacity(0.22), radius: 13, y: 5)
            .padding(.top, 14)
        }
        .padding(6)
    }

    private func catEarTriangle(fill: Color) -> some View {
        Canvas { context, size in
            var ear = Path()
            ear.move(to: CGPoint(x: 2, y: size.height))
            ear.addLine(to: CGPoint(x: size.width * 0.5, y: 2))
            ear.addLine(to: CGPoint(x: size.width - 2, y: size.height))
            ear.closeSubpath()
            context.stroke(ear, with: .color(.white), style: StrokeStyle(lineWidth: 3.2, lineJoin: .round))
            context.fill(ear, with: .color(fill))

            var inner = Path()
            inner.move(to: CGPoint(x: 7, y: size.height - 1))
            inner.addLine(to: CGPoint(x: size.width * 0.5, y: 6.5))
            inner.addLine(to: CGPoint(x: size.width - 7, y: size.height - 1))
            inner.closeSubpath()
            context.fill(inner, with: .color(Color.white.opacity(0.70)))
        }
        .frame(width: 28, height: 17)
    }

    /// 4. 连载分镜卡 (Manga Episode Header Strip + Halftone Screentone + Hard Shadow)
    private var animeComicEpisodeForm: some View {
        let wash = palette.cardStyle(for: note.color)
        let bodyCopy = note.cardBodyText
        let black = Color(hex: 0x111111)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)

        return ZStack(alignment: .topLeading) {
            shape
                .fill(black)
                .offset(x: 5.5, y: 5.5)

            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Circle().fill(Color(hex: 0xFFE600)).frame(width: 7, height: 7)
                    Text("EPISODE · \(palette.groupName(group).uppercased())")
                        .font(.system(size: 10.2, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0xFFE600))
                    Spacer()
                    Text(note.isOverdue ? "URGENT!" : "MANGA NOTE")
                        .font(.system(size: 9.5, weight: .black, design: .monospaced))
                        .foregroundStyle(note.isOverdue ? Color(hex: 0xFF4D6D) : Color.white.opacity(0.8))
                }
                .padding(.horizontal, 12)
                .frame(height: 23)
                .background(black)

                ZStack(alignment: .topLeading) {
                    Color(hex: 0xFFFDF7)
                    MangaHalftoneBackdrop(accentColor: wash.capsuleColor, showSpeedLines: true)

                    animePeekCardContent(bodyCopy: bodyCopy, badgeStyle: .manga)
                        .padding(.horizontal, 15)
                        .padding(.top, 11)
                        .padding(.bottom, 12)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(black, lineWidth: 2.4))
        }
        .padding(.top, 4)
        .padding(.leading, 4)
        .padding(.trailing, 10)
        .padding(.bottom, 10)
    }

    private func animePeekCardContent(bodyCopy: String, badgeStyle: AnimeThemeMode) -> some View {
        let wash = palette.cardStyle(for: note.color)
        let isMangaStyle = badgeStyle == .manga
        let gName = group.displayName(for: .anime, animeMode: badgeStyle)

        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center, spacing: 6) {
                if isMangaStyle {
                    Text("#\(gName)")
                        .font(.system(size: 10.8, weight: .black, design: .rounded))
                        .foregroundStyle(Color(hex: 0x111111))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(wash.tabFill)
                        .overlay(Rectangle().strokeBorder(Color(hex: 0x111111), lineWidth: 1.5))
                } else {
                    Text("✿ \(gName)")
                        .font(.system(size: 10.8, weight: .heavy, design: .rounded))
                        .foregroundStyle(wash.capsuleColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(wash.tabFill))
                }

                if note.isPinned {
                    Text(palette.copy.pinBadge)
                        .font(.system(size: 10.6, weight: .bold, design: .rounded))
                        .foregroundStyle(isMangaStyle ? Color(hex: 0x111111) : palette.sealRed)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2)
                        .background(
                            RoundedRectangle(cornerRadius: isMangaStyle ? 3 : 8, style: .continuous)
                                .fill(isMangaStyle ? Color(hex: 0xFFE600) : palette.sealRedWash)
                        )
                        .overlay {
                            if isMangaStyle {
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .strokeBorder(Color(hex: 0x111111), lineWidth: 1.3)
                            }
                        }
                }

                if let dueAt = note.dueAt {
                    if note.isOverdue {
                        if isMangaStyle {
                            Text("! 已逾时")
                                .font(.system(size: 10.6, weight: .black, design: .rounded))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color(hex: 0xFF2E54))
                                .overlay(Rectangle().strokeBorder(Color(hex: 0x111111), lineWidth: 1.5))
                        } else {
                            Text("⏰ 已逾时")
                                .font(.system(size: 10.6, weight: .heavy, design: .rounded))
                                .foregroundStyle(palette.sealRed)
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(palette.sealRedWash))
                                .overlay(Capsule().strokeBorder(palette.sealRed.opacity(0.6), lineWidth: 1.1))
                        }
                    } else {
                        Text(DateText.dueShort(dueAt, isCompleted: note.isCompleted))
                            .font(.system(size: 10.6, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.inkDan)
                    }
                } else {
                    Text(DateText.relative(note.updatedAt))
                        .font(.system(size: 10.6, weight: .medium, design: .rounded))
                        .foregroundStyle(palette.inkDan)
                }

                Spacer(minLength: 4)

                AnimeCompleteStickerButton(
                    isCompleted: note.isCompleted,
                    palette: isMangaStyle ? .manga : .kawaii,
                    action: onToggleComplete
                )
            }

            Button(action: onOpenEditor) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(note.displayTitle)
                        .font(FuJianTypography.titleFont(fontSize.cardTitleSize + 1.2, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkJiao)
                        .strikethrough(note.isCompleted, color: palette.inkDan)
                        .opacity(note.isCompleted ? 0.50 : 1.0)
                        .lineLimit(bodyCopy.isEmpty ? 2 : 1)

                    if !bodyCopy.isEmpty {
                        Text(bodyCopy)
                            .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
                            .foregroundStyle(palette.inkNong)
                            .lineSpacing(2)
                            .lineLimit(2)
                            .opacity(note.isCompleted ? 0.52 : 1.0)
                    } else {
                        Text(palette.copy.emptyCardPrompt)
                            .font(FuJianTypography.bodyFont(fontSize.cardBodySize - 0.5, mode: fontMode))
                            .foregroundStyle(palette.inkQing)
                    }

                    Spacer(minLength: 0)

                    HStack {
                        Text(note.color.displayName(for: .anime, animeMode: badgeStyle))
                            .font(.system(size: 10.2, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.inkDan)
                        Spacer()
                        Text("点击卡片展开编辑 ▸")
                            .font(.system(size: 10.2, weight: .semibold, design: .rounded))
                            .foregroundStyle(palette.sealRed.opacity(0.85))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 1. 烟岚云笺 (Feathered Layered Drifting Mist Cloud)

    private var driftingCloudForm: some View {
        let tailOnLeft = (edge == .left)
        let mainShape = SongDriftingCloudShape(tailOnLeft: tailOnLeft)
        let backShape = SongCompanionCloudShape(tailOnLeft: tailOnLeft)
        let bodyCopy = note.cardBodyText

        return ZStack {
            backShape
                .fill(
                    LinearGradient(
                        colors: [paperTop.opacity(0.68), pigment.opacity(palette.isDark ? 0.36 : 0.42)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .blur(radius: 4.8)

            Canvas { context, size in
                let sx = size.width / 352.0
                let sy = size.height / 176.0
                func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    let rx = tailOnLeft ? (352.0 - x) : x
                    return CGPoint(x: rx * sx, y: y * sy)
                }
                var wisp = Path()
                wisp.move(to: pt(268, 158))
                wisp.addCurve(to: pt(332, 147), control1: pt(288, 152), control2: pt(312, 153))
                wisp.addCurve(to: pt(268, 158), control1: pt(320, 159), control2: pt(296, 164))
                wisp.closeSubpath()
                context.fill(wisp, with: .color(paperTop.opacity(0.60)))
            }
            .blur(radius: 0.6)
            .allowsHitTesting(false)

            ZStack {
                LinearGradient(colors: [paperTop, paperBottom], startPoint: .topLeading, endPoint: .bottomTrailing)

                if mountainDensity != .plain {
                    Canvas { context, size in
                        let w = size.width
                        let h = size.height
                        var mist = Path()
                        mist.move(to: CGPoint(x: w * 0.10, y: h * 0.74))
                        mist.addCurve(
                            to: CGPoint(x: w * 0.84, y: h * 0.65),
                            control1: CGPoint(x: w * 0.34, y: h * 0.62),
                            control2: CGPoint(x: w * 0.58, y: h * 0.80)
                        )
                        mist.addCurve(
                            to: CGPoint(x: w * 0.10, y: h * 0.74),
                            control1: CGPoint(x: w * 0.66, y: h * 0.82),
                            control2: CGPoint(x: w * 0.36, y: h * 0.85)
                        )
                        context.fill(mist, with: .color(pigment.opacity(0.15)))

                        var peak = Path()
                        peak.move(to: CGPoint(x: w * 0.48, y: h * 0.84))
                        peak.addLine(to: CGPoint(x: w * 0.63, y: h * 0.56))
                        peak.addLine(to: CGPoint(x: w * 0.72, y: h * 0.71))
                        peak.addLine(to: CGPoint(x: w * 0.79, y: h * 0.60))
                        peak.addLine(to: CGPoint(x: w * 0.90, y: h * 0.84))
                        peak.closeSubpath()
                        context.fill(
                            peak,
                            with: .linearGradient(
                                Gradient(colors: [pigment.opacity(0.24), pigment.opacity(0.0)]),
                                startPoint: CGPoint(x: w * 0.65, y: h * 0.56),
                                endPoint: CGPoint(x: w * 0.65, y: h * 0.84)
                            )
                        )
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipShape(mainShape)
            .overlay(
                mainShape
                    .stroke(pigment.opacity(palette.isDark ? 0.30 : 0.22), lineWidth: 0.95)
                    .blur(radius: 0.35)
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 2) {
                            rubricWithTimestamp
                            titleText(maxLines: bodyCopy.isEmpty ? 2 : 1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    CarvedCompleteSealButton(
                        isCompleted: note.isCompleted,
                        palette: palette,
                        fontMode: fontMode,
                        action: onToggleComplete
                    )
                    .padding(.top, 4)
                }

                Button(action: onOpenEditor) {
                    VStack(alignment: .leading, spacing: 0) {
                        if !bodyCopy.isEmpty {
                            bodyText(bodyCopy, maxLines: 2)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, tailOnLeft ? 62 : 50)
            .padding(.trailing, tailOnLeft ? 50 : 62)
            .padding(.top, 42)
            .padding(.bottom, 36)
        }
        .padding(4)
    }

    // MARK: - 2. 立轴花笺 (Tall 8-Column Vertical Hanging Scroll)

    private var hangingScrollForm: some View {
        let bodyCopy = note.cardBodyText
        let ruleColor = palette.isDark
            ? Color.white.opacity(0.07)
            : palette.sealRed.opacity(0.10)

        return VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 2.6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x3D4347), Color(hex: 0x181B1D)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 208, height: 5.5)

            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [paperTop, paperBottom], startPoint: .top, endPoint: .bottom)

                Canvas { context, size in
                    var x: CGFloat = 38
                    while x < size.width - 12 {
                        var col = Path()
                        col.move(to: CGPoint(x: x, y: 0))
                        col.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(col, with: .color(ruleColor), lineWidth: 0.7)
                        x += 38
                    }
                }
                .allowsHitTesting(false)

                if mountainDensity != .plain {
                    Canvas { context, size in
                        let w = size.width
                        var brow = Path()
                        brow.move(to: .zero)
                        brow.addLine(to: CGPoint(x: w, y: 0))
                        brow.addLine(to: CGPoint(x: w, y: 36))
                        brow.addQuadCurve(to: CGPoint(x: w * 0.56, y: 33), control: CGPoint(x: w * 0.78, y: 18))
                        brow.addQuadCurve(to: CGPoint(x: 0, y: 28), control: CGPoint(x: w * 0.32, y: 50))
                        brow.closeSubpath()
                        context.fill(
                            brow,
                            with: .linearGradient(
                                Gradient(colors: [pigment.opacity(0.28), pigment.opacity(0.0)]),
                                startPoint: CGPoint(x: w * 0.5, y: 0),
                                endPoint: CGPoint(x: w * 0.5, y: 52)
                            )
                        )

                        var ridge = Path()
                        ridge.move(to: CGPoint(x: 16, y: 32))
                        ridge.addQuadCurve(to: CGPoint(x: 112, y: 29), control: CGPoint(x: 64, y: 14))
                        ridge.addQuadCurve(to: CGPoint(x: w, y: 22), control: CGPoint(x: 154, y: 42))
                        context.stroke(ridge, with: .color(pigment.opacity(0.26)), lineWidth: 0.9)

                        let sun = CGRect(x: w - 42, y: 12, width: 9.5, height: 9.5)
                        context.fill(Path(ellipseIn: sun), with: .color(palette.sealRed.opacity(0.74)))
                    }
                    .frame(height: 54)
                    .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 5) {
                            rubricOnly
                            titleText(maxLines: 2)
                            if !bodyCopy.isEmpty {
                                bodyText(bodyCopy, maxLines: 5)
                                    .padding(.top, 2)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack(alignment: .bottom) {
                        Text(DateText.relative(note.updatedAt))
                            .font(FuJianTypography.titleFont(10.2, mode: fontMode))
                            .foregroundStyle(palette.inkQing)
                        Spacer()
                        CarvedCompleteSealButton(
                            isCompleted: note.isCompleted,
                            palette: palette,
                            fontMode: fontMode,
                            action: onToggleComplete
                        )
                    }
                }
                .padding(.horizontal, 15)
                .padding(.top, 38)
                .padding(.bottom, 12)
            }
            .frame(width: 194, height: 244)
            .overlay(
                Rectangle()
                    .strokeBorder(palette.boardBorder, lineWidth: 0.9)
            )

            ZStack {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x43494D), Color(hex: 0x16191B)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                HStack {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(palette.sealRed)
                        .frame(width: 4.5, height: 3.2)
                    Spacer()
                    RoundedRectangle(cornerRadius: 1)
                        .fill(palette.sealRed)
                        .frame(width: 4.5, height: 3.2)
                }
                .padding(.horizontal, 4)
            }
            .frame(width: 214, height: 7.5)
        }
        .padding(.vertical, 6)
    }

    // MARK: - 3. 远山叠嶂 ("以山为笺" — Soaring Song Mountain Range Silhouette + Rising Cinnabar Sun)

    private var mountainRangeForm: some View {
        let mtShape = SongMountainRangeShape()
        let bodyCopy = note.cardBodyText

        return ZStack {
            // Distant mountain range + Cinnabar rising sun peeking from behind the saddle (峰后半轮朱砂朝日 + 远岫叠影)
            Canvas { context, size in
                let sx = size.width / 352.0
                let sy = size.height / 182.0
                func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    CGPoint(x: x * sx, y: y * sy)
                }

                let sunCenter = pt(242, 28)
                let haloR = 19 * sx
                let coreR = 12.5 * sx
                context.fill(
                    Path(ellipseIn: CGRect(x: sunCenter.x - haloR, y: sunCenter.y - haloR, width: haloR * 2, height: haloR * 2)),
                    with: .color(palette.sealRed.opacity(0.18))
                )
                context.fill(
                    Path(ellipseIn: CGRect(x: sunCenter.x - coreR, y: sunCenter.y - coreR, width: coreR * 2, height: coreR * 2)),
                    with: .color(palette.sealRed.opacity(0.86))
                )

                var far = Path()
                far.move(to: pt(38, 62))
                far.addCurve(to: pt(108, 20), control1: pt(62, 32), control2: pt(84, 18))
                far.addCurve(to: pt(172, 40), control1: pt(132, 22), control2: pt(148, 42))
                far.addCurve(to: pt(258, 20), control1: pt(202, 38), control2: pt(232, 16))
                far.addCurve(to: pt(316, 74), control1: pt(282, 24), control2: pt(302, 52))
                far.addLine(to: pt(40, 84))
                far.closeSubpath()
                context.fill(far, with: .color(pigment.opacity(palette.isDark ? 0.34 : 0.28)))
            }
            .allowsHitTesting(false)

            // Main Mountain Note Body: Mineral-ink summit dissolving into Xuan cloud belly
            ZStack {
                paperTop
                LinearGradient(
                    stops: [
                        .init(color: pigment.opacity(palette.isDark ? 0.50 : 0.40), location: 0.0),
                        .init(color: paperTop, location: 0.30),
                        .init(color: paperBottom, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                Canvas { context, size in
                    let sx = size.width / 352.0
                    let sy = size.height / 182.0
                    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        CGPoint(x: x * sx, y: y * sy)
                    }

                    // Internal mountain ridge wrinkle strokes (山脊皴法折线)
                    var r1 = Path()
                    r1.move(to: pt(182, 10))
                    r1.addCurve(to: pt(134, 62), control1: pt(174, 32), control2: pt(158, 48))
                    context.stroke(r1, with: .color(pigment.opacity(0.28)), lineWidth: 1.15)

                    var r2 = Path()
                    r2.move(to: pt(68, 48))
                    r2.addCurve(to: pt(116, 74), control1: pt(78, 62), control2: pt(94, 70))
                    context.stroke(r2, with: .color(pigment.opacity(0.18)), lineWidth: 0.95)

                    // Calm river mist ripples at the mountain foot
                    var w1 = Path()
                    w1.move(to: pt(56, 154))
                    w1.addLine(to: pt(138, 154))
                    context.stroke(w1, with: .color(pigment.opacity(0.20)), style: StrokeStyle(lineWidth: 1.0, lineCap: .round))

                    var w2 = Path()
                    w2.move(to: pt(112, 158))
                    w2.addLine(to: pt(214, 158))
                    context.stroke(w2, with: .color(pigment.opacity(0.14)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
                }
                .allowsHitTesting(false)
            }
            .clipShape(mtShape)
            .overlay(
                mtShape.stroke(pigment.opacity(0.45), lineWidth: 1.35)
            )

            // Typography nestled strictly inside the open mountain cloud-belly
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top, spacing: 8) {
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 2) {
                            rubricWithTimestamp
                            titleText(maxLines: bodyCopy.isEmpty ? 2 : 1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    CarvedCompleteSealButton(
                        isCompleted: note.isCompleted,
                        palette: palette,
                        fontMode: fontMode,
                        action: onToggleComplete
                    )
                    .padding(.top, 2)
                }

                Button(action: onOpenEditor) {
                    VStack(alignment: .leading, spacing: 0) {
                        if !bodyCopy.isEmpty {
                            bodyText(bodyCopy, maxLines: 2)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 48)
            .padding(.top, 60)
            .padding(.bottom, 30)
        }
        .padding(3)
    }

    // MARK: - 4. 一叶浮竹 ("一叶浮笺" — Sweeping Bamboo Leaf + Water Ripples)

    private var bambooLeafForm: some View {
        let stemOnLeft = (edge == .left)
        let leafShape = FloatingBambooLeafShape(stemOnLeft: stemOnLeft)
        let bodyCopy = note.cardBodyText

        return ZStack {
            // Water ripples & short bamboo petiole stem
            Canvas { context, size in
                let sx = size.width / 358.0
                let sy = size.height / 178.0
                func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                    let rx = stemOnLeft ? (358.0 - x) : x
                    return CGPoint(x: rx * sx, y: y * sy)
                }

                // Concentric water ripples beneath floating leaf (水面微澜涟漪)
                let r1 = CGRect(x: size.width * 0.5 - 112 * sx, y: 151 * sy, width: 224 * sx, height: 18 * sy)
                context.stroke(
                    Path(ellipseIn: r1),
                    with: .color(pigment.opacity(0.26)),
                    style: StrokeStyle(lineWidth: 1.0, dash: [18, 8])
                )

                let r2 = CGRect(x: size.width * 0.5 - 74 * sx, y: 158 * sy, width: 148 * sx, height: 10 * sy)
                context.stroke(
                    Path(ellipseIn: r2),
                    with: .color(pigment.opacity(0.18)),
                    style: StrokeStyle(lineWidth: 0.8)
                )

                // Short bamboo leaf petiole stem pointing toward the edge brushstroke
                var stem = Path()
                stem.move(to: pt(338, 79))
                stem.addQuadCurve(to: pt(356, 81), control: pt(348, 83))
                context.stroke(stem, with: .color(pigment.opacity(0.68)), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
            }
            .allowsHitTesting(false)

            // Main Sweeping Bamboo Leaf Body
            ZStack {
                paperTop
                LinearGradient(
                    stops: [
                        .init(color: paperTop, location: 0.0),
                        .init(color: paperBottom, location: 0.72),
                        .init(color: pigment.opacity(palette.isDark ? 0.34 : 0.22), location: 1.0)
                    ],
                    startPoint: stemOnLeft ? .topTrailing : .topLeading,
                    endPoint: stemOnLeft ? .bottomLeading : .bottomTrailing
                )

                // Bamboo leaf midrib & side vein hairlines (竹叶主副叶脉)
                Canvas { context, size in
                    let sx = size.width / 358.0
                    let sy = size.height / 178.0
                    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        let rx = stemOnLeft ? (358.0 - x) : x
                        return CGPoint(x: rx * sx, y: y * sy)
                    }

                    var midrib = Path()
                    midrib.move(to: pt(10, 55))
                    midrib.addCurve(to: pt(346, 85), control1: pt(98, 74), control2: pt(222, 94))
                    context.stroke(midrib, with: .color(pigment.opacity(0.13)), lineWidth: 1.15)

                    var sideVein = Path()
                    sideVein.move(to: pt(56, 36))
                    sideVein.addCurve(to: pt(320, 76), control1: pt(134, 50), control2: pt(220, 66))
                    context.stroke(sideVein, with: .color(pigment.opacity(0.075)), lineWidth: 0.8)
                }
                .allowsHitTesting(false)
            }
            .clipShape(leafShape)
            .overlay(
                leafShape.stroke(pigment.opacity(0.46), lineWidth: 1.35)
            )

            // Typography balanced strictly inside the broad central leaf blade
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top, spacing: 8) {
                    Button(action: onOpenEditor) {
                        VStack(alignment: .leading, spacing: 2) {
                            rubricWithTimestamp
                            titleText(maxLines: bodyCopy.isEmpty ? 2 : 1)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    CarvedCompleteSealButton(
                        isCompleted: note.isCompleted,
                        palette: palette,
                        fontMode: fontMode,
                        action: onToggleComplete
                    )
                    .padding(.top, 4)
                }

                if !bodyCopy.isEmpty {
                    Button(action: onOpenEditor) {
                        bodyText(bodyCopy, maxLines: 2)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.leading, stemOnLeft ? 64 : 68)
            .padding(.trailing, stemOnLeft ? 68 : 64)
            .padding(.top, 38)
            .padding(.bottom, 40)
        }
        .padding(3)
    }

    // MARK: - 5. 云破满月 (Moonlight Garden Mirror + Frame-Breaking Ink Bamboo Twig & Wispy Cloud)

    private var moonBambooForm: some View {
        let bodyCopy = note.cardBodyText
        let moonDiameter: CGFloat = 226
        let moonCenter = CGPoint(x: 138, y: 128)

        return ZStack {
            // Soft lunar halo
            Circle()
                .fill(paperTop.opacity(0.10))
                .frame(width: moonDiameter + 10, height: moonDiameter + 10)
                .position(moonCenter)
                .allowsHitTesting(false)

            // Main Full-Moon Mirror Paper
            ZStack {
                RadialGradient(
                    stops: [
                        .init(color: paperTop, location: 0.0),
                        .init(color: paperBottom, location: 0.82),
                        .init(color: pigment.opacity(palette.isDark ? 0.26 : 0.16), location: 1.0)
                    ],
                    center: .topLeading,
                    startRadius: 12,
                    endRadius: moonDiameter
                )

                if mountainDensity != .plain {
                    Canvas { context, size in
                        let w = size.width
                        let h = size.height
                        var mt = Path()
                        mt.move(to: CGPoint(x: 0, y: h))
                        mt.addLine(to: CGPoint(x: 0, y: h * 0.76))
                        mt.addQuadCurve(to: CGPoint(x: w * 0.56, y: h * 0.74), control: CGPoint(x: w * 0.28, y: h * 0.60))
                        mt.addQuadCurve(to: CGPoint(x: w, y: h * 0.66), control: CGPoint(x: w * 0.80, y: h * 0.84))
                        mt.addLine(to: CGPoint(x: w, y: h))
                        mt.closeSubpath()
                        context.fill(mt, with: .color(pigment.opacity(0.16)))
                    }
                    .allowsHitTesting(false)
                }
            }
            .frame(width: moonDiameter, height: moonDiameter)
            .clipShape(Circle())
            .overlay(
                Circle().strokeBorder(pigment.opacity(0.36), lineWidth: 1.25)
            )
            .overlay(
                Circle()
                    .inset(by: 5)
                    .strokeBorder(pigment.opacity(0.12), lineWidth: 0.7)
                    .allowsHitTesting(false)
            )
            .position(moonCenter)

            // Frame-breaking top-left ink bamboo twig & lower-right wispy cloud ("云破月来花弄影")
            Canvas { context, _ in
                // Slanted bamboo branch breaking beyond upper-left moon rim
                var twig = Path()
                twig.move(to: CGPoint(x: 12, y: 67))
                twig.addQuadCurve(to: CGPoint(x: 89, y: 35), control: CGPoint(x: 46, y: 44))
                context.stroke(twig, with: .color(pigment.opacity(0.74)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))

                // Exterior bamboo leaf 1
                var leaf1 = Path()
                leaf1.move(to: CGPoint(x: 48, y: 45))
                leaf1.addCurve(to: CGPoint(x: 6, y: 24), control1: CGPoint(x: 36, y: 30), control2: CGPoint(x: 20, y: 24))
                leaf1.addCurve(to: CGPoint(x: 48, y: 45), control1: CGPoint(x: 20, y: 34), control2: CGPoint(x: 34, y: 42))
                leaf1.closeSubpath()
                context.fill(leaf1, with: .color(pigment.opacity(0.80)))

                // Exterior bamboo leaf 2
                var leaf2 = Path()
                leaf2.move(to: CGPoint(x: 64, y: 39))
                leaf2.addCurve(to: CGPoint(x: 42, y: 6), control1: CGPoint(x: 60, y: 24), control2: CGPoint(x: 52, y: 13))
                leaf2.addCurve(to: CGPoint(x: 64, y: 39), control1: CGPoint(x: 48, y: 20), control2: CGPoint(x: 55, y: 31))
                leaf2.closeSubpath()
                context.fill(leaf2, with: .color(pigment.opacity(0.64)))

                // Interior bamboo leaf 3
                var leaf3 = Path()
                leaf3.move(to: CGPoint(x: 76, y: 36))
                leaf3.addCurve(to: CGPoint(x: 108, y: 58), control1: CGPoint(x: 88, y: 46), control2: CGPoint(x: 98, y: 54))
                leaf3.addCurve(to: CGPoint(x: 76, y: 36), control1: CGPoint(x: 94, y: 46), control2: CGPoint(x: 86, y: 38))
                leaf3.closeSubpath()
                context.fill(leaf3, with: .color(pigment.opacity(0.46)))

                // Wispy drifting cloud overlapping the lower-right moon rim
                var cloud = Path()
                cloud.move(to: CGPoint(x: 155, y: 218))
                cloud.addCurve(to: CGPoint(x: 231, y: 196), control1: CGPoint(x: 175, y: 204), control2: CGPoint(x: 207, y: 204))
                cloud.addCurve(to: CGPoint(x: 256, y: 201), control1: CGPoint(x: 245, y: 192), control2: CGPoint(x: 252, y: 196))
                cloud.addCurve(to: CGPoint(x: 181, y: 226), control1: CGPoint(x: 241, y: 216), control2: CGPoint(x: 213, y: 227))
                cloud.addCurve(to: CGPoint(x: 155, y: 218), control1: CGPoint(x: 165, y: 225), control2: CGPoint(x: 159, y: 222))
                cloud.closeSubpath()
                context.fill(cloud, with: .color(paperTop))
                context.stroke(cloud, with: .color(pigment.opacity(0.30)), lineWidth: 1.0)
            }
            .allowsHitTesting(false)

            // Left-Aligned Literary Typography Inside the Moon Mirror
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center) {
                    rubricOnly
                    Spacer()
                    CarvedCompleteSealButton(
                        isCompleted: note.isCompleted,
                        palette: palette,
                        fontMode: fontMode,
                        action: onToggleComplete
                    )
                }

                Button(action: onOpenEditor) {
                    VStack(alignment: .leading, spacing: 6) {
                        titleText(maxLines: 2)
                        if !bodyCopy.isEmpty {
                            bodyText(bodyCopy, maxLines: 3)
                        }
                        Spacer(minLength: 0)
                        Text(DateText.relative(note.updatedAt))
                            .font(FuJianTypography.titleFont(10.0, mode: fontMode))
                            .foregroundStyle(palette.inkQing)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, 60)
            .padding(.trailing, 54)
            .padding(.top, 64)
            .padding(.bottom, 56)
        }
    }

    // MARK: - Shared Typography Helpers

    private var rubricOnly: some View {
        HStack(spacing: 5) {
            Text("\(palette.groupSeal(group)) · \(palette.groupName(group))")
                .font(FuJianTypography.titleFont(10.8, mode: fontMode, weight: .semibold))
                .foregroundStyle(pigment)

            if note.isPinned {
                Text("镇纸")
                    .font(FuJianTypography.titleFont(10.4, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.inkNong)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(palette.inkWash)
                    )
            }

            if note.hasImages {
                Image(systemName: "photo")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.inkDan)
            }

            if let dueAt = note.dueAt {
                if note.isOverdue {
                    Text("已逾时")
                        .font(FuJianTypography.titleFont(10.6, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.sealRed)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                .fill(palette.sealRedWash)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                .strokeBorder(palette.sealRed.opacity(0.6), lineWidth: 0.85)
                        )
                } else {
                    Text("· \(DateText.dueShort(dueAt, isCompleted: note.isCompleted))")
                        .font(FuJianTypography.titleFont(10.6, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.inkDan)
                }
            }
        }
    }

    private var rubricWithTimestamp: some View {
        HStack(spacing: 4.5) {
            rubricOnly
            if note.dueAt == nil {
                Text("· \(DateText.relative(note.updatedAt))")
                    .font(FuJianTypography.titleFont(10.6, mode: fontMode))
                    .foregroundStyle(palette.inkQing)
            }
        }
    }

    private func titleText(maxLines: Int) -> some View {
        Text(note.displayTitle)
            .font(FuJianTypography.titleFont(fontSize.cardTitleSize + 0.8, mode: fontMode, weight: .bold))
            .foregroundStyle(palette.inkJiao)
            .strikethrough(note.isCompleted, color: palette.inkDan)
            .opacity(note.isCompleted ? 0.48 : 1.0)
            .lineLimit(maxLines)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func bodyText(_ copy: String, maxLines: Int) -> some View {
        Text(copy)
            .font(FuJianTypography.bodyFont(fontSize.cardBodySize, mode: fontMode))
            .foregroundStyle(palette.inkNong)
            .lineSpacing(2.0)
            .lineLimit(maxLines)
            .opacity(note.isCompleted ? 0.48 : 1.0)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
