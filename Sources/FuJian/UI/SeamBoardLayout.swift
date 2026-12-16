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
    // 1. Default Cascading Shanshui Floral Paper Slips (错落叠压的山水花笺耳 · 悬停单笺从屏侧一体抽出)
    static let microTabThickness: CGFloat = 33
    static let microTabHeight: CGFloat = 72
    static let microTabOverlap: CGFloat = 8
    static let microTabStride: CGFloat = microTabHeight - microTabOverlap // 64pt

    static let microHorizontalWidth: CGFloat = 68
    static let microHorizontalStride: CGFloat = microHorizontalWidth - microTabOverlap

    // 2. Ultra-Slim Ink-Segment Strip (10pt 极简竹节窄条)
    static let slimTickThickness: CGFloat = 10
    static let slimTickHeight: CGFloat = 30
    static let slimTickGap: CGFloat = 4
    static let slimTickStride: CGFloat = slimTickHeight + slimTickGap // 34pt

    static let slimHorizontalWidth: CGFloat = 32
    static let slimHorizontalStride: CGFloat = slimHorizontalWidth + slimTickGap

    // Whisper-light hollow carved colophon seal at the foot (押角朱文小联章，绝不喧宾夺主)
    static let colophonGap: CGFloat = 6
    static let overflowButtonExtent: CGFloat = 18
    static let boardButtonExtent: CGFloat = 20
    static let plusButtonExtent: CGFloat = 20
    static let outerPad: CGFloat = 6

    // Single-Note Flush Pull-Out Shanshui Card (悬停单枚花笺时从屏侧 0px 一体抽出的单张山水画笺)
    static let singlePeekSize = CGSize(width: 268, height: 122)

    static let badgeSize: CGFloat = 22

    static func itemStride(mode: SeamDisplayMode, isVertical: Bool) -> CGFloat {
        switch mode {
        case .capsuleToTabs:
            return isVertical ? microTabStride : microHorizontalStride
        case .bookmarkTabs:
            return isVertical ? slimTickStride : slimHorizontalStride
        case .inkBadges:
            return 30
        }
    }

    static func itemExtent(mode: SeamDisplayMode, isVertical: Bool) -> CGFloat {
        switch mode {
        case .capsuleToTabs:
            return isVertical ? microTabHeight : microHorizontalWidth
        case .bookmarkTabs:
            return isVertical ? slimTickHeight : slimHorizontalWidth
        case .inkBadges:
            return 26
        }
    }

    static func itemsStackSpan(mode: SeamDisplayMode, count: Int, isVertical: Bool) -> CGFloat {
        let n = max(1, count)
        switch mode {
        case .capsuleToTabs:
            let ext = itemExtent(mode: mode, isVertical: isVertical)
            let stride = itemStride(mode: mode, isVertical: isVertical)
            return ext + CGFloat(n - 1) * stride
        case .bookmarkTabs:
            let ext = itemExtent(mode: mode, isVertical: isVertical)
            return CGFloat(n) * ext + CGFloat(n - 1) * slimTickGap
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
        switch mode {
        case .capsuleToTabs:
            let stack = itemsStackSpan(mode: mode, count: slipCount, isVertical: isVert)
            let ov: CGFloat = overflowCount > 0 ? overflowButtonExtent : 0
            let colophon = colophonGap + ov + boardButtonExtent + plusButtonExtent
            let total = outerPad * 2 + stack + colophon
            return isVert
                ? CGSize(width: microTabThickness, height: total)
                : CGSize(width: total, height: microTabThickness)

        case .bookmarkTabs:
            let stack = itemsStackSpan(mode: mode, count: slipCount, isVertical: isVert)
            let ov: CGFloat = overflowCount > 0 ? (slimTickGap + 16) : 0
            let footer = ov + slimTickGap + 18 + slimTickGap + 18
            let total = outerPad * 2 + stack + footer
            return isVert
                ? CGSize(width: slimTickThickness + 2, height: total)
                : CGSize(width: total, height: slimTickThickness + 2)

        case .inkBadges:
            let n = max(1, badgeCount)
            let stack = CGFloat(n) * 26 + CGFloat(n - 1) * 4
            let footer: CGFloat = 4 + 22
            let total = outerPad * 2 + stack + footer
            return isVert
                ? CGSize(width: microTabThickness, height: total)
                : CGSize(width: total, height: microTabThickness)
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
