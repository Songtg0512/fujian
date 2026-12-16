import Combine
import CoreGraphics
import Foundation

public enum ShanshuiThemeMode: String, Codable, CaseIterable, Sendable {
    case xishan       // 溪山墨韵（生宣水墨 · 默认）
    case yanyu        // 烟雨江南（湿宣青黛）
    case xiaoxiang    // 夜雨潇湘（端砚寒江 · 暗夜）
    case followSystem // 随系统昼夜

    public var title: String {
        switch self {
        case .xishan: return "溪山墨韵"
        case .yanyu: return "烟雨江南"
        case .xiaoxiang: return "夜雨潇湘"
        case .followSystem: return "随系统昼夜"
        }
    }
}

public enum ShanshuiMountainDensity: String, Codable, CaseIterable, Sendable {
    case mist    // 淡远云山
    case layered // 层峦水墨
    case plain   // 净素白宣

    public var title: String {
        switch self {
        case .mist: return "淡远云山"
        case .layered: return "层峦水墨"
        case .plain: return "净素白宣"
        }
    }
}

public enum TypographyMode: String, Codable, CaseIterable, Sendable {
    case songTitlePingBody // 宋标苹文（默认推荐）
    case pingFang          // 清朗苹方
    case songTi            // 雅宋书卷
    case kaiTi             // 行楷手书

    public var title: String {
        switch self {
        case .songTitlePingBody: return "宋标苹文"
        case .pingFang: return "清朗苹方"
        case .songTi: return "雅宋书卷"
        case .kaiTi: return "行楷手书"
        }
    }
}

public enum NoteFontSize: String, Codable, CaseIterable, Sendable {
    case compact
    case standard
    case large

    public var title: String {
        switch self {
        case .compact: return "小字"
        case .standard: return "标准"
        case .large: return "大字"
        }
    }

    public var cardTitleSize: CGFloat {
        switch self {
        case .compact: return 13.0
        case .standard: return 14.0
        case .large: return 15.2
        }
    }

    public var cardBodySize: CGFloat {
        switch self {
        case .compact: return 11.5
        case .standard: return 12.3
        case .large: return 13.4
        }
    }

    public var previewPointSize: CGFloat {
        cardBodySize + 3.5
    }

    public var editorPointSize: CGFloat {
        switch self {
        case .compact: return 15.0
        case .standard: return 16.5
        case .large: return 18.0
        }
    }
}

public enum SeamDisplayMode: String, Codable, CaseIterable, Sendable {
    case capsuleToTabs  // 1. 枯笔墨锋（18pt 手绘书法飞白竖墨线 · 悬停单展 · 默认推荐）
    case plumBranch     // 2. 疏枝点梅（水墨老梅疏枝 · 五瓣点梅 + 无框浮字 · 悬停单展）
    case collectorSeals // 3. 古画骑缝（故宫画缘金石散印 · 阴阳方圆错落首字 · 悬停单展）
    case inkHalo        // 4. 水晕墨章（生宣浓破淡水墨晕 · 飞墨微点晕心凝字 · 悬停单展）
    case riverSkiff     // 5. 野渡扁舟（一笺一叶乌篷微舟 · 舟上浮字船头渔火 · 悬停单展）
    case inkBadges      // 6. 分类卷章（按卷宗归拢露方印 · 点击展开对应分卷）

    public var shortTitle: String {
        switch self {
        case .capsuleToTabs: return "枯笔墨锋"
        case .plumBranch: return "疏枝点梅"
        case .collectorSeals: return "古画骑缝"
        case .inkHalo: return "水晕墨章"
        case .riverSkiff: return "野渡扁舟"
        case .inkBadges: return "分类卷章"
        }
    }

    public var settingsDesc: String {
        switch self {
        case .capsuleToTabs: return "18pt 书法飞白竖墨线\n零遮挡悬停展单笺"
        case .plumBranch: return "苍劲水墨老梅疏枝\n枝头绽梅浮题单字"
        case .collectorSeals: return "故宫画缘金石散印\n阴阳方圆错落首字"
        case .inkHalo: return "生宣浓破淡水墨晕\n飞墨微点晕心凝字"
        case .riverSkiff: return "一笺一叶乌篷微舟\n舟上浮字船头渔火"
        case .inkBadges: return "按卷宗归拢露方印\n点击即开对应分卷"
        }
    }

