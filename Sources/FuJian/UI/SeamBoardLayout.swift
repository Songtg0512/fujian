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

    // Minimalist hollow carved micro-seals at the foot (卷 / ＋, 15x15pt for Shanshui)
    static let footerTopGap: CGFloat = 8
    static let sealButtonExtent: CGFloat = 15
    static let sealButtonGap: CGFloat = 4
    static let outerPad: CGFloat = 6

    // Dedicated Cartoon/Anime edge action buttons (匣 / ＋, 26x26pt harmonious with 32-34pt anime stickers)
    static let animeFooterTopGap: CGFloat = 8
    static let animeActionButtonExtent: CGFloat = 26
    static let animeActionButtonGap: CGFloat = 6

    // Single-Note Peek dimensions per classical form (与贴边微签严格间隔 8pt 零重叠)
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

    static func animePeekSize(for style: AnimePeekStyle) -> CGSize {
        switch style {
        case .washiSticker:
            return CGSize(width: 346, height: 184)
        case .mangaSpeech:
            return CGSize(width: 352, height: 182)
        case .catNotebook:
            return CGSize(width: 346, height: 194)
        case .comicEpisode:
            return CGSize(width: 348, height: 188)
        }
    }

    static func animePanelThickness(mode: AnimeEdgeMode) -> CGFloat {
        switch mode {
        case .catEars: return 32
        case .pawPad: return 32
        case .mangaSlash: return 34
        case .comicBurst: return 34
        case .animeBadges: return 30
        }
    }

    static func animeItemGap(mode: AnimeEdgeMode) -> CGFloat {
        switch mode {
        case .catEars: return 8
        case .pawPad: return 6
        case .mangaSlash: return 6
        case .comicBurst: return 6
        case .animeBadges: return 5
        }
    }

    static func animeItemExtent(mode: AnimeEdgeMode, isVertical: Bool) -> CGFloat {
        switch mode {
        case .catEars: return 36
        case .pawPad: return 32
        case .mangaSlash: return 32
        case .comicBurst: return 34
        case .animeBadges: return 28
        }
    }

    static func animeItemStride(mode: AnimeEdgeMode, isVertical: Bool) -> CGFloat {
        animeItemExtent(mode: mode, isVertical: isVertical) + animeItemGap(mode: mode)
    }

    static func animeItemsStackSpan(mode: AnimeEdgeMode, count: Int, isVertical: Bool) -> CGFloat {
        let n = max(1, count)
        let ext = animeItemExtent(mode: mode, isVertical: isVertical)
        let gap = animeItemGap(mode: mode)
        return CGFloat(n) * ext + CGFloat(n - 1) * gap
    }

    static func animePanelSize(
        mode: AnimeEdgeMode,
        edge: EdgeSide,
        slipCount: Int,
        overflowCount: Int,
        badgeCount: Int
    ) -> CGSize {
        let isVert = edge.isVertical
        let thickness = animePanelThickness(mode: mode)

        if mode == .animeBadges {
            let stack = animeItemsStackSpan(mode: .animeBadges, count: badgeCount, isVertical: isVert)
            let total = outerPad * 2 + stack + animeFooterTopGap + animeActionButtonExtent
            return isVert
                ? CGSize(width: thickness, height: total)
                : CGSize(width: total, height: thickness)
        }

        let ov: CGFloat = overflowCount > 0 ? (animeActionButtonExtent + animeActionButtonGap) : 0
        let footer = animeFooterTopGap + ov + animeActionButtonExtent + animeActionButtonGap + animeActionButtonExtent
        let stack = animeItemsStackSpan(mode: mode, count: slipCount, isVertical: isVert)
        let total = outerPad * 2 + stack + footer
        return isVert
            ? CGSize(width: thickness, height: total)
            : CGSize(width: total, height: thickness)
    }

    static let badgeSize: CGFloat = 22

    static func panelThickness(mode: SeamDisplayMode) -> CGFloat {
        switch mode {
        case .capsuleToTabs: return microTabThickness // 18pt
        case .plumBranch: return 34
        case .collectorSeals: return 26
        case .inkHalo: return 30
        case .riverSkiff: return 34
        case .inkBadges: return 24
        }
    }

    static func itemGap(mode: SeamDisplayMode) -> CGFloat {
        switch mode {
        case .capsuleToTabs: return microTabGap // 8pt
        case .plumBranch: return 2
        case .collectorSeals: return 6
        case .inkHalo: return 6
        case .riverSkiff: return 6
        case .inkBadges: return 4
        }
    }

    static func itemExtent(mode: SeamDisplayMode, isVertical: Bool) -> CGFloat {
        switch mode {
        case .capsuleToTabs:
            return isVertical ? microTabHeight : microHorizontalWidth
        case .plumBranch:
            return 46
        case .collectorSeals:
            return 26
        case .inkHalo:
            return 32
        case .riverSkiff:
            return isVertical ? 40 : 42
        case .inkBadges:
            return 26
        }
    }

    static func itemStride(mode: SeamDisplayMode, isVertical: Bool) -> CGFloat {
        itemExtent(mode: mode, isVertical: isVertical) + itemGap(mode: mode)
    }

    static func itemsStackSpan(mode: SeamDisplayMode, count: Int, isVertical: Bool) -> CGFloat {
        let n = max(1, count)
        let ext = itemExtent(mode: mode, isVertical: isVertical)
        let gap = itemGap(mode: mode)
        return CGFloat(n) * ext + CGFloat(n - 1) * gap
    }

    static func panelSize(
        mode: SeamDisplayMode,
        edge: EdgeSide,
        slipCount: Int,
        overflowCount: Int,
        badgeCount: Int
    ) -> CGSize {
        let isVert = edge.isVertical
        let thickness = panelThickness(mode: mode)

        if mode == .inkBadges {
            let stack = itemsStackSpan(mode: .inkBadges, count: badgeCount, isVertical: isVert)
            let total = outerPad * 2 + stack + 6 + sealButtonExtent
            return isVert
                ? CGSize(width: thickness, height: total)
                : CGSize(width: total, height: thickness)
        }

        let ov: CGFloat = overflowCount > 0 ? (sealButtonExtent + sealButtonGap) : 0
        let footer = footerTopGap + ov + sealButtonExtent + sealButtonGap + sealButtonExtent
        let stack = itemsStackSpan(mode: mode, count: slipCount, isVertical: isVert)
        let total = outerPad * 2 + stack + footer
        return isVert
            ? CGSize(width: thickness, height: total)
            : CGSize(width: total, height: thickness)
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
        let maxUsableW = max(560, screenSize.width * 0.82)
        let maxCols = max(2, min(3, Int(floor((maxUsableW - BoardMetrics.outerPadding * 2 + BoardMetrics.cardGap) / (BoardMetrics.cardWidth + BoardMetrics.cardGap)))))
        let columns = maxCols

        let maxUsableH = max(420, screenSize.height * 0.78)
        let chromeH = BoardMetrics.outerPadding * 2 + BoardMetrics.headerHeight + BoardMetrics.tabsHeight + 16
        let maxRows = max(2, min(3, Int(floor((maxUsableH - chromeH + BoardMetrics.cardGap) / (BoardMetrics.cardHeight + BoardMetrics.cardGap)))))

        let cardsPerPage = max(4, columns * maxRows)
        let pageCount = max(1, Int(ceil(Double(max(1, noteCount)) / Double(cardsPerPage))))
        let visibleCountOnFirstPage = min(max(1, noteCount), cardsPerPage)
        let naturalRows = Int(ceil(Double(visibleCountOnFirstPage) / Double(columns)))
        let visibleRows = max(2, min(maxRows, naturalRows))

        let gridWidth = CGFloat(columns) * BoardMetrics.cardWidth + CGFloat(columns - 1) * BoardMetrics.cardGap
        let gridHeight = CGFloat(visibleRows) * BoardMetrics.cardHeight + CGFloat(visibleRows - 1) * BoardMetrics.cardGap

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
