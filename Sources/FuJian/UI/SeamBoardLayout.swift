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

    static func makeGlyphs(from rawTitle: String, maxCount: Int = 4) -> (glyphs: [String], truncated: Bool) {
        let condensed = rawTitle
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        guard !condensed.isEmpty else {
            return (["空", "白", "宣", "笺"], false)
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

struct EdgeMountainPeak: Identifiable, Equatable {
    let id: UUID
    let color: NoteColor
    let isOverdue: Bool
    let isPinned: Bool
}

enum SeamMetrics {
    // 1. Original Idle State: Shanshui Layered Mountain Ridge + Corner Seal (立轴远山脊 + 押角朱印)
    static let ridgePanelThickness: CGFloat = 16
    static let ridgePeakStride: CGFloat = 24
    static let ridgeSealFootHeight: CGFloat = 22

    // 2. Original Unfurled State: Ebony Scroll Rod + Chamfered Song-Brocade Xuan Slips (墨轴悬牙签 + 乌丝栏八角古笺)
    static let slipPanelThickness: CGFloat = 44    // 35pt resting slip + 6pt hover slide + shadow headroom
    static let scrollRodThickness: CGFloat = 2.5
    static let slipRestingWidth: CGFloat = 34
    static let slipHoverOutset: CGFloat = 6
    static let slipHeight: CGFloat = 88
    static let slipGap: CGFloat = 4                // Clean breathing room along scroll rod
    static let slipStride: CGFloat = slipHeight + slipGap // 92pt

    static let horizontalSlipWidth: CGFloat = 88
    static let horizontalSlipHeight: CGFloat = 31
    static let horizontalSlipStride: CGFloat = horizontalSlipWidth + slipGap

    // Bottom Scholar Seals: 余N + 「卷」乌木方章 + 「题」西泠朱砂方印
    static let overflowSealExtent: CGFloat = 22
    static let boardSealExtent: CGFloat = 27
    static let composeSealSize: CGFloat = 28
    static let sealGap: CGFloat = 5
    static let outerPad: CGFloat = 5

    // 3. Category Seal Badges
    static let badgeSize: CGFloat = 32
    static let badgeSpacing: CGFloat = 5

    static func slipsStackSpan(slipCount: Int, isVertical: Bool) -> CGFloat {
        let n = max(1, slipCount)
        if isVertical {
            return CGFloat(n) * slipHeight + CGFloat(n - 1) * slipGap
        } else {
            return CGFloat(n) * horizontalSlipWidth + CGFloat(n - 1) * slipGap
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
            let peaks = max(3, min(12, capsuleCount))
            let span = CGFloat(peaks) * ridgePeakStride + ridgeSealFootHeight + 10
            return edge.isVertical
                ? CGSize(width: ridgePanelThickness, height: span)
                : CGSize(width: span, height: ridgePanelThickness)

        case .capsuleToTabs, .bookmarkTabs:
            let stack = slipsStackSpan(slipCount: slipCount, isVertical: edge.isVertical)
            let overflowExtra: CGFloat = overflowCount > 0 ? (overflowSealExtent + sealGap) : 0
            let seals = overflowExtra
                + (sealGap + boardSealExtent)
                + (sealGap + composeSealSize)
            let totalSpan = outerPad * 2 + stack + seals
            return edge.isVertical
                ? CGSize(width: slipPanelThickness, height: ceil(totalSpan))
                : CGSize(width: ceil(totalSpan), height: slipPanelThickness)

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