    public var title: String {
        switch self {
        case .capsuleToTabs: return "枯笔墨锋（书法飞白 · 悬停单展）"
        case .plumBranch: return "疏枝点梅（折枝点梅 · 悬停单展）"
        case .collectorSeals: return "古画骑缝（金石散印 · 悬停单展）"
        case .inkHalo: return "水晕墨章（破墨晕染 · 悬停单展）"
        case .riverSkiff: return "野渡扁舟（乌篷微舟 · 悬停单展）"
        case .inkBadges: return "分类卷章（按卷宗露单字印）"
        }
    }

    public var supportsSingleNotePeek: Bool {
        self != .inkBadges
    }

    public static func migrate(_ raw: String?) -> SeamDisplayMode {
        guard let raw else { return .capsuleToTabs }
        if let exact = SeamDisplayMode(rawValue: raw) { return exact }
        if raw == "bookmarkTabs" { return .plumBranch }
        return .capsuleToTabs
    }
}

/// Five configurable Chinese classical forms for single-note hover expansion (单笺悬停展开五式).
public enum NotePeekStyle: String, Codable, CaseIterable, Sendable {
    case driftingCloud // 1. 烟岚云笺（宋画舒卷流云 · 雾化无界）
    case hangingScroll // 2. 立轴花笺（乌木天杆地轴 · 八行朱丝）
    case mountainRange // 3. 远山叠嶂（以山为笺 · 峰后朱砂朝日）
    case bambooLeaf    // 4. 一叶浮竹（修竹飞叶 · 水面微澜涟漪）
    case moonBamboo    // 5. 云破满月（满月镜心 · 斜竹破框掩云）

    public var title: String {
        switch self {
        case .driftingCloud: return "烟岚云笺"
        case .hangingScroll: return "立轴花笺"
        case .mountainRange: return "远山叠嶂"
        case .bambooLeaf: return "一叶浮竹"
        case .moonBamboo: return "云破满月"
        }
    }

    public var shortTitle: String {
        switch self {
        case .driftingCloud: return "云笺"
        case .hangingScroll: return "立轴"
        case .mountainRange: return "远山"
        case .bambooLeaf: return "浮竹"
        case .moonBamboo: return "满月"
        }
    }

    public var subtitle: String {
        switch self {
        case .driftingCloud: return "宋画舒卷流云 · 雾化无界云晕"
        case .hangingScroll: return "竖幅八行朱丝 · 乌木天杆地轴"
        case .mountainRange: return "以层峦奇峰为笺 · 峰后半轮朝日"
        case .bambooLeaf: return "修竹一叶扁舟 · 水面双圈微澜"
        case .moonBamboo: return "园林满月镜心 · 斜竹破框掩云"
        }
    }
}

/// Five restrained Song-dynasty Xuan-paper & Shanshui forms for due-time reminder cards (司晨提醒五式).
public enum DueAlertStyle: String, Codable, CaseIterable, Sendable {
    case xishanFolio     // 1. 溪山司晨（乌丝四角 · 经典山水册页）
    case sundialGnomon   // 2. 日晷圭影（十二时辰圭表尺 · 宋刻赤道圆晷投日影）
    case zhusilanLetter  // 3. 朱丝尺牍（宋式八行朱丝栏 · 斜钤四字篆印）
    case sunriseMountain // 4. 破晓云山（三叠泼墨远山 · 破晓朱砂朝日）
    case slimBanner      // 5. 素简横卷（108pt 低矮紧凑横卷 · 专注编码少遮挡）

    public var title: String {
        switch self {
        case .xishanFolio: return "溪山司晨"
        case .sundialGnomon: return "日晷圭影"
        case .zhusilanLetter: return "朱丝尺牍"
        case .sunriseMountain: return "破晓云山"
        case .slimBanner: return "素简横卷"
        }
    }

