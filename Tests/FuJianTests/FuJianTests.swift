import AppKit
import XCTest
import FuJianCore
@testable import FuJian

@MainActor
final class FuJianTests: XCTestCase {
    func testShanshuiPalettesProvideDistinctLightAndDarkInkSchemes() {
        let xishan = ShanshuiPalette.resolve(.xishan)
        let yanyu = ShanshuiPalette.resolve(.yanyu)
        let xiaoxiang = ShanshuiPalette.resolve(.xiaoxiang)

        XCTAssertFalse(xishan.isDark)
        XCTAssertFalse(yanyu.isDark)
        XCTAssertTrue(xiaoxiang.isDark)
        XCTAssertEqual(ShanshuiPalette.resolve(.followSystem, systemIsDark: true), xiaoxiang)
        XCTAssertEqual(ShanshuiPalette.resolve(.followSystem, systemIsDark: false), xishan)

        for color in NoteColor.allCases {
            let lightCard = xishan.cardStyle(for: color)
            let darkCard = xiaoxiang.cardStyle(for: color)
            XCTAssertNotEqual(lightCard.backgroundHex, darkCard.backgroundHex)
        }
    }

    func testQuickCompleteZonePassesClicksThroughDragSurface() {
        let bounds = CGRect(x: 0, y: 0, width: BoardMetrics.cardWidth, height: BoardMetrics.cardHeight)
        // Top-right corner (flipped coordinates: high X, low Y) is reserved for 1-click completion
        XCTAssertTrue(NoteCardDragView.isInsideQuickCompleteZone(CGPoint(x: bounds.width - 20, y: 14), in: bounds))
        // Body center and top-left remain draggable/clickable for opening editor
        XCTAssertFalse(NoteCardDragView.isInsideQuickCompleteZone(CGPoint(x: 40, y: 14), in: bounds))
        XCTAssertFalse(NoteCardDragView.isInsideQuickCompleteZone(CGPoint(x: 120, y: 70), in: bounds))
    }

    func testSeamMetricsAdaptsAcrossAllSixShanshuiEdgeForms() {
        let microTabs = SeamMetrics.panelSize(
            mode: .capsuleToTabs, edge: .right,
            slipCount: 5, overflowCount: 0, badgeCount: 2
        )
        let microTabsWithOverflow = SeamMetrics.panelSize(
            mode: .capsuleToTabs, edge: .right,
            slipCount: 5, overflowCount: 3, badgeCount: 2
        )
        let plumHorizontal = SeamMetrics.panelSize(
            mode: .plumBranch, edge: .top,
            slipCount: 4, overflowCount: 0, badgeCount: 2
        )
        let collectorSealsRight = SeamMetrics.panelSize(
            mode: .collectorSeals, edge: .right,
            slipCount: 3, overflowCount: 0, badgeCount: 2
        )
        let inkHaloLeft = SeamMetrics.panelSize(
            mode: .inkHalo, edge: .left,
            slipCount: 3, overflowCount: 0, badgeCount: 2
        )
        let riverSkiffRight = SeamMetrics.panelSize(
            mode: .riverSkiff, edge: .right,
            slipCount: 3, overflowCount: 0, badgeCount: 2
        )
        XCTAssertEqual(microTabs.width, 18)
        XCTAssertEqual(microTabsWithOverflow.width, 18)
        XCTAssertGreaterThan(microTabsWithOverflow.height, microTabs.height)
        XCTAssertEqual(plumHorizontal.height, 34)
        XCTAssertEqual(collectorSealsRight.width, 26)
        XCTAssertEqual(inkHaloLeft.width, 30)
        XCTAssertEqual(riverSkiffRight.width, 34)
        XCTAssertEqual(SeamDisplayMode.allCases.count, 6)

        let parsed = EdgeSlipItem.makeGlyphs(from: "周五版本发布核验", maxCount: 3)
        XCTAssertEqual(parsed.glyphs, ["周", "五", "版"])
        XCTAssertTrue(parsed.truncated)
    }

