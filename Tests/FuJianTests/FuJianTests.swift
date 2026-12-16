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

    func testSeamMetricsAdaptsAcrossThreeModesAndFourEdges() {
        let retractedSlips = SeamMetrics.panelSize(
            mode: .titleSlips, edge: .left, expanded: false, slipCount: 3, badgeCount: 2,
            strokeLength: 360, strokeWidth: 5.4, countSize: 9
        )
        let expandedSlips = SeamMetrics.panelSize(
            mode: .titleSlips, edge: .left, expanded: true, slipCount: 3, badgeCount: 2,
            strokeLength: 360, strokeWidth: 5.4, countSize: 9
        )
        let horizontalSlips = SeamMetrics.panelSize(
            mode: .titleSlips, edge: .top, expanded: true, slipCount: 3, badgeCount: 2,
            strokeLength: 360, strokeWidth: 5.4, countSize: 9
        )
        XCTAssertEqual(retractedSlips.width, 22)
        XCTAssertGreaterThan(expandedSlips.width, 145)
        XCTAssertGreaterThan(horizontalSlips.width, 400)

        let retractedBadges = SeamMetrics.panelSize(
            mode: .inkBadges, edge: .right, expanded: false, slipCount: 3, badgeCount: 3,
            strokeLength: 360, strokeWidth: 5.4, countSize: 9
        )
        XCTAssertEqual(retractedBadges.width, 20)

        let stroke = SeamMetrics.panelSize(
            mode: .inkStroke, edge: .left, slipCount: 3, badgeCount: 3,
            strokeLength: 360, strokeWidth: 5.4, countSize: 9
        )
        XCTAssertLessThan(stroke.width, 40)
        XCTAssertEqual(stroke.height, 360)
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

    func testStatusMenuExposesPreferencesThemesAndSkillPrompt() throws {
        _ = NSApplication.shared
        let delegate = AppDelegate()
        let menu = delegate.buildStatusMenu()
        let titles = menu.items.filter { !$0.isSeparatorItem }.map(\.title)
        XCTAssertTrue(titles.contains("研墨题新笺"))
        XCTAssertTrue(titles.contains("偏好规制…"))
        XCTAssertTrue(titles.contains("山水画境"))
        XCTAssertTrue(titles.contains("贴边形态"))
        XCTAssertTrue(titles.contains("贴靠边缘"))

        let config = SkillConfiguration(appURL: URL(fileURLWithPath: "/Applications/浮笺.app"))
        let prompt = try config.installationPrompt()
        XCTAssertTrue(prompt.contains("/Applications/浮笺.app/Contents/MacOS/fujian-cli"))
        XCTAssertTrue(prompt.contains("/Applications/浮笺.app/Contents/Resources/Skills/fujian/SKILL.md"))
    }
}