    public var shortTitle: String {
        switch self {
        case .xishanFolio: return "溪山"
        case .sundialGnomon: return "日晷"
        case .zhusilanLetter: return "尺牍"
        case .sunriseMountain: return "破晓"
        case .slimBanner: return "横卷"
        }
    }

    public var subtitle: String {
        switch self {
        case .xishanFolio: return "乌丝四角折线 · 经典山水册页"
        case .sundialGnomon: return "十二时辰圭表尺 · 宋刻圆晷日影"
        case .zhusilanLetter: return "宋式八行朱丝栏 · 斜钤四字篆印"
        case .sunriseMountain: return "三叠泼墨远山 · 破晓朱砂朝日"
        case .slimBanner: return "低矮紧凑横卷条 · 专注编码零扰"
        }
    }
}

public enum SeamAnimation: String, Codable, CaseIterable, Sendable {
    case flow, breathe, ripple

    public var title: String {
        switch self {
        case .flow: return "流墨"
        case .breathe: return "吐纳"
        case .ripple: return "水纹"
        }
    }
}

public enum EdgeTriggerMode: String, Codable, CaseIterable, Sendable {
    case peekTabsClickBoard
    case hoverAndClick
    case hotkeyOnly

    public var title: String {
        switch self {
        case .peekTabsClickBoard: return "悬停单展此笺 · 点「匣」展全卷"
        case .hoverAndClick: return "悬停驻留单展（防误触延迟）"
        case .hotkeyOnly: return "仅快捷键唤出"
        }
    }

    public static func migrate(_ raw: String?) -> EdgeTriggerMode {
        guard let raw else { return .peekTabsClickBoard }
        if let exact = EdgeTriggerMode(rawValue: raw) { return exact }
        if raw == "clickOnly" { return .peekTabsClickBoard }
        return .peekTabsClickBoard
    }
}

public enum ScreenStrategy: String, Codable, CaseIterable, Sendable {
    case pinnedDisplay
    case followMouse
    case primaryDisplay

    public var title: String {
        switch self {
        case .pinnedDisplay: return "留在当前贴靠屏幕"
        case .followMouse: return "跟随鼠标所在屏幕"
        case .primaryDisplay: return "固定在主屏幕"
        }
    }
}

public struct HotKeyBinding: Codable, Equatable, Sendable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    public var label: String

    public init(keyCode: UInt32, carbonModifiers: UInt32, label: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.label = label
    }

    // Carbon kVK_Space = 49; cmdKey = 256 (1<<8), shiftKey = 512 (1<<9), optionKey = 2048 (1<<11), controlKey = 4096 (1<<12)
    public static let defaultNewNote = HotKeyBinding(
        keyCode: 49,
        carbonModifiers: 256 | 512,
        label: "⌘ ⇧ Space"
    )

    public static let defaultToggleBoard = HotKeyBinding(
        keyCode: 49,
        carbonModifiers: 4096 | 2048,
        label: "⌃ ⌥ Space"
    )
}

public enum SeamSizing {
    public static let minimumLength: Double = 200
    public static let defaultLength: Double = 360
    public static let maximumRatio: Double = 0.82
    public static let minimumWidth: Double = 2.7
    public static let defaultWidth: Double = 5.4
    public static let widthRange: ClosedRange<Double> = 2.7...16.2
    public static let defaultCountSize: Double = 9.0
    public static let countSizeRange: ClosedRange<Double> = 6...18
    public static let hoverDelayRange: ClosedRange<Int> = 60...800
    public static let slipCountRange: ClosedRange<Int> = 3...10

    public static func width(_ requested: Double) -> Double {
        guard requested.isFinite else { return defaultWidth }
        return EdgeGeometry.clamp(requested, lower: widthRange.lowerBound, upper: widthRange.upperBound)
    }

    public static func countSize(_ requested: Double) -> Double {
        guard requested.isFinite else { return defaultCountSize }
        return EdgeGeometry.clamp(requested, lower: countSizeRange.lowerBound, upper: countSizeRange.upperBound)
    }

    public static func range(edge: EdgeSide, availableSize: CGSize) -> ClosedRange<Double> {
        let side = edge.isVertical ? availableSize.height : availableSize.width
        let maximum = max(1, floor(side * maximumRatio))
        return min(minimumLength, maximum)...maximum
    }