    func testTypographyAppliesDistinctTitleAndBodyAttributes() {
        let storage = NSTextStorage(string: "溪山行旅图题记\n今日完成水墨引擎联调\n#案头")
        FuJianTypography.applyEditorAttributes(
            to: storage,
            size: 16,
            mode: .songTitlePingBody,
            titleColor: ShanshuiPalette.xishan.nsInkJiao,
            bodyColor: ShanshuiPalette.xishan.nsInkNong,
            tagColor: ShanshuiPalette.xishan.nsInkDan
        )
        let firstFont = storage.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        let bodyFont = storage.attribute(.font, at: 10, effectiveRange: nil) as? NSFont
        XCTAssertNotNil(firstFont)
        XCTAssertNotNil(bodyFont)
        XCTAssertGreaterThan(firstFont!.pointSize, bodyFont!.pointSize)
    }

    func testSettingsFolioAndStatusPopoverExcludeSkillClutter() {
        let sections = SettingsSection.allCases.map(\.rawValue)
        XCTAssertEqual(sections, ["屏风方位", "贴边唤出", "画境字格", "卷宗热键"])
        XCTAssertEqual(Layout.settingsSize, CGSize(width: 760, height: 560))
        XCTAssertEqual(Layout.statusPopoverSize.width, 348)
        XCTAssertEqual(NotePeekStyle.allCases.count, 5)
        XCTAssertEqual(DueAlertStyle.allCases.count, 5)
        XCTAssertLessThan(DueReminderController.cardSize(for: .slimBanner).height, DueReminderController.cardSize(for: .xishanFolio).height)
        XCTAssertNotEqual(SeamMetrics.peekSize(for: .driftingCloud), SeamMetrics.peekSize(for: .hangingScroll))
        XCTAssertNotEqual(SeamMetrics.peekSize(for: .mountainRange), SeamMetrics.peekSize(for: .moonBamboo))
        XCTAssertNotEqual(SeamMetrics.peekSize(for: .bambooLeaf), SeamMetrics.peekSize(for: .moonBamboo))

        // Cartoon/Anime palettes, copy lexicons, and metrics
        let kawaii = ShanshuiPalette.resolveAnime(.kawaii)
        let manga = ShanshuiPalette.resolveAnime(.manga)
        XCTAssertTrue(kawaii.isKawaii)
        XCTAssertTrue(manga.isManga)
        XCTAssertNotEqual(kawaii.copy.completeAction, ShanshuiPalette.xishan.copy.completeAction)
        XCTAssertNotEqual(manga.copy.completedLabel, kawaii.copy.completedLabel)
        XCTAssertEqual(AnimeEdgeMode.allCases.count, 5)
        XCTAssertEqual(AnimePeekStyle.allCases.count, 4)
        XCTAssertEqual(AnimeAlertStyle.allCases.count, 3)

        let catSeam = SeamMetrics.animePanelSize(
            mode: .catEars, edge: .right,
            slipCount: 4, overflowCount: 1, badgeCount: 2
        )
        XCTAssertEqual(catSeam.width, 32)
        XCTAssertGreaterThan(catSeam.height, 140)
    }

    func testRichMarkdownCodecHidesRawSyntaxAndRoundTripsLosslessly() {
        let style = RichMarkdownStyle(
            palette: ShanshuiPalette.resolveAnime(.manga),
            fontSize: 16.5,
            fontMode: .roundedCartoon
        )
        let sample = """
        > **适用对象**：BPMN 文件解析、Mermaid 生成与向量切片研发同事
        > **配套文档**：配合参考 [signavio-header-api-doc.md](file:///Users/demo/signavio-header-api-doc.md)

        ---

        ## 1. 问题现象与根因分析
        - [ ] 核验 `RichMarkdownCodec` 行内代码
        - [x] 已完成待办项
        """

        let rendered = RichMarkdownCodec.attributedString(from: sample, style: style, resolveImageURL: { _ in nil })
        let visibleString = rendered.string
        XCTAssertFalse(visibleString.contains("**"))
        XCTAssertFalse(visibleString.contains("##"))
        XCTAssertFalse(visibleString.contains("file:///Users/demo"))
        XCTAssertFalse(visibleString.contains("---"))
        XCTAssertTrue(visibleString.contains("signavio-header-api-doc.md"))
        XCTAssertTrue(visibleString.contains("1. 问题现象与根因分析"))

        let storage = NSTextStorage(attributedString: rendered)
        let roundTripped = RichMarkdownCodec.markdown(from: storage)
        XCTAssertEqual(roundTripped, sample)
    }
}
