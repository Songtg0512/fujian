import FuJianCore
import SwiftUI

/// Classical Song-dynasty octagonal chamfered Xuan book-slip (古籍切角八角牙签):
/// crisp 45-degree scholar chamfers on the inner corners, straight scroll-rod spine on the bezel edge.
struct ClassicalChamferedSlipShape: Shape {
    let edge: EdgeSide
    var chamfer: CGFloat = 5.5

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        let c = min(chamfer, min(w, h) * 0.28)

        switch edge {
        case .right:
            // Spine on right (x = w); 45° chamfers on top-left and bottom-left
            p.move(to: CGPoint(x: w, y: 0))
            p.addLine(to: CGPoint(x: c, y: 0))
            p.addLine(to: CGPoint(x: 0, y: c))
            p.addLine(to: CGPoint(x: 0, y: h - c))
            p.addLine(to: CGPoint(x: c, y: h))
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()

        case .left:
            // Spine on left (x = 0); 45° chamfers on top-right and bottom-right
            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: w - c, y: 0))
            p.addLine(to: CGPoint(x: w, y: c))
            p.addLine(to: CGPoint(x: w, y: h - c))
            p.addLine(to: CGPoint(x: w - c, y: h))
            p.addLine(to: CGPoint(x: 0, y: h))
            p.closeSubpath()

        case .top:
            // Spine on top (y = 0); chamfers on bottom-left and bottom-right
            p.move(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: 0, y: h - c))
            p.addLine(to: CGPoint(x: c, y: h))
            p.addLine(to: CGPoint(x: w - c, y: h))
            p.addLine(to: CGPoint(x: w, y: h - c))
            p.addLine(to: CGPoint(x: w, y: 0))
            p.closeSubpath()

        case .bottom:
            // Spine on bottom (y = h); chamfers on top-left and top-right
            p.move(to: CGPoint(x: 0, y: h))
            p.addLine(to: CGPoint(x: 0, y: c))
            p.addLine(to: CGPoint(x: c, y: 0))
            p.addLine(to: CGPoint(x: w - c, y: 0))
            p.addLine(to: CGPoint(x: w, y: c))
            p.addLine(to: CGPoint(x: w, y: h))
            p.closeSubpath()
        }
        return p
    }
}

/// FuJian's signature original edge-docked design:
/// - Idle: "远山立轴线" — an ink-wash undulating mountain ridge silhouette growing from the bezel,
///   where each note is a mineral-tinted peak, overdue notes glow with a Cinnabar sunrise dot,
///   and a tiny square Cinnabar corner seal 「浮」 anchors the base.
/// - Unfurled: "墨轴悬牙签" — an Ebony scroll rod along the bezel suspending chamfered Xuan-paper
///   scholar slips with Song-brocade mineral crowns, Wusilan inner hairlines, 4-char vertical calligraphy,
///   1-click hover 「完」 seal, dark inkstone 「卷」 seal, and Xiling white-cut Cinnabar 「题」 square seal.
struct SeamTitleSlipsView: View {
    @ObservedObject var state: SeamState

    private var palette: ShanshuiPalette { state.themePalette }
    private var fontMode: TypographyMode { state.typographyMode }

    var body: some View {
        switch state.displayMode {
        case .capsuleToTabs:
            if state.isExpandedOnEdge {
                scrollSuspendedSlipsView
            } else {
                shanshuiMountainRidgeView
            }
        case .bookmarkTabs:
            scrollSuspendedSlipsView
        case .inkBadges:
            if state.isExpandedOnEdge {
                expandedBadgesContent
            } else {
                retractedBadgesContent
            }
        }
    }

    // MARK: - 1. Original Idle State: 远山立轴 · 水墨山脊 + 押角「浮」字朱印