    public static func length(_ requested: Double, edge: EdgeSide, availableSize: CGSize) -> Double {
        guard requested.isFinite else { return defaultLength }
        let r = range(edge: edge, availableSize: availableSize)
        return EdgeGeometry.clamp(requested, lower: r.lowerBound, upper: r.upperBound)
    }
}

@MainActor
public final class AppPreferences: ObservableObject {
    private let defaults: UserDefaults
    private var isLoading = false

    private enum Keys {
        static let anchor = "FuJian.anchor.v1"
        static let positionLocked = "FuJian.positionLocked.v1"
        static let screenStrategy = "FuJian.screenStrategy.v1"
        private static let seamDisplayModeV2 = "FuJian.seamDisplayMode.v2"
        static let seamDisplayMode = "FuJian.seamDisplayMode.v2"
        static let notePeekStyle = "FuJian.notePeekStyle.v1"
        static let slipMaxCount = "FuJian.slipMaxCount.v2"
        static let seamLength = "FuJian.seamLength.v1"
        static let seamWidth = "FuJian.seamWidth.v1"
        static let seamCountSize = "FuJian.seamCountSize.v1"
        static let seamAnimation = "FuJian.seamAnimation.v1"
        static let triggerMode = "FuJian.triggerMode.v2"
        static let hoverOpenDelayMs = "FuJian.hoverOpenDelayMs.v1"
        static let hideInFullscreen = "FuJian.hideInFullscreen.v1"
        static let enableDueAlertPopup = "FuJian.enableDueAlertPopup.v1"
        static let enableDueSound = "FuJian.enableDueSound.v1"
        static let dueAlertStyle = "FuJian.dueAlertStyle.v1"
        static let themeMode = "FuJian.themeMode.v1"
        static let mountainDensity = "FuJian.mountainDensity.v1"
        static let typographyMode = "FuJian.typographyMode.v1"
        static let noteFontSize = "FuJian.noteFontSize.v1"
        static let hideCompleted = "FuJian.hideCompleted.v1"
        static let newNoteHotKey = "FuJian.newNoteHotKey.v1"
        static let toggleBoardHotKey = "FuJian.toggleBoardHotKey.v1"
    }

    @Published public var anchor: EdgeAnchor {
        didSet {
            guard !isLoading, anchor != oldValue else { return }
            if let data = try? JSONEncoder().encode(anchor) {
                defaults.set(data, forKey: Keys.anchor)
            }
        }
    }

    @Published public var isPositionLocked: Bool {
        didSet { if !isLoading { defaults.set(isPositionLocked, forKey: Keys.positionLocked) } }
    }

    @Published public var screenStrategy: ScreenStrategy {
        didSet { if !isLoading { defaults.set(screenStrategy.rawValue, forKey: Keys.screenStrategy) } }
    }

    @Published public var seamDisplayMode: SeamDisplayMode {
        didSet { if !isLoading { defaults.set(seamDisplayMode.rawValue, forKey: Keys.seamDisplayMode) } }
    }

    @Published public var notePeekStyle: NotePeekStyle {
        didSet { if !isLoading { defaults.set(notePeekStyle.rawValue, forKey: Keys.notePeekStyle) } }
    }

    @Published public var slipMaxCount: Int {
        didSet {
            let clamped = min(max(slipMaxCount, SeamSizing.slipCountRange.lowerBound), SeamSizing.slipCountRange.upperBound)
            if clamped != slipMaxCount { slipMaxCount = clamped; return }
            if !isLoading { defaults.set(clamped, forKey: Keys.slipMaxCount) }
        }
    }

    @Published public var seamLength: Double {
        didSet {
            let clamped = max(SeamSizing.minimumLength, seamLength.isFinite ? seamLength : SeamSizing.defaultLength)
            if clamped != seamLength { seamLength = clamped; return }
            if !isLoading { defaults.set(clamped, forKey: Keys.seamLength) }
        }
    }

