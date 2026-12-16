import CoreGraphics
import Foundation
import FuJianCore

struct EdgeSlipItem: Identifiable, Equatable {
    let id: UUID
    let groupID: String
    let groupName: String
    let sealCharacter: String
    let title: String
    let microGlyphs: [String]
    let color: NoteColor
    let isOverdue: Bool
    let isPinned: Bool

    static func makeGlyphs(from rawTitle: String, maxCount: Int = 3) -> (glyphs: [String], truncated: Bool) {
        let condensed = rawTitle
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        guard !condensed.isEmpty else {
            return (["空", "笺"], false)
        }
        let chars = Array(condensed)
        let slice = chars.prefix(maxCount).map { String($0) }
        return (slice, chars.count > maxCount)
    }
}

struct EdgeBadgeItem: Identifiable, Equatable {
    let id: String
    let name: String
    let sealCharacter: String
    let count: Int
    let color: NoteColor
    let hasOverdue: Bool
}

enum SeamMetrics {
    // 1. Default Scheme C: Calligraphic Dry-Brush Feibai Ink Strokes (枯笔飞白墨锋 · 18pt 极窄零遮挡)
    static let microTabThickness: CGFloat = 18
    static let microTabHeight: CGFloat = 52
    static let microTabGap: CGFloat = 8
    static let microTabStride: CGFloat = microTabHeight + microTabGap // 60pt

    static let microHorizontalWidth: CGFloat = 52
    static let microHorizontalStride: CGFloat = microHorizontalWidth + microTabGap

    // 2. Upright Shanshui Ridge Brush Lines (立轴层峦勾山墨线 · 26pt)
    static let ridgeThickness: CGFloat = 26
    static let ridgeHeight: CGFloat = 58
    static let ridgeGap: CGFloat = 6
    static let ridgeStride: CGFloat = ridgeHeight + ridgeGap // 64pt

    static let ridgeHorizontalWidth: CGFloat = 58
    static let ridgeHorizontalStride: CGFloat = ridgeHorizontalWidth + ridgeGap

    // Minimalist hollow carved micro-seals at the foot (卷 / ＋, 16x16pt)
    static let footerTopGap: CGFloat = 8
    static let sealButtonExtent: CGFloat = 16
    static let sealButtonGap: CGFloat = 4
    static let outerPad: CGFloat = 6

    // Single-Note Peek dimensions per classical form (与贴边墨锋严格间隔 8pt 零重叠)
    static let singlePeekSize = CGSize(width: 368, height: 194)
    static let singlePeekGap: CGFloat = 8

    static func peekSize(for style: NotePeekStyle) -> CGSize {
        switch style {
        case .driftingCloud:
            return CGSize(width: 368, height: 194)
        case .hangingScroll:
            return CGSize(width: 222, height: 274)
        case .mountainRange:
            return CGSize(width: 368, height: 202)
        case .bambooLeaf:
            return CGSize(width: 378, height: 194)
        case .moonBamboo:
            return CGSize(width: 270, height: 256)
        }
    }

    static let badgeSize: CGFloat = 22

    static func itemStride(mode: SeamDisplayMode, isVertical: Bool) -> CGFloat {
        switch mode {
        case .capsuleToTabs:
            return isVertical ? microTabStride : microHorizontalStride
        case .bookmarkTabs:
            return isVertical ? ridgeStride : ridgeHorizontalStride
        case .inkBadges:
            return 30
        }
    }

    static func itemExtent(mode: SeamDisplayMode, isVertical: Bool) -> CGFloat {
        switch mode {
        case .capsuleToTabs:
            return isVertical ? microTabHeight : microHorizontalWidth
        case .bookmarkTabs:
            return isVertical ? ridgeHeight : ridgeHorizontalWidth
        case .inkBadges:
            return 26
        }
    }

    static func itemsStackSpan(mode: SeamDisplayMode, count: Int, isVertical: Bool) -> CGFloat {
        let n = max(1, count)
        switch mode {
        case .capsuleToTabs:
            let ext = itemExtent(mode: mode, isVertical: isVertical)
            return CGFloat(n) * ext + CGFloat(n - 1) * microTabGap
        case .bookmarkTabs:
            let ext = itemExtent(mode: mode, isVertical: isVertical)
            return CGFloat(n) * ext + CGFloat(n - 1) * ridgeGap
        case .inkBadges:
            return CGFloat(n) * 26 + CGFloat(n - 1) * 4
        }
    }

