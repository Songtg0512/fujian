import FuJianCore
import SwiftUI

/// Renders the 6 configurable Shanshui & Wenfang edge-docked forms:
/// 1. `.capsuleToTabs` (`枯笔墨锋` — default): tapered calligraphic dry-brush vertical ink strokes + feibai hair-line.
/// 2. `.plumBranch` (`疏枝点梅`): continuous gnarled Song ink branch + 5-petal plum blossom + unframed floating glyph.
/// 3. `.collectorSeals` (`古画骑缝`): Palace Museum scroll-margin collector seals (broken-frame square, solid Cinnabar, oval).
/// 4. `.inkHalo` (`水晕墨章`): wet-on-wet Xuan paper ink diffusion halo drops + satellite spatter dot + center glyph.
/// 5. `.riverSkiff` (`野渡扁舟`): upright miniature Song ink skiff + arched canopy + bow lantern + floating glyph.
/// 6. `.inkBadges` (`分类卷章`): grouped category seal tiles that open the filtered overview board.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    private struct ResolvedSlip: Identifiable {
        let index: Int
        let glyph: String
        let color: NoteColor
        let isOverdue: Bool
        let isPinned: Bool
        var id: Int { index }
    }

    private var resolvedSlips: [ResolvedSlip] {
        if state.slips.isEmpty {
            return [ResolvedSlip(index: 0, glyph: "浮", color: .yuanshan, isOverdue: false, isPinned: false)]
        }
        return state.slips.enumerated().map { idx, item in
            ResolvedSlip(
                index: idx,
                glyph: item.microGlyphs.first ?? "笺",
                color: item.color,
                isOverdue: item.isOverdue,
                isPinned: item.isPinned
            )
        }
    }

    var body: some View {
        if state.visualStyle == .anime {
            animeBody
        } else {
            shanshuiBody
        }
    }

    @ViewBuilder
    private var shanshuiBody: some View {
        switch state.displayMode {
        case .capsuleToTabs:
            singleNoteStripContainer(mode: .capsuleToTabs) { slip, isHovered in
                if state.edge.isVertical {
                    verticalFeibaiBrushStroke(
                        color: slip.color,
                        isOverdue: slip.isOverdue,
                        isPinned: slip.isPinned,
                        isHovered: isHovered
                    )
                } else {
                    horizontalFeibaiBrushStroke(
                        color: slip.color,
                        isOverdue: slip.isOverdue,
                        isPinned: slip.isPinned,
                        isHovered: isHovered
                    )
                }
            }
        case .plumBranch:
            plumBranchStrip
        case .collectorSeals:
            singleNoteStripContainer(mode: .collectorSeals) { slip, isHovered in
                collectorSealNode(slip: slip, isHovered: isHovered)
            }
        case .inkHalo:
            singleNoteStripContainer(mode: .inkHalo) { slip, isHovered in
                inkHaloNode(slip: slip, isHovered: isHovered)
            }
        case .riverSkiff:
            singleNoteStripContainer(mode: .riverSkiff) { slip, isHovered in
                riverSkiffNode(slip: slip, isHovered: isHovered)
            }
        case .inkBadges:
            categoryBadgesStrip
        }
    }

    // MARK: - Cartoon / Anime Edge-Docked Micro-Tabs (5 Forms)

    @ViewBuilder
    private var animeBody: some View {
        switch state.animeEdgeMode {
        case .catEars:
            animeSingleStripContainer(mode: .catEars) { slip, isHovered in
                catEarsStickerNode(slip: slip, isHovered: isHovered)
            }
        case .pawPad:
            animeSingleStripContainer(mode: .pawPad) { slip, isHovered in
                pawPadBubbleNode(slip: slip, isHovered: isHovered)
            }
        case .mangaSlash:
            animeSingleStripContainer(mode: .mangaSlash) { slip, isHovered in
                mangaSlashNode(slip: slip, isHovered: isHovered)
            }
        case .comicBurst:
            animeSingleStripContainer(mode: .comicBurst) { slip, isHovered in
                comicBurstNode(slip: slip, isHovered: isHovered)
            }
        case .animeBadges:
            animeCategoryBadgesStrip
        }
    }

    @ViewBuilder
    private func animeSingleStripContainer<ItemContent: View>(
        mode: AnimeEdgeMode,
        @ViewBuilder itemContent: @escaping (ResolvedSlip, Bool) -> ItemContent
    ) -> some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let gap = SeamMetrics.animeItemGap(mode: mode)

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.animeFooterTopGap) {
                VStack(alignment: isRight ? .trailing : .leading, spacing: gap) {
                    ForEach(resolvedSlips) { slip in
                        itemContent(slip, state.hoveredTabIndex == slip.index)
                    }
                }
                animeFooterButtons(vertical: true, panelThickness: SeamMetrics.animePanelThickness(mode: mode))
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.animeFooterTopGap) {
                HStack(alignment: isTop ? .top : .bottom, spacing: gap) {
                    ForEach(resolvedSlips) { slip in
                        itemContent(slip, state.hoveredTabIndex == slip.index)
                    }
                }
                animeFooterButtons(vertical: false, panelThickness: SeamMetrics.animePanelThickness(mode: mode))
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func animeSlipFill(for slip: ResolvedSlip) -> Color {
        if slip.isOverdue { return palette.sealRed }
        return palette.cardStyle(for: slip.color).capsuleColor
    }

    /// 1. 猫耳贴纸签 (Cat-Ear Die-Cut Pastel Sticker Tab)
    private func catEarsStickerNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let fill = animeSlipFill(for: slip)
        let ext = SeamMetrics.animeItemExtent(mode: .catEars, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.animePanelThickness(mode: .catEars)

        return ZStack {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                let bodyRect = CGRect(x: 3, y: 7.5, width: w - 6, height: h - 9.5)
                let bodyPath = Path(roundedRect: bodyRect, cornerSize: CGSize(width: 9, height: 9))

                // Left & right cute cat ears
                var leftEar = Path()
                leftEar.move(to: CGPoint(x: bodyRect.minX + 1.5, y: bodyRect.minY + 3))
                leftEar.addLine(to: CGPoint(x: bodyRect.minX + 5.5, y: 1.5))
                leftEar.addLine(to: CGPoint(x: bodyRect.midX - 0.5, y: bodyRect.minY + 2))
                leftEar.closeSubpath()

                var rightEar = Path()
                rightEar.move(to: CGPoint(x: bodyRect.midX + 0.5, y: bodyRect.minY + 2))
                rightEar.addLine(to: CGPoint(x: bodyRect.maxX - 5.5, y: 1.5))
                rightEar.addLine(to: CGPoint(x: bodyRect.maxX - 1.5, y: bodyRect.minY + 3))
                rightEar.closeSubpath()

                // White sticker border
                context.stroke(leftEar, with: .color(.white), style: StrokeStyle(lineWidth: 3.0, lineJoin: .round))
                context.stroke(rightEar, with: .color(.white), style: StrokeStyle(lineWidth: 3.0, lineJoin: .round))
                context.stroke(bodyPath, with: .color(.white), lineWidth: 3.0)

                context.fill(leftEar, with: .color(fill))
                context.fill(rightEar, with: .color(fill))
                context.fill(bodyPath, with: .color(fill))

                // Inner pink ear triangles
                var innerL = Path()
                innerL.move(to: CGPoint(x: bodyRect.minX + 3.4, y: bodyRect.minY + 1.8))
                innerL.addLine(to: CGPoint(x: bodyRect.minX + 5.6, y: 4.0))
                innerL.addLine(to: CGPoint(x: bodyRect.midX - 2.2, y: bodyRect.minY + 1.5))
                innerL.closeSubpath()
                context.fill(innerL, with: .color(Color.white.opacity(0.65)))

                var innerR = Path()
                innerR.move(to: CGPoint(x: bodyRect.midX + 2.2, y: bodyRect.minY + 1.5))
                innerR.addLine(to: CGPoint(x: bodyRect.maxX - 5.6, y: 4.0))
                innerR.addLine(to: CGPoint(x: bodyRect.maxX - 3.4, y: bodyRect.minY + 1.8))
                innerR.closeSubpath()
                context.fill(innerR, with: .color(Color.white.opacity(0.65)))

                if slip.isOverdue || slip.isPinned {
                    let badge = CGRect(x: bodyRect.maxX - 5.5, y: bodyRect.minY - 1, width: 5.5, height: 5.5)
                    context.fill(Path(ellipseIn: badge), with: .color(Color(hex: 0xFFD166)))
                }
            }

            Text(slip.glyph)
                .font(.system(size: 12.2, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.white)
                .offset(y: 3)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .shadow(color: fill.opacity(0.32), radius: 4, y: 2)
        .scaleEffect(isHovered ? 1.08 : 1.0)
        .offset(hoverOffset(isHovered: isHovered, distance: 3.5))
        .animation(Theme.quickSpring, value: isHovered)
    }

    /// 2. 肉垫气泡签 (Cat Paw-Pad Candy Bubble)
    private func pawPadBubbleNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let fill = animeSlipFill(for: slip)
        let ext = SeamMetrics.animeItemExtent(mode: .pawPad, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.animePanelThickness(mode: .pawPad)

        return ZStack {
            Circle()
                .fill(Color.white)
                .padding(2)
                .shadow(color: fill.opacity(0.28), radius: 4, y: 2)

            Circle()
                .fill(fill.opacity(0.18))
                .padding(3.5)
                .overlay(
                    Circle()
                        .strokeBorder(fill, lineWidth: 1.8)
                        .padding(3.5)
                )

            // Cute top paw toe-beans
            Canvas { context, size in
                let cx = size.width * 0.5
                for (ox, oy): (CGFloat, CGFloat) in [(-5.5, 6.8), (0, 5.2), (5.5, 6.8)] {
                    let bean = CGRect(x: cx + ox - 1.7, y: oy - 1.7, width: 3.4, height: 3.4)
                    context.fill(Path(ellipseIn: bean), with: .color(fill.opacity(0.55)))
                }
            }

            Text(slip.glyph)
                .font(.system(size: 11.8, weight: .heavy, design: .rounded))
                .foregroundStyle(fill)
                .offset(y: 2.5)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .scaleEffect(isHovered ? 1.08 : 1.0)
        .offset(hoverOffset(isHovered: isHovered, distance: 3.2))
        .animation(Theme.quickSpring, value: isHovered)
    }

    /// 3. 漫格斜签 (Pop Manga Skewed Action Slash Tab with 2.2pt Black G-Pen Ink & Hard Offset Shadow)
    private func mangaSlashNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let wash = palette.cardStyle(for: slip.color)
        let fill: Color = {
            if slip.isOverdue { return Color(hex: 0xFF2E54) }
            if palette.isManga { return wash.tabFill }
            let vivid: [UInt32] = [0xFFE600, 0x38B6FF, 0x52E59B, 0xFF5C77, 0xB388FF]
            return Color(hex: vivid[slip.index % vivid.count])
        }()
        let textCol: Color = slip.isOverdue ? .white : Color(hex: 0x111111)
        let ext = SeamMetrics.animeItemExtent(mode: .mangaSlash, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.animePanelThickness(mode: .mangaSlash)
        let isRight = state.edge == .right

        return ZStack {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                let slant: CGFloat = 3.5

                func makeSlash(dx: CGFloat, dy: CGFloat) -> Path {
                    var p = Path()
                    p.move(to: CGPoint(x: 4 + dx, y: 3 + slant + dy))
                    p.addLine(to: CGPoint(x: w - 3 + dx, y: 3 + dy))
                    p.addLine(to: CGPoint(x: w - 3 + dx, y: h - 5 - slant + dy))
                    p.addLine(to: CGPoint(x: 4 + dx, y: h - 5 + dy))
                    p.closeSubpath()
                    return p
                }

                let shadowPath = makeSlash(dx: isRight ? -2.4 : 2.4, dy: 2.4)
                context.fill(shadowPath, with: .color(Color(hex: 0x111111)))

                let mainPath = makeSlash(dx: 0, dy: 0)
                context.fill(mainPath, with: .color(fill))
                context.stroke(mainPath, with: .color(Color(hex: 0x111111)), style: StrokeStyle(lineWidth: 2.0, lineJoin: .round))
            }

            Text(slip.isOverdue || slip.isPinned ? "\(slip.glyph)!" : slip.glyph)
                .font(.system(size: 11.8, weight: .black, design: .rounded))
                .foregroundStyle(textCol)
                .offset(y: -1)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .offset(hoverOffset(isHovered: isHovered, distance: 3.8))
        .animation(Theme.quickSpring, value: isHovered)
    }

    /// 4. 波普星爆签 (10-Point Comic Action Starburst Sticker)
    private func comicBurstNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let fill: Color = slip.isOverdue ? Color(hex: 0xFF2E54) : (palette.isManga ? Color(hex: 0xFFE600) : animeSlipFill(for: slip))
        let fg: Color = (palette.isManga && !slip.isOverdue) ? Color(hex: 0x111111) : .white
        let ext = SeamMetrics.animeItemExtent(mode: .comicBurst, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.animePanelThickness(mode: .comicBurst)

        return ZStack {
            Canvas { context, size in
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                var star = Path()
                let points = 12
                for i in 0..<points {
                    let r: CGFloat = i.isMultiple(of: 2) ? 14.5 : 10.2
                    let rad = Double(i) * (2.0 * .pi / Double(points)) - .pi / 2.0
                    let pt = CGPoint(x: cx + CGFloat(cos(rad)) * r, y: cy + CGFloat(sin(rad)) * r)
                    if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
                }
                star.closeSubpath()
                let borderCol = palette.isManga ? Color(hex: 0x111111) : Color.white
                context.fill(star, with: .color(fill))
                context.stroke(star, with: .color(borderCol), style: StrokeStyle(lineWidth: 1.8, lineJoin: .round))
            }

            Text(slip.glyph)
                .font(.system(size: 11.2, weight: .black, design: .rounded))
                .foregroundStyle(fg)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .scaleEffect(isHovered ? 1.1 : 1.0)
        .offset(hoverOffset(isHovered: isHovered, distance: 3.4))
        .animation(Theme.quickSpring, value: isHovered)
    }

    /// 5. 分类萌章 (Anime Grouped Category Badges)
    @ViewBuilder
    private var animeCategoryBadgesStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let radius: CGFloat = palette.isKawaii ? 8 : 4

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.animeFooterTopGap) {
                VStack(alignment: isRight ? .trailing : .leading, spacing: 5) {
                    if state.badges.isEmpty {
                        animeCategoryTile(text: "浮", color: .yuanshan, hasOverdue: false, radius: radius)
                    } else {
                        ForEach(state.badges) { b in
                            animeCategoryTile(text: b.sealCharacter, color: b.color, hasOverdue: b.hasOverdue, radius: radius)
                        }
                    }
                }
                animeMicroButton(label: "＋", accent: true)
                    .frame(width: SeamMetrics.animePanelThickness(mode: .animeBadges), alignment: .center)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.animeFooterTopGap) {
                HStack(alignment: isTop ? .top : .bottom, spacing: 5) {
                    if state.badges.isEmpty {
                        animeCategoryTile(text: "浮", color: .yuanshan, hasOverdue: false, radius: radius)
                    } else {
                        ForEach(state.badges) { b in
                            animeCategoryTile(text: b.sealCharacter, color: b.color, hasOverdue: b.hasOverdue, radius: radius)
                        }
                    }
                }
                animeMicroButton(label: "＋", accent: true)
                    .frame(height: SeamMetrics.animePanelThickness(mode: .animeBadges), alignment: .center)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func animeCategoryTile(text: String, color: NoteColor, hasOverdue: Bool, radius: CGFloat) -> some View {
        let wash = palette.cardStyle(for: color)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return Text(text)
            .font(.system(size: 11.2, weight: .heavy, design: .rounded))
            .foregroundStyle(hasOverdue ? .white : palette.inkJiao)
            .frame(width: 24, height: 28)
            .background(hasOverdue ? palette.sealRed : wash.tabFill)
            .clipShape(shape)
            .overlay(
                shape.strokeBorder(
                    palette.isManga ? Color(hex: 0x111111) : Color.white,
                    lineWidth: palette.isManga ? 1.8 : 1.8
                )
            )
    }

    @ViewBuilder
    private func animeFooterButtons(vertical: Bool, panelThickness: CGFloat) -> some View {
        if vertical {
            VStack(spacing: SeamMetrics.animeActionButtonGap) {
                if state.overflowCount > 0 {
                    animeMicroButton(label: "+\(state.overflowCount)", accent: false)
                }
                animeMicroButton(label: state.isBoardOpen ? "×" : "匣", accent: state.isBoardOpen)
                animeMicroButton(label: "＋", accent: true)
            }
            .frame(width: panelThickness, alignment: .center)
            .opacity(state.isHovered || state.isBoardOpen ? 1.0 : 0.90)
            .animation(Theme.quickSpring, value: state.isHovered)
        } else {
            HStack(spacing: SeamMetrics.animeActionButtonGap) {
                if state.overflowCount > 0 {
                    animeMicroButton(label: "+\(state.overflowCount)", accent: false)
                }
                animeMicroButton(label: state.isBoardOpen ? "×" : "匣", accent: state.isBoardOpen)
                animeMicroButton(label: "＋", accent: true)
            }
            .frame(height: panelThickness, alignment: .center)
            .opacity(state.isHovered || state.isBoardOpen ? 1.0 : 0.90)
            .animation(Theme.quickSpring, value: state.isHovered)
        }
    }

    private func animeMicroButton(label: String, accent: Bool) -> some View {
        let ext = SeamMetrics.animeActionButtonExtent
        let radius: CGFloat = palette.isKawaii ? (ext * 0.42) : 5.5
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let fill: Color = accent
            ? (palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
            : (palette.isManga ? Color(hex: 0xFFFDF6) : Color.white)
        let fg: Color = accent
            ? (palette.isManga ? Color(hex: 0x111111) : Color.white)
            : palette.inkJiao
        let fontSize: CGFloat = label.count > 1 ? 10.5 : (label == "＋" || label == "×" ? 13.8 : 12.2)

        return Text(label)
            .font(.system(size: fontSize, weight: .black, design: .rounded))
            .foregroundStyle(fg)
            .frame(width: ext, height: ext)
            .background(
                ZStack {
                    if palette.isManga {
                        shape
                            .fill(Color(hex: 0x111111))
                            .offset(x: state.edge == .right ? -2.0 : 2.0, y: 2.0)
                    }
                    shape.fill(fill)
                }
            )
            .overlay(
                shape.strokeBorder(
                    palette.isManga ? Color(hex: 0x111111) : (accent ? Color.white : palette.sealRed.opacity(0.45)),
                    lineWidth: palette.isManga ? 1.9 : 2.0
                )
            )
            .shadow(
                color: palette.isManga ? .clear : palette.shadow.opacity(0.24),
                radius: 3.5,
                y: 1.5
            )
    }

    // MARK: - Shared Exact-Geometry Container for Single-Note Modes

    @ViewBuilder
    private func singleNoteStripContainer<ItemContent: View>(
        mode: SeamDisplayMode,
        @ViewBuilder itemContent: @escaping (ResolvedSlip, Bool) -> ItemContent
    ) -> some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let gap = SeamMetrics.itemGap(mode: mode)

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.footerTopGap) {
                VStack(alignment: isRight ? .trailing : .leading, spacing: gap) {
                    ForEach(resolvedSlips) { slip in
                        itemContent(slip, state.hoveredTabIndex == slip.index)
                    }
                }
                minimalFooterSeals(vertical: true)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.footerTopGap) {
                HStack(alignment: isTop ? .top : .bottom, spacing: gap) {
                    ForEach(resolvedSlips) { slip in
                        itemContent(slip, state.hoveredTabIndex == slip.index)
                    }
                }
                minimalFooterSeals(vertical: false)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func hoverOffset(isHovered: Bool, distance: CGFloat = 3.2) -> CGSize {
        guard isHovered else { return .zero }
        switch state.edge {
        case .right: return CGSize(width: -distance, height: 0)
        case .left: return CGSize(width: distance, height: 0)
        case .top: return CGSize(width: 0, height: distance)
        case .bottom: return CGSize(width: 0, height: -distance)
        }
    }

    // MARK: - 1. 枯笔墨锋 (Calligraphic Dry-Brush Feibai Ink Strokes)

    private func verticalFeibaiBrushStroke(
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        isHovered: Bool
    ) -> some View {
        let isRight = state.edge == .right
        let strokeColor = resolvedBrushInk(for: color, isOverdue: isOverdue)

        return Canvas { context, size in
            let h = size.height
            let cx: CGFloat = isRight ? (size.width - 5.2) : 5.2
            let feibaiX: CGFloat = isRight ? (size.width - 2.3) : 2.3
            let dotX: CGFloat = isRight ? (cx - 5.2) : (cx + 5.2)

            var brush = Path()
            brush.move(to: CGPoint(x: cx, y: 3.5))
            brush.addCurve(
                to: CGPoint(x: cx + (isRight ? 0.6 : -0.6), y: h * 0.46),
                control1: CGPoint(x: cx + 2.4, y: 6.0),
                control2: CGPoint(x: cx + 1.9, y: h * 0.25)
            )
            brush.addCurve(
                to: CGPoint(x: cx - (isRight ? 0.4 : -0.4), y: h - 3.0),
                control1: CGPoint(x: cx - 0.5, y: h * 0.68),
                control2: CGPoint(x: cx + 1.4, y: h * 0.86)
            )
            brush.addCurve(
                to: CGPoint(x: cx - (isRight ? 1.1 : -1.1), y: h * 0.44),
                control1: CGPoint(x: cx - 1.7, y: h * 0.84),
                control2: CGPoint(x: cx - 1.5, y: h * 0.64)
            )
            brush.addCurve(
                to: CGPoint(x: cx, y: 3.5),
                control1: CGPoint(x: cx - 0.8, y: h * 0.24),
                control2: CGPoint(x: cx - 2.1, y: 6.2)
            )
            brush.closeSubpath()

            let haloColor = palette.isDark ? Color.black.opacity(0.45) : Color.white.opacity(0.65)
            context.stroke(brush, with: .color(haloColor), lineWidth: 0.9)
            context.fill(brush, with: .color(strokeColor.opacity(isHovered ? 1.0 : 0.84)))

            var feibai = Path()
            feibai.move(to: CGPoint(x: feibaiX, y: 9.5))
            feibai.addLine(to: CGPoint(x: feibaiX, y: h - 9.5))
            context.stroke(
                feibai,
                with: .color(strokeColor.opacity(isHovered ? 0.58 : 0.36)),
                style: StrokeStyle(lineWidth: 0.95, lineCap: .round, dash: [7, 3.2, 4.5, 3])
            )

            if isOverdue || isPinned {
                let r: CGFloat = isOverdue ? 2.2 : 1.7
                let dotRect = CGRect(x: dotX - r, y: 6.2, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dotRect), with: .color(palette.sealRed))
            }
        }
        .frame(width: 15, height: SeamMetrics.microTabHeight)
        .offset(hoverOffset(isHovered: isHovered, distance: 2.8))
        .opacity(isHovered ? 1.0 : 0.80)
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalFeibaiBrushStroke(
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        isHovered: Bool
    ) -> some View {
        let isTop = state.edge == .top
        let strokeColor = resolvedBrushInk(for: color, isOverdue: isOverdue)

        return Canvas { context, size in
            let w = size.width
            let cy: CGFloat = isTop ? 5.2 : (size.height - 5.2)
            let feibaiY: CGFloat = isTop ? 2.3 : (size.height - 2.3)

            var brush = Path()
            brush.move(to: CGPoint(x: 3.5, y: cy))
            brush.addCurve(
                to: CGPoint(x: w - 3.0, y: cy),
                control1: CGPoint(x: w * 0.25, y: cy + 2.1),
                control2: CGPoint(x: w * 0.75, y: cy + 1.4)
            )
            brush.addCurve(
                to: CGPoint(x: 3.5, y: cy),
                control1: CGPoint(x: w * 0.72, y: cy - 1.5),
                control2: CGPoint(x: w * 0.22, y: cy - 2.0)
            )
            brush.closeSubpath()

            context.fill(brush, with: .color(strokeColor.opacity(isHovered ? 1.0 : 0.84)))

            var feibai = Path()
            feibai.move(to: CGPoint(x: 9.5, y: feibaiY))
            feibai.addLine(to: CGPoint(x: w - 9.5, y: feibaiY))
            context.stroke(
                feibai,
                with: .color(strokeColor.opacity(0.38)),
                style: StrokeStyle(lineWidth: 0.9, lineCap: .round, dash: [7, 3.2, 4.5, 3])
            )

            if isOverdue || isPinned {
                let dotY: CGFloat = isTop ? (cy + 4.8) : (cy - 4.8)
                let dotRect = CGRect(x: 6.5, y: dotY - 2.0, width: 4.0, height: 4.0)
                context.fill(Path(ellipseIn: dotRect), with: .color(palette.sealRed))
            }
        }
        .frame(width: SeamMetrics.microHorizontalWidth, height: 15)
        .offset(hoverOffset(isHovered: isHovered, distance: 2.5))
        .opacity(isHovered ? 1.0 : 0.80)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 2. 疏枝点梅 (Continuous Gnarled Ink Branch + 5-Petal Plum Blossoms + Unframed Glyph)

    @ViewBuilder
    private var plumBranchStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let gap = SeamMetrics.itemGap(mode: .plumBranch)
        let ext = SeamMetrics.itemExtent(mode: .plumBranch, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.panelThickness(mode: .plumBranch)

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: SeamMetrics.footerTopGap) {
                ZStack {
                    continuousPlumTrunk(vertical: true)
                    VStack(spacing: gap) {
                        ForEach(resolvedSlips) { slip in
                            verticalPlumNode(slip: slip, isHovered: state.hoveredTabIndex == slip.index)
                                .frame(width: thickness, height: ext)
                        }
                    }
                }
                minimalFooterSeals(vertical: true)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: SeamMetrics.footerTopGap) {
                ZStack {
                    continuousPlumTrunk(vertical: false)
                    HStack(spacing: gap) {
                        ForEach(resolvedSlips) { slip in
                            horizontalPlumNode(slip: slip, isHovered: state.hoveredTabIndex == slip.index)
                                .frame(width: ext, height: thickness)
                        }
                    }
                }
                minimalFooterSeals(vertical: false)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func continuousPlumTrunk(vertical: Bool) -> some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let bark = palette.isDark ? Color(hex: 0x94A2A7) : Color(hex: 0x2B3337)
        let halo = palette.isDark ? Color.black.opacity(0.55) : Color.white.opacity(0.75)

        return Canvas { context, size in
            var trunk = Path()
            if vertical {
                let bx: CGFloat = isRight ? (size.width - 2.6) : 2.6
                let dir: CGFloat = isRight ? -1 : 1
                let h = size.height
                trunk.move(to: CGPoint(x: bx - dir * 1.2, y: 2))
                let steps = max(2, Int(round(h / 24)))
                let seg = (h - 4) / CGFloat(steps)
                for s in 0..<steps {
                    let y0 = 2 + CGFloat(s) * seg
                    let y1 = y0 + seg
                    let sway: CGFloat = (s.isMultiple(of: 2) ? 3.2 : 1.0)
                    trunk.addQuadCurve(
                        to: CGPoint(x: bx + dir * (s.isMultiple(of: 2) ? 2.2 : 0.8), y: y1),
                        control: CGPoint(x: bx + dir * sway, y: (y0 + y1) * 0.5)
                    )
                }
            } else {
                let by: CGFloat = isTop ? 2.6 : (size.height - 2.6)
                let dir: CGFloat = isTop ? 1 : -1
                let w = size.width
                trunk.move(to: CGPoint(x: 2, y: by - dir * 1.2))
                let steps = max(2, Int(round(w / 24)))
                let seg = (w - 4) / CGFloat(steps)
                for s in 0..<steps {
                    let x0 = 2 + CGFloat(s) * seg
                    let x1 = x0 + seg
                    let sway: CGFloat = (s.isMultiple(of: 2) ? 3.2 : 1.0)
                    trunk.addQuadCurve(
                        to: CGPoint(x: x1, y: by + dir * (s.isMultiple(of: 2) ? 2.2 : 0.8)),
                        control: CGPoint(x: (x0 + x1) * 0.5, y: by + dir * sway)
                    )
                }
            }
            context.stroke(trunk, with: .color(halo), style: StrokeStyle(lineWidth: 2.9, lineCap: .round))
            context.stroke(trunk, with: .color(bark), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
        }
        .allowsHitTesting(false)
    }

    private func verticalPlumNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let isRight = state.edge == .right
        let bark = palette.isDark ? Color(hex: 0x94A2A7) : Color(hex: 0x2B3337)
        let isCinnabar = slip.isOverdue || slip.isPinned
        let blossomColor = isCinnabar ? palette.sealRed : resolvedBrushInk(for: slip.color, isOverdue: false)
        let haloShadow = palette.isDark ? Color.black.opacity(0.92) : Color.white.opacity(0.96)

        return ZStack {
            Canvas { context, size in
                let bx: CGFloat = isRight ? (size.width - 4.2) : 4.2
                let dir: CGFloat = isRight ? -1 : 1
                let flowerX = bx + dir * (slip.index.isMultiple(of: 2) ? 9.6 : 11.8)
                let flowerY = size.height * 0.5

                var twig = Path()
                twig.move(to: CGPoint(x: bx, y: slip.index.isMultiple(of: 2) ? flowerY + 7 : flowerY - 7))
                twig.addQuadCurve(
                    to: CGPoint(x: flowerX, y: flowerY),
                    control: CGPoint(x: bx + dir * 5.0, y: flowerY)
                )
                context.stroke(twig, with: .color(bark), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                drawPlumBlossom(in: &context, center: CGPoint(x: flowerX, y: flowerY), color: blossomColor, isCinnabar: isCinnabar, scale: isHovered ? 1.12 : 1.0)
            }

            Text(slip.glyph)
                .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .bold))
                .foregroundStyle(slip.isOverdue ? palette.sealRed : palette.inkJiao)
                .shadow(color: haloShadow, radius: 2.2, x: 0, y: 0.5)
                .shadow(color: haloShadow, radius: 1.0, x: 0, y: 0)
                .offset(x: isRight ? -8.5 : 8.5)
        }
        .offset(hoverOffset(isHovered: isHovered, distance: 3.0))
        .opacity(isHovered ? 1.0 : 0.85)
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalPlumNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let isTop = state.edge == .top
        let bark = palette.isDark ? Color(hex: 0x94A2A7) : Color(hex: 0x2B3337)
        let isCinnabar = slip.isOverdue || slip.isPinned
        let blossomColor = isCinnabar ? palette.sealRed : resolvedBrushInk(for: slip.color, isOverdue: false)
        let haloShadow = palette.isDark ? Color.black.opacity(0.92) : Color.white.opacity(0.96)

        return ZStack {
            Canvas { context, size in
                let by: CGFloat = isTop ? 4.2 : (size.height - 4.2)
                let dir: CGFloat = isTop ? 1 : -1
                let flowerX = size.width * 0.5
                let flowerY = by + dir * 10.2

                var twig = Path()
                twig.move(to: CGPoint(x: flowerX - 7, y: by))
                twig.addQuadCurve(
                    to: CGPoint(x: flowerX, y: flowerY),
                    control: CGPoint(x: flowerX, y: by + dir * 4.8)
                )
                context.stroke(twig, with: .color(bark), style: StrokeStyle(lineWidth: 1.3, lineCap: .round))
                drawPlumBlossom(in: &context, center: CGPoint(x: flowerX, y: flowerY), color: blossomColor, isCinnabar: isCinnabar, scale: isHovered ? 1.12 : 1.0)
            }

            Text(slip.glyph)
                .font(FuJianTypography.titleFont(11.4, mode: fontMode, weight: .bold))
                .foregroundStyle(slip.isOverdue ? palette.sealRed : palette.inkJiao)
                .shadow(color: haloShadow, radius: 2.2, x: 0, y: 0.5)
                .offset(y: isTop ? 8.5 : -8.5)
        }
        .offset(hoverOffset(isHovered: isHovered, distance: 2.8))
        .opacity(isHovered ? 1.0 : 0.85)
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func drawPlumBlossom(
        in context: inout GraphicsContext,
        center: CGPoint,
        color: Color,
        isCinnabar: Bool,
        scale: CGFloat
    ) {
        let orbit: CGFloat = 3.85 * scale
        let petalR: CGFloat = 2.65 * scale
        for idx in 0..<5 {
            let rad = (-90.0 + Double(idx) * 72.0) * .pi / 180.0
            let px = center.x + CGFloat(cos(rad)) * orbit
            let py = center.y + CGFloat(sin(rad)) * orbit
            let rect = CGRect(x: px - petalR, y: py - petalR, width: petalR * 2, height: petalR * 2)
            context.fill(Path(ellipseIn: rect), with: .color(color.opacity(isCinnabar ? 0.94 : 0.84)))
        }
        let coreR: CGFloat = 1.65 * scale
        let dotR: CGFloat = 0.8 * scale
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - coreR, y: center.y - coreR, width: coreR * 2, height: coreR * 2)),
            with: .color(palette.seamBg)
        )
        context.fill(
            Path(ellipseIn: CGRect(x: center.x - dotR, y: center.y - dotR, width: dotR * 2, height: dotR * 2)),
            with: .color(isCinnabar ? Color(hex: 0xFAF3E6) : palette.inkJiao)
        )
    }

    // MARK: - 3. 古画骑缝 (Palace Museum Scroll-Margin Collector Seals)

    private func collectorSealNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let isSolidYin = slip.isOverdue || slip.isPinned
        let isOval = !isSolidYin && (slip.index % 3 == 2)
        let strokeTone: Color = {
            if slip.isOverdue || slip.isPinned || slip.index % 3 == 0 {
                return palette.sealRed
            }
            return resolvedBrushInk(for: slip.color, isOverdue: false)
        }()
        let ext = SeamMetrics.itemExtent(mode: .collectorSeals, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.panelThickness(mode: .collectorSeals)

        return ZStack {
            Canvas { context, size in
                let cx = size.width * 0.5
                let cy = size.height * 0.5
                if isSolidYin {
                    // 白文满朱砂印（金石切角残意 + 宣白刻字）
                    let w: CGFloat = 19.0
                    let h: CGFloat = 19.5
                    let x0 = cx - w * 0.5
                    let y0 = cy - h * 0.5
                    var block = Path()
                    block.move(to: CGPoint(x: x0 + 1.8, y: y0))
                    block.addLine(to: CGPoint(x: x0 + w - 1.6, y: y0))
                    block.addLine(to: CGPoint(x: x0 + w, y: y0 + 1.8))
                    block.addLine(to: CGPoint(x: x0 + w, y: y0 + h - 1.4))
                    block.addLine(to: CGPoint(x: x0 + w - 2.0, y: y0 + h))
                    block.addLine(to: CGPoint(x: x0 + 1.4, y: y0 + h))
                    block.addLine(to: CGPoint(x: x0, y: y0 + h - 1.8))
                    block.addLine(to: CGPoint(x: x0, y: y0 + 1.6))
                    block.closeSubpath()
                    context.fill(block, with: .color(palette.sealRed))
                } else if isOval {
                    // 随形鹅蛋引首印
                    let rect = CGRect(x: cx - 8.5, y: cy - 11.5, width: 17.0, height: 23.0)
                    let capsule = Path(roundedRect: rect, cornerSize: CGSize(width: 8.5, height: 8.5))
                    context.fill(capsule, with: .color(palette.seamBg.opacity(0.94)))
                    context.stroke(
                        capsule,
                        with: .color(strokeTone),
                        style: StrokeStyle(lineWidth: 1.25, lineCap: .round, dash: [18, 2.4, 22, 2.0])
                    )
                } else {
                    // 朱文阳刻断边方印
                    let rect = CGRect(x: cx - 9.2, y: cy - 9.8, width: 18.4, height: 19.6)
                    let bg = Path(roundedRect: rect, cornerSize: CGSize(width: 1.8, height: 1.8))
                    context.fill(bg, with: .color(palette.seamBg.opacity(0.94)))
                    context.stroke(
                        bg,
                        with: .color(strokeTone),
                        style: StrokeStyle(lineWidth: 1.28, lineCap: .round, dash: [24, 2.8, 19, 2.4])
                    )
                }
            }

            Text(slip.glyph)
                .font(FuJianTypography.sealFont(11.2))
                .foregroundStyle(isSolidYin ? Color(hex: 0xFAF6EC) : strokeTone)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .offset(hoverOffset(isHovered: isHovered, distance: 3.0))
        .opacity(isHovered ? 1.0 : 0.86)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 4. 水晕墨章 (Wet-on-Wet Xuan Paper Ink Diffusion Drop + Satellite Spatter)

    private func inkHaloNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let isUrgent = slip.isOverdue || slip.isPinned
        let inkTone = isUrgent ? palette.sealRed : resolvedBrushInk(for: slip.color, isOverdue: false)
        let ext = SeamMetrics.itemExtent(mode: .inkHalo, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.panelThickness(mode: .inkHalo)

        return ZStack {
            Canvas { context, size in
                let cx = size.width * 0.5
                let cy = size.height * 0.5

                // Organic asymmetric wet-on-wet outer ink bleed
                var bleed = Path()
                bleed.move(to: CGPoint(x: cx + 0.5, y: cy - 12.2))
                bleed.addCurve(
                    to: CGPoint(x: cx + 12.0, y: cy + 0.4),
                    control1: CGPoint(x: cx + 7.8, y: cy - 12.6),
                    control2: CGPoint(x: cx + 12.5, y: cy - 6.8)
                )
                bleed.addCurve(
                    to: CGPoint(x: cx - 0.8, y: cy + 12.0),
                    control1: CGPoint(x: cx + 11.4, y: cy + 7.6),
                    control2: CGPoint(x: cx + 6.4, y: cy + 12.4)
                )
                bleed.addCurve(
                    to: CGPoint(x: cx - 11.8, y: cy - 0.8),
                    control1: CGPoint(x: cx - 7.8, y: cy + 11.5),
                    control2: CGPoint(x: cx - 12.4, y: cy + 6.2)
                )
                bleed.addCurve(
                    to: CGPoint(x: cx + 0.5, y: cy - 12.2),
                    control1: CGPoint(x: cx - 11.0, y: cy - 7.6),
                    control2: CGPoint(x: cx - 6.2, y: cy - 11.8)
                )
                bleed.closeSubpath()
                context.fill(bleed, with: .color(inkTone.opacity(palette.isDark ? 0.32 : 0.23)))

                // Inner concentrated broken-ink water rim
                let coreRect = CGRect(x: cx - 9.3, y: cy - 9.3, width: 18.6, height: 18.6)
                let core = Path(ellipseIn: coreRect)
                context.fill(core, with: .color(palette.seamBg.opacity(0.92)))
                context.stroke(
                    core,
                    with: .color(inkTone.opacity(0.68)),
                    style: StrokeStyle(lineWidth: 1.12, lineCap: .round, dash: [19, 2.6, 14, 2.2])
                )

                // Natural satellite ink spatter micro-dot (飞墨微点)
                let spatterX = slip.index.isMultiple(of: 2) ? (cx - 10.6) : (cx + 10.4)
                let spatterY = slip.index.isMultiple(of: 2) ? (cy - 9.4) : (cy + 9.6)
                let spatter = CGRect(x: spatterX - 1.35, y: spatterY - 1.35, width: 2.7, height: 2.7)
                context.fill(Path(ellipseIn: spatter), with: .color(inkTone.opacity(0.72)))
            }

            Text(slip.glyph)
                .font(FuJianTypography.titleFont(11.4, mode: fontMode, weight: .bold))
                .foregroundStyle(isUrgent ? palette.sealRed : palette.inkJiao)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .offset(hoverOffset(isHovered: isHovered, distance: 3.0))
        .opacity(isHovered ? 1.0 : 0.86)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 5. 野渡扁舟 (Upright Miniature Song Ink Skiff + Canopy + Bow Lantern)

    private func riverSkiffNode(slip: ResolvedSlip, isHovered: Bool) -> some View {
        let isUrgent = slip.isOverdue || slip.isPinned
        let canopyColor = isUrgent ? palette.sealRed : resolvedBrushInk(for: slip.color, isOverdue: false)
        let hullColor = palette.isDark ? Color(hex: 0xCDD6DA) : Color(hex: 0x242C30)
        let haloShadow = palette.isDark ? Color.black.opacity(0.92) : Color.white.opacity(0.96)
        let ext = SeamMetrics.itemExtent(mode: .riverSkiff, isVertical: state.edge.isVertical)
        let thickness = SeamMetrics.panelThickness(mode: .riverSkiff)

        return ZStack {
            Canvas { context, size in
                let cx = size.width * 0.5
                let boatY = size.height * 0.67

                // Woven arched canopy (乌篷微拱)
                var canopy = Path()
                canopy.move(to: CGPoint(x: cx - 6.0, y: boatY + 0.6))
                canopy.addQuadCurve(
                    to: CGPoint(x: cx + 6.0, y: boatY + 0.6),
                    control: CGPoint(x: cx, y: boatY - 6.4)
                )
                context.fill(canopy, with: .color(canopyColor.opacity(0.35)))
                context.stroke(canopy, with: .color(canopyColor), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))

                // Sweeping one-stroke upturned skiff hull (一笔扁舟)
                var hull = Path()
                hull.move(to: CGPoint(x: cx - 13.0, y: boatY - 0.6))
                hull.addQuadCurve(
                    to: CGPoint(x: cx + 13.0, y: boatY - 1.5),
                    control: CGPoint(x: cx, y: boatY + 6.4)
                )
                hull.addQuadCurve(
                    to: CGPoint(x: cx - 13.0, y: boatY - 0.6),
                    control: CGPoint(x: cx, y: boatY + 4.2)
                )
                hull.closeSubpath()
                context.fill(hull, with: .color(hullColor))

                // Overdue/pinned Cinnabar bow lantern pointing inward (船头一点朱砂渔火)
                if isUrgent {
                    let bowX: CGFloat = (state.edge == .left) ? (cx + 11.2) : (cx - 11.2)
                    let lantern = CGRect(x: bowX - 1.85, y: boatY - 4.4, width: 3.7, height: 3.7)
                    context.fill(Path(ellipseIn: lantern), with: .color(palette.sealRed))
                }

                // Whisper-faint water ripple
                var ripple = Path()
                ripple.move(to: CGPoint(x: cx - 9.5, y: boatY + 7.2))
                ripple.addQuadCurve(
                    to: CGPoint(x: cx + 9.0, y: boatY + 7.0),
                    control: CGPoint(x: cx, y: boatY + 8.6)
                )
                context.stroke(ripple, with: .color(canopyColor.opacity(0.45)), style: StrokeStyle(lineWidth: 0.85, lineCap: .round))
            }

            Text(slip.glyph)
                .font(FuJianTypography.titleFont(11.4, mode: fontMode, weight: .bold))
                .foregroundStyle(slip.isOverdue ? palette.sealRed : palette.inkJiao)
                .shadow(color: haloShadow, radius: 2.2, x: 0, y: 0.5)
                .shadow(color: haloShadow, radius: 1.0, x: 0, y: 0)
                .offset(y: -8.5)
        }
        .frame(
            width: state.edge.isVertical ? thickness : ext,
            height: state.edge.isVertical ? ext : thickness
        )
        .offset(hoverOffset(isHovered: isHovered, distance: 3.2))
        .opacity(isHovered ? 1.0 : 0.85)
        .animation(Theme.quickSpring, value: isHovered)
    }

    // MARK: - 6. 分类卷章 (Grouped Category Seal Tiles)

    @ViewBuilder
    private var categoryBadgesStrip: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        let shape = RoundedRectangle(cornerRadius: 3.5, style: .continuous)

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: 6) {
                VStack(alignment: isRight ? .trailing : .leading, spacing: 4) {
                    if state.badges.isEmpty {
                        categorySealTile(text: "浮", color: .yuanshan, hasOverdue: false, shape: shape)
                    } else {
                        ForEach(state.badges) { b in
                            categorySealTile(text: b.sealCharacter, color: b.color, hasOverdue: b.hasOverdue, shape: shape)
                        }
                    }
                }
                microHollowSeal(label: "＋", isCinnabar: true)
                    .padding(isRight ? .trailing : .leading, 2)
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: 6) {
                HStack(alignment: isTop ? .top : .bottom, spacing: 4) {
                    if state.badges.isEmpty {
                        categorySealTile(text: "浮", color: .yuanshan, hasOverdue: false, shape: shape)
                    } else {
                        ForEach(state.badges) { b in
                            categorySealTile(text: b.sealCharacter, color: b.color, hasOverdue: b.hasOverdue, shape: shape)
                        }
                    }
                }
                microHollowSeal(label: "＋", isCinnabar: true)
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private func categorySealTile(text: String, color: NoteColor, hasOverdue: Bool, shape: RoundedRectangle) -> some View {
        let wash = palette.cardStyle(for: color)
        return Text(text)
            .font(FuJianTypography.sealFont(10.8))
            .foregroundStyle(hasOverdue ? palette.sealRed : palette.inkJiao)
            .frame(width: 21, height: 26)
            .background(wash.tabFill)
            .clipShape(shape)
            .overlay(shape.strokeBorder(hasOverdue ? palette.sealRed : wash.border, lineWidth: 0.85))
    }

    // MARK: - Minimalist Hollow Carved Footer Micro-Seals (卷 / ＋, 15x15pt)

    @ViewBuilder
    private func minimalFooterSeals(vertical: Bool) -> some View {
        let isRight = state.edge == .right
        if vertical {
            VStack(spacing: SeamMetrics.sealButtonGap) {
                if state.overflowCount > 0 {
                    microHollowSeal(label: "+\(state.overflowCount)", isCinnabar: false)
                }
                microHollowSeal(label: state.isBoardOpen ? "收" : "卷", isCinnabar: state.isBoardOpen)
                microHollowSeal(label: "＋", isCinnabar: true)
            }
            .padding(isRight ? .trailing : .leading, 1.5)
            .opacity(state.isHovered || state.isBoardOpen ? 0.98 : 0.58)
            .animation(Theme.quickSpring, value: state.isHovered)
        } else {
            HStack(spacing: SeamMetrics.sealButtonGap) {
                if state.overflowCount > 0 {
                    microHollowSeal(label: "+\(state.overflowCount)", isCinnabar: false)
                }
                microHollowSeal(label: state.isBoardOpen ? "收" : "卷", isCinnabar: state.isBoardOpen)
                microHollowSeal(label: "＋", isCinnabar: true)
            }
            .opacity(state.isHovered || state.isBoardOpen ? 0.98 : 0.58)
            .animation(Theme.quickSpring, value: state.isHovered)
        }
    }

    private func microHollowSeal(label: String, isCinnabar: Bool) -> some View {
        let stroke = isCinnabar ? palette.sealRed : palette.inkDan
        let shape = RoundedRectangle(cornerRadius: 2.4, style: .continuous)
        return Text(label)
            .font(FuJianTypography.sealFont(label.count > 1 ? 8.2 : 9.6))
            .foregroundStyle(isCinnabar ? palette.sealRed : palette.inkNong)
            .frame(width: SeamMetrics.sealButtonExtent, height: SeamMetrics.sealButtonExtent)
            .background(palette.seamBg.opacity(0.75))
            .clipShape(shape)
            .overlay(shape.strokeBorder(stroke.opacity(0.85), lineWidth: 0.9))
    }

    private func resolvedBrushInk(for color: NoteColor, isOverdue: Bool) -> Color {
        if isOverdue { return palette.sealRed }
        let wash = palette.cardStyle(for: color)
        return wash.capsuleColor
    }
}