    @Published public var seamWidth: Double {
        didSet {
            let clamped = SeamSizing.width(seamWidth)
            if clamped != seamWidth { seamWidth = clamped; return }
            if !isLoading { defaults.set(clamped, forKey: Keys.seamWidth) }
        }
    }

    @Published public var seamCountSize: Double {
        didSet {
            let clamped = SeamSizing.countSize(seamCountSize)
            if clamped != seamCountSize { seamCountSize = clamped; return }
            if !isLoading { defaults.set(clamped, forKey: Keys.seamCountSize) }
        }
    }

    @Published public var seamAnimation: SeamAnimation {
        didSet { if !isLoading { defaults.set(seamAnimation.rawValue, forKey: Keys.seamAnimation) } }
    }

    @Published public var triggerMode: EdgeTriggerMode {
        didSet { if !isLoading { defaults.set(triggerMode.rawValue, forKey: Keys.triggerMode) } }
    }

    @Published public var hoverOpenDelayMs: Int {
        didSet {
            let clamped = min(max(hoverOpenDelayMs, SeamSizing.hoverDelayRange.lowerBound), SeamSizing.hoverDelayRange.upperBound)
            if clamped != hoverOpenDelayMs { hoverOpenDelayMs = clamped; return }
            if !isLoading { defaults.set(clamped, forKey: Keys.hoverOpenDelayMs) }
        }
    }

    @Published public var hideInFullscreenApps: Bool {
        didSet { if !isLoading { defaults.set(hideInFullscreenApps, forKey: Keys.hideInFullscreen) } }
    }

    @Published public var enableDueAlertPopup: Bool {
        didSet { if !isLoading { defaults.set(enableDueAlertPopup, forKey: Keys.enableDueAlertPopup) } }
    }

    @Published public var enableDueSound: Bool {
        didSet { if !isLoading { defaults.set(enableDueSound, forKey: Keys.enableDueSound) } }
    }

    @Published public var dueAlertStyle: DueAlertStyle {
        didSet { if !isLoading { defaults.set(dueAlertStyle.rawValue, forKey: Keys.dueAlertStyle) } }
    }

    @Published public var themeMode: ShanshuiThemeMode {
        didSet { if !isLoading { defaults.set(themeMode.rawValue, forKey: Keys.themeMode) } }
    }

    @Published public var mountainDensity: ShanshuiMountainDensity {
        didSet { if !isLoading { defaults.set(mountainDensity.rawValue, forKey: Keys.mountainDensity) } }
    }

    @Published public var typographyMode: TypographyMode {
        didSet { if !isLoading { defaults.set(typographyMode.rawValue, forKey: Keys.typographyMode) } }
    }

    @Published public var noteFontSize: NoteFontSize {
        didSet { if !isLoading { defaults.set(noteFontSize.rawValue, forKey: Keys.noteFontSize) } }
    }

    @Published public var hideCompletedOnBoard: Bool {
        didSet { if !isLoading { defaults.set(hideCompletedOnBoard, forKey: Keys.hideCompleted) } }
    }

    @Published public var newNoteHotKey: HotKeyBinding {
        didSet {
            if !isLoading, let data = try? JSONEncoder().encode(newNoteHotKey) {
                defaults.set(data, forKey: Keys.newNoteHotKey)
            }
        }
    }