    @ViewBuilder
    private var shanshuiMountainRidgeView: some View {
        let isRight = state.edge == .right
        let isTop = state.edge == .top

        if state.edge.isVertical {
            VStack(alignment: isRight ? .trailing : .leading, spacing: 3) {
                verticalMountainCanvas
                cornerCinnabarSeal
                    .padding(isRight ? .trailing : .leading, 1)
            }
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(alignment: isTop ? .top : .bottom, spacing: 4) {
                horizontalMountainCanvas
                cornerCinnabarSeal
                    .padding(isTop ? .top : .bottom, 1)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    private var verticalMountainCanvas: some View {
        Canvas { context, size in
            guard size.width > 4, size.height > 12 else { return }
            let isRight = state.edge == .right
            let baseX: CGFloat = isRight ? size.width : 0
            let dir: CGFloat = isRight ? -1 : 1
            let peaks = state.peaks
            let count = max(3, min(12, peaks.count))
            let segH = size.height / CGFloat(count)

            // Continuous distant mist mountain backdrop along the bezel
            var mist = Path()
            mist.move(to: CGPoint(x: baseX, y: 0))
            for i in 0..<count {
                let y0 = CGFloat(i) * segH
                let ym = y0 + segH * 0.5
                let y1 = y0 + segH
                let crest: CGFloat = (i % 2 == 0) ? 8.5 : 6.2
                mist.addQuadCurve(
                    to: CGPoint(x: baseX + dir * 3.0, y: y1),
                    control: CGPoint(x: baseX + dir * crest, y: ym)
                )
            }
            mist.addLine(to: CGPoint(x: baseX, y: size.height))
            mist.closeSubpath()
            context.fill(mist, with: .color(palette.seamBg.opacity(0.88)))
            context.fill(mist, with: .color(palette.mountainInk.opacity(palette.isDark ? 0.25 : 0.14)))

            // Individual note peaks rendered as layered ink-wash mountains
            let displayPeaks: [EdgeMountainPeak] = peaks.isEmpty
                ? [
                    EdgeMountainPeak(id: UUID(), color: .yuanshan, isOverdue: false, isPinned: false),
                    EdgeMountainPeak(id: UUID(), color: .huaqing, isOverdue: false, isPinned: false),
                    EdgeMountainPeak(id: UUID(), color: .nongmo, isOverdue: false, isPinned: false)
                ]
                : Array(peaks.prefix(12))

            let n = displayPeaks.count
            let step = size.height / CGFloat(max(1, n))
            for (idx, peak) in displayPeaks.enumerated() {
                let centerY = (CGFloat(idx) + 0.5) * step
                let halfSpan = max(11, step * 0.68)
                let yStart = max(0, centerY - halfSpan)
                let yEnd = min(size.height, centerY + halfSpan)
                let heightAmp: CGFloat = peak.isOverdue ? 13.5 : (peak.isPinned ? 12.2 : (idx % 2 == 0 ? 10.8 : 9.0))
                let apexX = baseX + dir * heightAmp
                let apexY = centerY + (idx % 2 == 0 ? -1.5 : 1.5)

                var mPath = Path()
                mPath.move(to: CGPoint(x: baseX, y: yStart))
                mPath.addCurve(
                    to: CGPoint(x: apexX, y: apexY),
                    control1: CGPoint(x: baseX + dir * 2.5, y: yStart + halfSpan * 0.35),
                    control2: CGPoint(x: apexX, y: apexY - halfSpan * 0.28)
                )
                mPath.addCurve(
                    to: CGPoint(x: baseX, y: yEnd),
                    control1: CGPoint(x: apexX, y: apexY + halfSpan * 0.28),
                    control2: CGPoint(x: baseX + dir * 2.5, y: yEnd - halfSpan * 0.35)
                )
                mPath.closeSubpath()

                let pigment = peak.isOverdue
                    ? palette.sealRed
                    : palette.cardStyle(for: peak.color).capsuleColor

                context.fill(
                    mPath,
                    with: .linearGradient(
                        Gradient(colors: [
                            pigment.opacity(peaks.isEmpty ? 0.42 : 0.88),
                            pigment.opacity(peaks.isEmpty ? 0.10 : 0.24)
                        ]),
                        startPoint: CGPoint(x: apexX, y: apexY),
                        endPoint: CGPoint(x: baseX, y: apexY)
                    )
                )

                // Calligraphic ink contour stroke along the mountain ridge
                var ridgeStroke = Path()
                ridgeStroke.move(to: CGPoint(x: baseX + dir * 1.2, y: yStart + 1))
                ridgeStroke.addQuadCurve(
                    to: CGPoint(x: apexX, y: apexY),
                    control: CGPoint(x: apexX - dir * 1.5, y: (yStart + apexY) * 0.5)
                )
                ridgeStroke.addQuadCurve(
                    to: CGPoint(x: baseX + dir * 1.2, y: yEnd - 1),
                    control: CGPoint(x: apexX - dir * 1.5, y: (yEnd + apexY) * 0.5)
                )
                context.stroke(ridgeStroke, with: .color(pigment.opacity(peaks.isEmpty ? 0.45 : 0.95)), lineWidth: 1.05)

                // Cinnabar Sunrise Dot above overdue peak (日出朱砂点)
                if peak.isOverdue {
                    let sunCenter = CGPoint(x: apexX + dir * 1.2, y: apexY - 5)
                    let sunRect = CGRect(x: sunCenter.x - 2.3, y: sunCenter.y - 2.3, width: 4.6, height: 4.6)
                    context.fill(Path(ellipseIn: sunRect), with: .color(palette.sealRed))
                }
            }

            // Thin ink spine binding line right on the bezel
            var spine = Path()
            spine.move(to: CGPoint(x: baseX - dir * 0.75, y: 0))
            spine.addLine(to: CGPoint(x: baseX - dir * 0.75, y: size.height))
            context.stroke(spine, with: .color(palette.inkNong.opacity(0.65)), lineWidth: 1.5)
        }
        .frame(width: SeamMetrics.ridgePanelThickness)
        .frame(maxHeight: .infinity)
    }

    private var horizontalMountainCanvas: some View {
        Canvas { context, size in
            guard size.width > 12, size.height > 4 else { return }
            let isTop = state.edge == .top
            let baseY: CGFloat = isTop ? 0 : size.height
            let dir: CGFloat = isTop ? 1 : -1
            let displayPeaks: [EdgeMountainPeak] = state.peaks.isEmpty
                ? [
                    EdgeMountainPeak(id: UUID(), color: .yuanshan, isOverdue: false, isPinned: false),
                    EdgeMountainPeak(id: UUID(), color: .huaqing, isOverdue: false, isPinned: false),
                    EdgeMountainPeak(id: UUID(), color: .nongmo, isOverdue: false, isPinned: false)
                ]
                : Array(state.peaks.prefix(12))

            let n = displayPeaks.count
            let step = size.width / CGFloat(max(1, n))
            for (idx, peak) in displayPeaks.enumerated() {
                let centerX = (CGFloat(idx) + 0.5) * step
                let halfSpan = max(11, step * 0.68)
                let xStart = max(0, centerX - halfSpan)
                let xEnd = min(size.width, centerX + halfSpan)
                let amp: CGFloat = peak.isOverdue ? 13 : (idx % 2 == 0 ? 10.5 : 8.8)
                let apexY = baseY + dir * amp

                var mPath = Path()
                mPath.move(to: CGPoint(x: xStart, y: baseY))
                mPath.addQuadCurve(to: CGPoint(x: centerX, y: apexY), control: CGPoint(x: (xStart + centerX) * 0.5, y: apexY))
                mPath.addQuadCurve(to: CGPoint(x: xEnd, y: baseY), control: CGPoint(x: (xEnd + centerX) * 0.5, y: apexY))
                mPath.closeSubpath()

                let pigment = peak.isOverdue ? palette.sealRed : palette.cardStyle(for: peak.color).capsuleColor
                context.fill(mPath, with: .color(pigment.opacity(0.80)))
            }
        }
        .frame(height: SeamMetrics.ridgePanelThickness)
        .frame(maxWidth: .infinity)
    }

    /// Tiny 13x13 Cinnabar corner seal 「浮」 anchoring the mountain ridge.
    private var cornerCinnabarSeal: some View {
        Text("浮")
            .font(FuJianTypography.sealFont(8.5))
            .foregroundStyle(Color(hex: 0xF7F6F1))
            .frame(width: 13.5, height: 13.5)
            .background(
                RoundedRectangle(cornerRadius: 1.8, style: .continuous)
                    .fill(palette.sealRed)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                    .strokeBorder(Color(hex: 0xF7F6F1, opacity: 0.45), lineWidth: 0.5)
                    .padding(1)
            )
    }

    // MARK: - 2. Original Unfurled State: 墨轴悬牙签（宋锦天头 + 乌丝栏八角宣笺 + 西泠「题」印）

    @ViewBuilder
    private var scrollSuspendedSlipsView: some View {
        if state.edge.isVertical {
            let isRight = state.edge == .right
            let edgeAlign: HorizontalAlignment = isRight ? .trailing : .leading
            let frameAlign: Alignment = isRight ? .trailing : .leading

            ZStack(alignment: frameAlign) {
                // Continuous Ebony Scroll Rod along the physical bezel (乌木画轴杆)
                Rectangle()
                    .fill(palette.pillActiveBg.opacity(0.85))
                    .frame(width: SeamMetrics.scrollRodThickness)
                    .padding(.vertical, 2)

                VStack(alignment: edgeAlign, spacing: SeamMetrics.sealGap) {
                    VStack(alignment: edgeAlign, spacing: SeamMetrics.slipGap) {
                        if state.slips.isEmpty {
                            verticalScholarSlip(
                                sealChar: "浮",
                                glyphs: ["研", "墨", "题", "笺"],
                                hasEllipsis: false,
                                color: .yuanshan,
                                isOverdue: false,
                                isPinned: false,
                                isHovered: state.hoveredTabIndex == 0
                            )
                        } else {
                            ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                                verticalScholarSlip(
                                    sealChar: item.sealCharacter,
                                    glyphs: item.verticalGlyphs,
                                    hasEllipsis: item.hasEllipsis,
                                    color: item.color,
                                    isOverdue: item.isOverdue,
                                    isPinned: item.isPinned,
                                    isHovered: state.hoveredTabIndex == index
                                )
                            }
                        }
                    }

                    if state.overflowCount > 0 {
                        overflowScholarSlip(count: state.overflowCount, vertical: true)
                    }

                    // Inkstone square seal: 「卷」 / 「收」
                    inkstoneBoardSeal(vertical: true)

                    // Signature Xiling White-Cut Cinnabar Square Seal: 「题」 (replaces generic circle '+')
                    xilingComposeSeal
                }
                .padding(.vertical, SeamMetrics.outerPad)
                .padding(isRight ? .trailing : .leading, SeamMetrics.scrollRodThickness)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlign)
        } else {
            let isTop = state.edge == .top
            let vAlign: VerticalAlignment = isTop ? .top : .bottom
            let frameAlign: Alignment = isTop ? .top : .bottom

            ZStack(alignment: frameAlign) {
                Rectangle()
                    .fill(palette.pillActiveBg.opacity(0.85))
                    .frame(height: SeamMetrics.scrollRodThickness)
                    .padding(.horizontal, 2)

                HStack(alignment: vAlign, spacing: SeamMetrics.sealGap) {
                    HStack(alignment: vAlign, spacing: SeamMetrics.slipGap) {
                        if state.slips.isEmpty {
                            horizontalScholarSlip(
                                sealChar: "浮",
                                label: "研墨题笺",
                                color: .yuanshan,
                                isOverdue: false,
                                isHovered: state.hoveredTabIndex == 0
                            )
                        } else {
                            ForEach(Array(state.slips.enumerated()), id: \.element.id) { index, item in
                                let text = item.verticalGlyphs.joined() + (item.hasEllipsis ? "…" : "")
                                horizontalScholarSlip(
                                    sealChar: item.sealCharacter,
                                    label: text,
                                    color: item.color,
                                    isOverdue: item.isOverdue,
                                    isHovered: state.hoveredTabIndex == index
                                )
                            }
                        }
                    }

                    if state.overflowCount > 0 {
                        overflowScholarSlip(count: state.overflowCount, vertical: false)
                    }

                    inkstoneBoardSeal(vertical: false)
                    xilingComposeSeal
                }
                .padding(.horizontal, SeamMetrics.outerPad)
                .padding(isTop ? .top : .bottom, SeamMetrics.scrollRodThickness)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: frameAlign)
        }
    }

    private func verticalScholarSlip(
        sealChar: String,
        glyphs: [String],
        hasEllipsis: Bool,
        color: NoteColor,
        isOverdue: Bool,
        isPinned: Bool,
        isHovered: Bool
    ) -> some View {
        let wash = palette.cardStyle(for: color)
        let slipShape = ClassicalChamferedSlipShape(edge: state.edge, chamfer: 5.5)
        let width = SeamMetrics.slipRestingWidth + (isHovered ? SeamMetrics.slipHoverOutset : 0)
        let crownColor = isOverdue ? palette.sealRed : wash.capsuleColor
        let borderColor = isOverdue
            ? palette.sealRed.opacity(0.78)
            : (isHovered ? wash.capsuleColor.opacity(0.90) : palette.boardBorder)

        return ZStack(alignment: .top) {
            // Raw Xuan paper base
            wash.background

            // Subtle diagonal Shanshui mountain wash at bottom of slip
            LinearGradient(
                colors: [.clear, wash.tabFill.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )

            // Inner Wusilan (乌丝栏) double-hairline book frame
            ClassicalChamferedSlipShape(edge: state.edge, chamfer: 4.2)
                .stroke(palette.wusilanLine, lineWidth: 0.65)
                .padding(2.6)

            VStack(spacing: 0) {
                // Song-Brocade Mineral Crown (宋锦设色天头 + 卷宗微雕字印)
                ZStack {
                    crownColor.opacity(palette.isDark ? 0.36 : 0.20)
                    HStack(spacing: 2) {
                        if isOverdue {
                            Circle()
                                .fill(palette.sealRed)
                                .frame(width: 4.5, height: 4.5)
                        }
                        Text(sealChar)
                            .font(FuJianTypography.sealFont(9.5))
                            .foregroundStyle(isOverdue ? palette.sealRed : crownColor)
                    }
                }
                .frame(height: 15.5)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(crownColor.opacity(0.45))
                        .frame(height: 0.8)
                }

                Spacer(minLength: 2)

                // Vertical 4-char calligraphy copy
                VStack(spacing: 1.5) {
                    ForEach(Array(glyphs.enumerated()), id: \.offset) { _, ch in
                        Text(ch)
                            .font(FuJianTypography.titleFont(11.6, mode: fontMode, weight: .semibold))
                            .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(height: 13.5)
                    }
                    if hasEllipsis && !isHovered {
                        Text("⋮")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(palette.inkDan)
                            .frame(height: 7)
                    }
                }

                Spacer(minLength: 2)

                // Hover reveals 1-click Cinnabar 「完」 completion mini-seal right on the slip!
                if isHovered && !state.slips.isEmpty {
                    Text("完")
                        .font(FuJianTypography.sealFont(9))
                        .foregroundStyle(palette.sealRed)
                        .frame(width: 18, height: 14)
                        .background(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(palette.sealRedWash)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .strokeBorder(palette.sealRed.opacity(0.75), lineWidth: 0.9)
                        )
                        .padding(.bottom, 3.5)
                } else if isPinned {
                    Rectangle()
                        .fill(crownColor.opacity(0.65))
                        .frame(width: 10, height: 1.5)
                        .padding(.bottom, 4)
                }
            }
        }
        .frame(width: width, height: SeamMetrics.slipHeight)
        .clipShape(slipShape)
        .overlay(slipShape.stroke(borderColor, lineWidth: isHovered ? 1.15 : 0.9))
        .shadow(
            color: palette.shadow.opacity(isHovered ? 0.22 : 0.11),
            radius: isHovered ? 5 : 2.5,
            y: 1.5
        )
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func horizontalScholarSlip(
        sealChar: String,
        label: String,
        color: NoteColor,
        isOverdue: Bool,
        isHovered: Bool
    ) -> some View {
        let wash = palette.cardStyle(for: color)
        let slipShape = ClassicalChamferedSlipShape(edge: state.edge, chamfer: 5)
        let crownColor = isOverdue ? palette.sealRed : wash.capsuleColor
        let height = SeamMetrics.horizontalSlipHeight + (isHovered ? 4 : 0)

        return HStack(spacing: 0) {
            ZStack {
                crownColor.opacity(palette.isDark ? 0.36 : 0.20)
                Text(sealChar)
                    .font(FuJianTypography.sealFont(9.5))
                    .foregroundStyle(isOverdue ? palette.sealRed : crownColor)
            }
            .frame(width: 17)
            .overlay(alignment: .trailing) {
                Rectangle().fill(crownColor.opacity(0.42)).frame(width: 0.8)
            }

            Text(label)
                .font(FuJianTypography.titleFont(11.2, mode: fontMode, weight: .semibold))
                .foregroundStyle(isOverdue ? palette.sealRed : palette.inkJiao)
                .lineLimit(1)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
        }
        .frame(width: SeamMetrics.horizontalSlipWidth, height: height)
        .background(wash.background)
        .clipShape(slipShape)
        .overlay(slipShape.stroke(isOverdue ? palette.sealRed.opacity(0.75) : palette.boardBorder, lineWidth: 0.9))
        .shadow(color: palette.shadow.opacity(0.13), radius: 2.5, y: 1)
        .animation(Theme.quickSpring, value: isHovered)
    }

    private func overflowScholarSlip(count: Int, vertical: Bool) -> some View {
        let shape = ClassicalChamferedSlipShape(edge: state.edge, chamfer: 4)
        return Text("余\(count)")
            .font(FuJianTypography.titleFont(10, mode: fontMode, weight: .semibold))
            .foregroundStyle(palette.inkDan)
            .frame(
                width: vertical ? SeamMetrics.slipRestingWidth - 3 : 32,
                height: vertical ? SeamMetrics.overflowSealExtent : 26
            )
            .background(palette.seamBg)
            .clipShape(shape)
            .overlay(shape.stroke(palette.boardBorder, lineWidth: 0.85))
    }

    /// Dark inkstone square seal 「卷」 (open full categorized Shanshui board) / 「收」 (collapse).
    private func inkstoneBoardSeal(vertical: Bool) -> some View {
        let shape = ClassicalChamferedSlipShape(edge: state.edge, chamfer: 4)
        return Text(state.isBoardOpen ? "收" : "卷")
            .font(FuJianTypography.sealFont(12))
            .foregroundStyle(state.isBoardOpen ? palette.sealRed : palette.pillActiveText)
            .frame(
                width: vertical ? SeamMetrics.slipRestingWidth - 2 : 28,
                height: vertical ? SeamMetrics.boardSealExtent : 28
            )
            .background(state.isBoardOpen ? palette.seamBg : palette.pillActiveBg)
            .clipShape(shape)
            .overlay(
                shape.stroke(
                    state.isBoardOpen ? palette.sealRed.opacity(0.75) : palette.boardBorder,
                    lineWidth: 0.95
                )
            )
            .shadow(color: palette.shadow.opacity(0.15), radius: 3, y: 1.5)
    }

    /// Xiling White-Cut Cinnabar Square Seal 「题」 (replaces modern circle '+' button with authentic Chinese seal!).
    private var xilingComposeSeal: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(palette.sealRed)
            RoundedRectangle(cornerRadius: 2.2, style: .continuous)
                .strokeBorder(Color(hex: 0xF7F6F1, opacity: 0.62), lineWidth: 0.85)
                .padding(2.2)
            Text("题")
                .font(FuJianTypography.sealFont(13))
                .foregroundStyle(Color(hex: 0xF7F6F1))
        }
        .frame(width: SeamMetrics.composeSealSize, height: SeamMetrics.composeSealSize)
        .shadow(color: palette.shadow.opacity(0.20), radius: 3.5, y: 1.5)
    }

    // MARK: - 3. Category Seal Badges (文房墨章扣)

    @ViewBuilder
    private var retractedBadgesContent: some View {
        let items = state.badges
        let isRight = state.edge == .right
        let isTop = state.edge == .top
        if state.edge.isVertical {
            VStack(spacing: 4) {
                if items.isEmpty {
                    xilingComposeSeal.scaleEffect(0.76)
                } else {
                    ForEach(items) { b in
                        let shape = ClassicalChamferedSlipShape(edge: state.edge, chamfer: 4)
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(11))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 22, height: 28)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.stroke(b.hasOverdue ? palette.sealRed : wash.border, lineWidth: 0.85))
                    }
                }
            }
            .padding(.vertical, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isRight ? .trailing : .leading)
        } else {
            HStack(spacing: 4) {
                if items.isEmpty {
                    xilingComposeSeal.scaleEffect(0.76)
                } else {
                    ForEach(items) { b in
                        let shape = ClassicalChamferedSlipShape(edge: state.edge, chamfer: 4)
                        let wash = palette.cardStyle(for: b.color)
                        Text(b.sealCharacter)
                            .font(FuJianTypography.sealFont(11))
                            .foregroundStyle(b.hasOverdue ? palette.sealRed : palette.inkJiao)
                            .frame(width: 28, height: 22)
                            .background(wash.tabFill)
                            .clipShape(shape)
                            .overlay(shape.stroke(wash.border, lineWidth: 0.85))
                    }
                }
            }
            .padding(.horizontal, SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: isTop ? .top : .bottom)
        }
    }

    @ViewBuilder
    private var expandedBadgesContent: some View {
        let items = state.badges
        if state.edge.isVertical {
            VStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    xilingComposeSeal
                } else {
                    ForEach(items) { badge in expandedBadgeTile(badge) }
                }
            }
            .padding(SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: SeamMetrics.badgeSpacing) {
                if items.isEmpty {
                    xilingComposeSeal
                } else {
                    ForEach(items) { badge in expandedBadgeTile(badge) }
                }
            }
            .padding(SeamMetrics.outerPad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func expandedBadgeTile(_ badge: EdgeBadgeItem) -> some View {
        let wash = palette.cardStyle(for: badge.color)
        return ZStack(alignment: .bottomTrailing) {
            Text(badge.sealCharacter)
                .font(FuJianTypography.sealFont(13))
                .foregroundStyle(palette.inkJiao)
                .frame(width: SeamMetrics.badgeSize, height: SeamMetrics.badgeSize)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(wash.tabFill))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(badge.hasOverdue ? palette.sealRed : wash.border, lineWidth: 1)
                )
                .shadow(color: palette.shadow.opacity(0.16), radius: 3.5, y: 1.5)

            Text("\(badge.count)")
                .font(FuJianTypography.monoFont(9.5, weight: .bold))
                .foregroundStyle(Color(hex: 0xF7F6F1))
                .padding(.horizontal, 3.5)
                .frame(minWidth: 14, minHeight: 14)
                .background(
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .fill(badge.hasOverdue ? palette.sealRed : palette.pillActiveBg)
                )
                .offset(x: 2, y: 2)
        }
    }
}
