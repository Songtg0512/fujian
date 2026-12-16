import CoreGraphics
import Foundation
import FuJianCore

struct EdgeSlipItem: Identifiable, Equatable {
    let id: UUID
    let groupID: String
    let groupName: String
    let sealCharacter: String
    let title: String
    let verticalGlyphs: [String]
    let hasEllipsis: Bool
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

struct EdgeCapsuleDot: Identifiable, Equatable {
    let id: UUID
    let color: NoteColor
    let isOverdue: Bool
}

enum SeamMetrics {
    // 1. Image 2 style: Slim Ink-Capsule Strip (静默水墨玉筹细条)
    static let capsuleTrackThickness: CGFloat = 13
    static let capsuleDotLength: CGFloat = 14
    static let capsuleDotThickness: CGFloat = 6
    static let capsuleGap: CGFloat = 3.5
    static let capsulePad: CGFloat = 6

    // 2. Image 3 style: Cascading Vertical Shanshui Bookmark Tabs (古籍层叠竖排书耳)
    static let tabPanelThickness: CGFloat = 36    // 29pt resting tab + 6pt hover slide-out headroom
    static let tabRestingWidth: CGFloat = 29
    static let tabHoverOutset: CGFloat = 5
    static let tabHeight: CGFloat = 78
    static let tabOverlap: CGFloat = 8            // Cascading overlap like Image 3!
    static let tabStride: CGFloat = tabHeight - tabOverlap // 70pt per subsequent tab

    static let horizontalTabWidth: CGFloat = 74
    static let horizontalTabOverlap: CGFloat = 7
    static let horizontalTabStride: CGFloat = horizontalTabWidth - horizontalTabOverlap

    // Bottom accessory controls below cascading tabs (+N overflow / 匣 board / + new note)
    static let overflowPillExtent: CGFloat = 24
    static let boardPillExtent: CGFloat = 25
    static let plusCircleSize: CGFloat = 28
    static let controlGap: CGFloat = 6
    static let outerPad: CGFloat = 4

    // 3. Compact Category Seal Badges
    static let badgeSize: CGFloat = 32
    static let badgeSpacing: CGFloat = 5

    static func tabsStackSpan(tabCount: Int, isVertical: Bool) -> CGFloat {
        let n = max(1, tabCount)
        if isVertical {
            return tabHeight + CGFloat(n - 1) * tabStride
        } else {
            return horizontalTabWidth + CGFloat(n - 1) * horizontalTabStride
        }
    }

    static func panelSize(
        mode: SeamDisplayMode,
        edge: EdgeSide,
        expanded: Bool,
        slipCount: Int,
        capsuleCount: Int,
        overflowCount: Int,
        badgeCount: Int
    ) -> CGSize {
        switch mode {
        case .capsuleToTabs where !expanded:
            let dots = max(1, min(14, capsuleCount))
            let span = CGFloat(dots) * capsuleDotLength
                + CGFloat(max(0, dots - 1)) * capsuleGap
                + capsulePad * 2
            return edge.isVertical
                ? CGSize(width: capsuleTrackThickness, height: max(36, span))
                : CGSize(width: max(36, span), height: capsuleTrackThickness)

        case .capsuleToTabs, .bookmarkTabs:
            let stack = tabsStackSpan(tabCount: slipCount, isVertical: edge.isVertical)
            let overflowExtra: CGFloat = overflowCount > 0 ? (overflowPillExtent + controlGap) : 0
            let accessories = overflowExtra
                + (controlGap + boardPillExtent)
                + (controlGap + plusCircleSize)
            let totalSpan = outerPad * 2 + stack + accessories
            return edge.isVertical
                ? CGSize(width: tabPanelThickness, height: ceil(totalSpan))
                : CGSize(width: ceil(totalSpan), height: tabPanelThickness)

        case .inkBadges:
            let count = max(1, badgeCount)
            if !expanded {
                let span = CGFloat(count) * 28 + CGFloat(max(0, count - 1)) * 4 + outerPad * 2
                return edge.isVertical
                    ? CGSize(width: 22, height: span)
                    : CGSize(width: span, height: 22)
            } else {
                let span = CGFloat(count) * badgeSize + CGFloat(max(0, count - 1)) * badgeSpacing + outerPad * 2 + 4
                return edge.isVertical
                    ? CGSize(width: 42, height: span)
                    : CGSize(width: span, height: 42)
            }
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