    @Published public var toggleBoardHotKey: HotKeyBinding {
        didSet {
            if !isLoading, let data = try? JSONEncoder().encode(toggleBoardHotKey) {
                defaults.set(data, forKey: Keys.toggleBoardHotKey)
            }
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isLoading = true

        if let data = defaults.data(forKey: Keys.anchor),
           let decoded = try? JSONDecoder().decode(EdgeAnchor.self, from: data) {
            anchor = decoded
        } else {
            anchor = EdgeAnchor(edge: .left, fraction: 0.5)
        }

        isPositionLocked = defaults.bool(forKey: Keys.positionLocked)
        screenStrategy = defaults.string(forKey: Keys.screenStrategy)
            .flatMap(ScreenStrategy.init(rawValue:)) ?? .pinnedDisplay
        seamDisplayMode = SeamDisplayMode.migrate(defaults.string(forKey: Keys.seamDisplayMode))
        notePeekStyle = defaults.string(forKey: Keys.notePeekStyle)
            .flatMap(NotePeekStyle.init(rawValue:)) ?? .driftingCloud

        let rawSlips = defaults.object(forKey: Keys.slipMaxCount) as? Int ?? 6
        slipMaxCount = min(max(rawSlips, SeamSizing.slipCountRange.lowerBound), SeamSizing.slipCountRange.upperBound)

        let rawLength = (defaults.object(forKey: Keys.seamLength) as? NSNumber)?.doubleValue ?? SeamSizing.defaultLength
        seamLength = max(SeamSizing.minimumLength, rawLength.isFinite ? rawLength : SeamSizing.defaultLength)

        let rawWidth = (defaults.object(forKey: Keys.seamWidth) as? NSNumber)?.doubleValue ?? SeamSizing.defaultWidth
        seamWidth = SeamSizing.width(rawWidth)

        let rawCountSize = (defaults.object(forKey: Keys.seamCountSize) as? NSNumber)?.doubleValue ?? SeamSizing.defaultCountSize
        seamCountSize = SeamSizing.countSize(rawCountSize)

        seamAnimation = defaults.string(forKey: Keys.seamAnimation)
            .flatMap(SeamAnimation.init(rawValue:)) ?? .flow
        triggerMode = EdgeTriggerMode.migrate(defaults.string(forKey: Keys.triggerMode))

        let rawDelay = defaults.object(forKey: Keys.hoverOpenDelayMs) as? Int ?? 220
        hoverOpenDelayMs = min(max(rawDelay, SeamSizing.hoverDelayRange.lowerBound), SeamSizing.hoverDelayRange.upperBound)

        hideInFullscreenApps = defaults.bool(forKey: Keys.hideInFullscreen)
        enableDueAlertPopup = (defaults.object(forKey: Keys.enableDueAlertPopup) as? Bool) ?? true
        enableDueSound = (defaults.object(forKey: Keys.enableDueSound) as? Bool) ?? true
        dueAlertStyle = defaults.string(forKey: Keys.dueAlertStyle)
            .flatMap(DueAlertStyle.init(rawValue:)) ?? .xishanFolio
        themeMode = defaults.string(forKey: Keys.themeMode)
            .flatMap(ShanshuiThemeMode.init(rawValue:)) ?? .xishan
        mountainDensity = defaults.string(forKey: Keys.mountainDensity)
            .flatMap(ShanshuiMountainDensity.init(rawValue:)) ?? .layered
        typographyMode = defaults.string(forKey: Keys.typographyMode)
            .flatMap(TypographyMode.init(rawValue:)) ?? .songTitlePingBody
        noteFontSize = defaults.string(forKey: Keys.noteFontSize)
            .flatMap(NoteFontSize.init(rawValue:)) ?? .standard
        hideCompletedOnBoard = defaults.bool(forKey: Keys.hideCompleted)

        if let data = defaults.data(forKey: Keys.newNoteHotKey),
           let decoded = try? JSONDecoder().decode(HotKeyBinding.self, from: data) {
            newNoteHotKey = decoded
        } else {
            newNoteHotKey = .defaultNewNote
        }

        if let data = defaults.data(forKey: Keys.toggleBoardHotKey),
           let decoded = try? JSONDecoder().decode(HotKeyBinding.self, from: data) {
            toggleBoardHotKey = decoded
        } else {
            toggleBoardHotKey = .defaultToggleBoard
        }

        isLoading = false
    }

    public func setEdgeSide(_ side: EdgeSide) {
        guard anchor.edge != side else { return }
        var next = anchor
        next.edge = side
        anchor = next
    }

    public func setEdgeFraction(_ fraction: CGFloat) {
        let clamped = EdgeGeometry.clamp(fraction, lower: 0.08, upper: 0.92)
        guard abs(anchor.fraction - clamped) > 0.001 else { return }
        var next = anchor
        next.fraction = clamped
        anchor = next
    }

    public func resetSeamDimensions() {
        seamLength = SeamSizing.defaultLength
        seamWidth = SeamSizing.defaultWidth
        seamCountSize = SeamSizing.defaultCountSize
    }
}