    static func panelSize(
        mode: SeamDisplayMode,
        edge: EdgeSide,
        slipCount: Int,
        overflowCount: Int,
        badgeCount: Int
    ) -> CGSize {
        let isVert = edge.isVertical
        let ov: CGFloat = overflowCount > 0 ? (sealButtonExtent + sealButtonGap) : 0
        let footer = footerTopGap + ov + sealButtonExtent + sealButtonGap + sealButtonExtent

        switch mode {
        case .capsuleToTabs:
            let stack = itemsStackSpan(mode: mode, count: slipCount, isVertical: isVert)
            let total = outerPad * 2 + stack + footer
            return isVert
                ? CGSize(width: microTabThickness, height: total)
                : CGSize(width: total, height: microTabThickness)

        case .bookmarkTabs:
            let stack = itemsStackSpan(mode: mode, count: slipCount, isVertical: isVert)
            let total = outerPad * 2 + stack + footer
            return isVert
                ? CGSize(width: ridgeThickness, height: total)
                : CGSize(width: total, height: ridgeThickness)

        case .inkBadges:
            let n = max(1, badgeCount)
            let stack = CGFloat(n) * 26 + CGFloat(n - 1) * 4
            let total = outerPad * 2 + stack + 6 + sealButtonExtent
            return isVert
                ? CGSize(width: 24, height: total)
                : CGSize(width: total, height: 24)
        }
    }
}

enum BoardMetrics {
    static let cardWidth: CGFloat = 258
    static let cardHeight: CGFloat = 128
    static let cardGap: CGFloat = 12
    static let outerPadding: CGFloat = 18
    static let headerHeight: CGFloat = 44
    static let tabsHeight: CGFloat = 40
    static let pagerHeight: CGFloat = 34
    static let completeButtonSize = CGSize(width: 68, height: 30)
}

enum BoardDragPolicy {
    static let deletionMargin: CGFloat = 24

    static func isDeletionDistance(_ point: CGPoint, boardFrame: CGRect) -> Bool {
        !boardFrame.insetBy(dx: -deletionMargin, dy: -deletionMargin).contains(point)
    }
}

struct ShanshuiBoardSizing {
    let columns: Int
    let rowsPerPage: Int
    let cardsPerPage: Int
    let pageCount: Int
    let boardSize: CGSize

    static func calculate(noteCount: Int, screenSize: CGSize, edge: EdgeSide) -> ShanshuiBoardSizing {
        let maxUsableW = max(560, screenSize.width * (edge.isVertical ? 0.78 : 0.84))
        let maxCols = max(2, min(3, Int(floor((maxUsableW - BoardMetrics.outerPadding * 2 + BoardMetrics.cardGap) / (BoardMetrics.cardWidth + BoardMetrics.cardGap)))))
        let columns = noteCount <= 2 ? 2 : maxCols

        let maxUsableH = max(360, screenSize.height * (edge.isVertical ? 0.80 : 0.72))
        let chromeH = BoardMetrics.outerPadding * 2 + BoardMetrics.headerHeight + BoardMetrics.tabsHeight + 16
        let maxRows = max(1, min(3, Int(floor((maxUsableH - chromeH + BoardMetrics.cardGap) / (BoardMetrics.cardHeight + BoardMetrics.cardGap)))))

        let cardsPerPage = max(2, columns * maxRows)
        let pageCount = max(1, Int(ceil(Double(max(1, noteCount)) / Double(cardsPerPage))))
        let visibleCountOnFirstPage = min(max(1, noteCount), cardsPerPage)
        let visibleRows = max(1, Int(ceil(Double(visibleCountOnFirstPage) / Double(columns))))

        let gridWidth = CGFloat(columns) * BoardMetrics.cardWidth + CGFloat(columns - 1) * BoardMetrics.cardGap
        let gridHeight = noteCount == 0
            ? 176
            : (CGFloat(visibleRows) * BoardMetrics.cardHeight + CGFloat(visibleRows - 1) * BoardMetrics.cardGap)

        let pagerH: CGFloat = pageCount > 1 ? (BoardMetrics.pagerHeight + 8) : 0
        let totalWidth = max(556, ceil(gridWidth + BoardMetrics.outerPadding * 2))
        let totalHeight = ceil(chromeH + gridHeight + pagerH)

        return ShanshuiBoardSizing(
            columns: columns,
            rowsPerPage: maxRows,
            cardsPerPage: cardsPerPage,
            pageCount: pageCount,
            boardSize: CGSize(width: totalWidth, height: totalHeight)
        )
    }
}
