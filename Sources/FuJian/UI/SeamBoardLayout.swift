import CoreGraphics
import Foundation
import FuJianCore

struct EdgeSlipItem: Identifiable, Equatable {
    let id: UUID
    let groupID: String
    let groupName: String
    let sealCharacter: String
    let title: String
    let subtitle: String
    let color: NoteColor
    let isOverdue: Bool
    let isPinned: Bool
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
    // Retracted flush-edge micro-tab dimensions (平时贴边缩回态：极窄不挡侧边栏)
    static let retractedThickness: CGFloat = 22
    static let retractedSlipSpan: CGFloat = 34
    static let retractedHorizontalSpan: CGFloat = 68
    static let retractedGap: CGFloat = 4
    static let outerPad: CGFloat = 4

    // Expanded peek-drawer dimensions (鼠标触边滑出预览态)
    static let slipCardWidth: CGFloat = 152
    static let slipCardHeight: CGFloat = 44
    static let slipHorizontalWidth: CGFloat = 142
    static let slipSpacing: CGFloat = 6
    static let footerHeight: CGFloat = 24

    static let badgeSize: CGFloat = 34
    static let badgeSpacing: CGFloat = 5

    static func panelSize(
        mode: SeamDisplayMode,
        edge: EdgeSide,
        expanded: Bool = false,
        slipCount: Int,
        badgeCount: Int,
        strokeLength: CGFloat,
        strokeWidth: CGFloat,
        countSize: CGFloat
    ) -> CGSize {
        switch mode {
        case .titleSlips:
            let count = max(1, slipCount)
            if !expanded {
                if edge.isVertical {
                    let h = CGFloat(count) * retractedSlipSpan
                        + CGFloat(max(0, count - 1)) * retractedGap
                        + outerPad * 2
                    return CGSize(width: retractedThickness, height: h)
                } else {
                    let w = CGFloat(count) * retractedHorizontalSpan
                        + CGFloat(max(0, count - 1)) * retractedGap
                        + outerPad * 2
                    return CGSize(width: w, height: retractedThickness)
                }
            } else {
                if edge.isVertical {
                    let h = CGFloat(count) * slipCardHeight
                        + CGFloat(max(0, count - 1)) * slipSpacing
                        + slipSpacing + footerHeight + outerPad * 2
                    return CGSize(width: slipCardWidth, height: h)
                } else {
                    let w = CGFloat(count) * slipHorizontalWidth
                        + CGFloat(max(0, count - 1)) * slipSpacing
                        + 68 + outerPad * 2
                    return CGSize(width: w, height: 38)
                }
            }

        case .inkBadges:
            let count = max(1, badgeCount)
            if !expanded {
                let span = CGFloat(count) * 28
                    + CGFloat(max(0, count - 1)) * retractedGap
                    + outerPad * 2
                return edge.isVertical
                    ? CGSize(width: 20, height: span)
                    : CGSize(width: span, height: 20)
            } else {
                let span = CGFloat(count) * badgeSize
                    + CGFloat(max(0, count - 1)) * badgeSpacing
                    + outerPad * 2 + 4
                return edge.isVertical
                    ? CGSize(width: 44, height: span)
                    : CGSize(width: span, height: 44)
            }

        case .inkStroke:
            let depth = max(
                24,
                inset(width: strokeWidth) + countOffset(width: strokeWidth)
                    + countHalfExtent(countSize: countSize) + 4
            )
            return edge.isVertical
                ? CGSize(width: depth, height: strokeLength)
                : CGSize(width: strokeLength, height: depth)
        }
    }

    static func inset(width: CGFloat) -> CGFloat { width / 2 }
    static func countOffset(width: CGFloat) -> CGFloat { max(9, width + 6) }
    static func countHalfExtent(countSize: CGFloat) -> CGFloat { max(10, countSize * 1.2) }
    static func countHeight(countSize: CGFloat) -> CGFloat { max(14, countSize * 1.7) }

    static func lineCenter(edge: EdgeSide, size: CGSize, width: CGFloat) -> CGPoint {
        let offset = inset(width: width)
        switch edge {
        case .left: return CGPoint(x: offset, y: size.height / 2)
        case .right: return CGPoint(x: size.width - offset, y: size.height / 2)
        case .top: return CGPoint(x: size.width / 2, y: offset)
        case .bottom: return CGPoint(x: size.width / 2, y: size.height - offset)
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
