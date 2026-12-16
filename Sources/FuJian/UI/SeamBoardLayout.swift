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
    static let slipCardWidth: CGFloat = 148
    static let slipCardHeight: CGFloat = 44
    static let slipSpacing: CGFloat = 6
    static let badgeSize: CGFloat = 36
    static let badgeSpacing: CGFloat = 6

    static func panelSize(
        mode: SeamDisplayMode,
        edge: EdgeSide,
        slipCount: Int,
        badgeCount: Int,
        strokeLength: CGFloat,
        strokeWidth: CGFloat,
        countSize: CGFloat
    ) -> CGSize {
        switch mode {
        case .titleSlips:
            let visibleSlips = max(1, slipCount)
            if edge.isVertical {
                let height = CGFloat(visibleSlips) * slipCardHeight
                    + CGFloat(max(0, visibleSlips - 1)) * slipSpacing
                    + 36
                return CGSize(width: slipCardWidth + 8, height: height)
            } else {
                let width = CGFloat(visibleSlips) * 144
                    + CGFloat(max(0, visibleSlips - 1)) * slipSpacing
                    + 54
                return CGSize(width: width, height: 42)
            }

        case .inkBadges:
            let visibleBadges = max(1, badgeCount)
            let span = CGFloat(visibleBadges) * badgeSize
                + CGFloat(max(0, visibleBadges - 1)) * badgeSpacing
                + 16
            return edge.isVertical
                ? CGSize(width: 48, height: span)
                : CGSize(width: span, height: 48)

        case .inkStroke:
            let depth = max(
                26,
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
    /// Top-right quick-complete button hit zone inside a card (in flipped/unflipped card coordinates).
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
        let columns: Int
        if noteCount <= 2 {
            columns = 2
        } else {
            columns = maxCols
        }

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
