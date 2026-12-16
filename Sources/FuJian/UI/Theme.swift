import AppKit
import FuJianCore
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

struct CardWashStyle: Equatable, Sendable {
    let backgroundHex: UInt32
    let brushStartHex: UInt32
    let brushMidHex: UInt32
    let borderHex: UInt32

    var background: Color { Color(hex: backgroundHex) }
    var brushStart: Color { Color(hex: brushStartHex) }
    var brushMid: Color { Color(hex: brushMidHex) }
    var border: Color { Color(hex: borderHex) }
    var nsBackground: NSColor { NSColor(hex: backgroundHex) }
    var nsBrushStart: NSColor { NSColor(hex: brushStartHex) }
}

/// Complete Five-Shades-of-Ink + Cinnabar Seal palette for a Shanshui landscape theme.
struct ShanshuiPalette: Equatable, Sendable {
    let mode: ShanshuiThemeMode
    let isDark: Bool

    let boardHex: UInt32
    let boardOpacity: Double
    let boardBorderHex: UInt32
    let boardBorderOpacity: Double
    let wusilanOpacity: Double
    let mountainHex: UInt32

    let inkJiaoHex: UInt32   // 焦墨（主标题）
    let inkNongHex: UInt32   // 浓墨（正文）
    let inkDanHex: UInt32    // 淡墨（注脚）
    let inkQingHex: UInt32   // 清墨（界格与弱化）
    let sealRedHex: UInt32   // 西泠朱砂（唯一高亮点睛）

    let pillBgHex: UInt32
    let pillActiveBgHex: UInt32
    let pillActiveTextHex: UInt32
    let seamBgHex: UInt32
    let shadowHex: UInt32

    var boardBackground: Color { Color(hex: boardHex, opacity: boardOpacity) }
    var boardBorder: Color { Color(hex: boardBorderHex, opacity: boardBorderOpacity) }
    var wusilanLine: Color { Color(hex: boardBorderHex, opacity: wusilanOpacity) }
    var mountainInk: Color { Color(hex: mountainHex) }

    var inkJiao: Color { Color(hex: inkJiaoHex) }
    var inkNong: Color { Color(hex: inkNongHex) }
    var inkDan: Color { Color(hex: inkDanHex) }
    var inkQing: Color { Color(hex: inkQingHex) }
    var sealRed: Color { Color(hex: sealRedHex) }
    var sealRedWash: Color { Color(hex: sealRedHex, opacity: isDark ? 0.16 : 0.09) }
    var inkWash: Color { Color(hex: boardBorderHex, opacity: isDark ? 0.12 : 0.065) }

    var pillBg: Color { Color(hex: pillBgHex, opacity: 0.88) }
    var pillActiveBg: Color { Color(hex: pillActiveBgHex) }
    var pillActiveText: Color { Color(hex: pillActiveTextHex) }
    var seamBg: Color { Color(hex: seamBgHex, opacity: 0.96) }
    var shadow: Color { Color(hex: shadowHex) }

    var nsInkJiao: NSColor { NSColor(hex: inkJiaoHex) }
    var nsInkNong: NSColor { NSColor(hex: inkNongHex) }
    var nsInkDan: NSColor { NSColor(hex: inkDanHex) }
    var nsSealRed: NSColor { NSColor(hex: sealRedHex) }

    func cardStyle(for color: NoteColor) -> CardWashStyle {
        switch (isDark, mode, color) {
        // 夜雨潇湘（端砚暗夜水墨 · 零金色）
        case (true, _, .nongmo):
            return CardWashStyle(backgroundHex: 0x1D2224, brushStartHex: 0xB8C2C4, brushMidHex: 0x566163, borderHex: 0x2E3639)
        case (true, _, .yuanshan):
            return CardWashStyle(backgroundHex: 0x1E2528, brushStartHex: 0x7FA1B0, brushMidHex: 0x3E535C, borderHex: 0x2E3B41)
        case (true, _, .huaqing):
            return CardWashStyle(backgroundHex: 0x1C2429, brushStartHex: 0x6C98B3, brushMidHex: 0x385161, borderHex: 0x2C3B45)
        case (true, _, .shilv):
            return CardWashStyle(backgroundHex: 0x1C2522, brushStartHex: 0x709E8B, brushMidHex: 0x395449, borderHex: 0x2B3D36)
        case (true, _, .qianjiang):
            return CardWashStyle(backgroundHex: 0x24211F, brushStartHex: 0xB08F80, brushMidHex: 0x594840, borderHex: 0x3B3430)
        case (true, _, .sumo):
            return CardWashStyle(backgroundHex: 0x202426, brushStartHex: 0x9BA4A6, brushMidHex: 0x4C5354, borderHex: 0x32383B)

        // 烟雨江南（湿宣青黛）
        case (false, .yanyu, .nongmo):
            return CardWashStyle(backgroundHex: 0xF6F9F8, brushStartHex: 0x213234, brushMidHex: 0x687D7F, borderHex: 0xD1DCDC)
        case (false, .yanyu, .yuanshan):
            return CardWashStyle(backgroundHex: 0xEDF3F2, brushStartHex: 0x3E5E61, brushMidHex: 0x7F9FA2, borderHex: 0xC6D8D7)
        case (false, .yanyu, .huaqing):
            return CardWashStyle(backgroundHex: 0xEAF1F4, brushStartHex: 0x315769, brushMidHex: 0x739BAE, borderHex: 0xC2D6DF)
        case (false, .yanyu, .shilv):
            return CardWashStyle(backgroundHex: 0xECF3EE, brushStartHex: 0x3F6655, brushMidHex: 0x7FA695, borderHex: 0xC4D9CE)
        case (false, .yanyu, .qianjiang):
            return CardWashStyle(backgroundHex: 0xF3F0EC, brushStartHex: 0x6E554B, brushMidHex: 0xA68E84, borderHex: 0xDDD4CC)
        case (false, .yanyu, .sumo):
            return CardWashStyle(backgroundHex: 0xF2F5F4, brushStartHex: 0x4B595A, brushMidHex: 0x8B9A9B, borderHex: 0xD2DCDB)

        // 溪山墨韵（默认 · 净皮生宣水墨）
        case (false, _, .nongmo):
            return CardWashStyle(backgroundHex: 0xFAF9F5, brushStartHex: 0x23282B, brushMidHex: 0x6E767A, borderHex: 0xDFDDD4)
        case (false, _, .yuanshan):
            return CardWashStyle(backgroundHex: 0xF4F6F6, brushStartHex: 0x495861, brushMidHex: 0x8A99A1, borderHex: 0xD5DCDF)
        case (false, _, .huaqing):
            return CardWashStyle(backgroundHex: 0xF0F4F6, brushStartHex: 0x36586B, brushMidHex: 0x7BA0B3, borderHex: 0xCCDCE3)
        case (false, _, .shilv):
            return CardWashStyle(backgroundHex: 0xF1F5F2, brushStartHex: 0x45695B, brushMidHex: 0x85A89A, borderHex: 0xCEE0D7)
        case (false, _, .qianjiang):
            return CardWashStyle(backgroundHex: 0xF7F3EE, brushStartHex: 0x755648, brushMidHex: 0xB09486, borderHex: 0xE3D7CD)
        case (false, _, .sumo):
            return CardWashStyle(backgroundHex: 0xF4F4F3, brushStartHex: 0x525659, brushMidHex: 0x94999C, borderHex: 0xDADBD9)
        }
    }

    static let xishan = ShanshuiPalette(
        mode: .xishan,
        isDark: false,
        boardHex: 0xF7F6F1,
        boardOpacity: 0.93,
        boardBorderHex: 0x2A3034,
        boardBorderOpacity: 0.22,
        wusilanOpacity: 0.11,
        mountainHex: 0x2B3236,
        inkJiaoHex: 0x191C1D,
        inkNongHex: 0x2E3336,
        inkDanHex: 0x666E73,
        inkQingHex: 0x969E9F,
        sealRedHex: 0xB53826,
        pillBgHex: 0xEBEAE3,
        pillActiveBgHex: 0x23282B,
        pillActiveTextHex: 0xF7F6F1,
        seamBgHex: 0xFAF9F5,
        shadowHex: 0x1B2022
    )

    static let yanyu = ShanshuiPalette(
        mode: .yanyu,
        isDark: false,
        boardHex: 0xF1F5F4,
        boardOpacity: 0.93,
        boardBorderHex: 0x2A4446,
        boardBorderOpacity: 0.24,
        wusilanOpacity: 0.12,
        mountainHex: 0x23383B,
        inkJiaoHex: 0x162223,
        inkNongHex: 0x2A3B3C,
        inkDanHex: 0x586E70,
        inkQingHex: 0x859B9C,
        sealRedHex: 0xAE3A2B,
        pillBgHex: 0xE0E9E7,
        pillActiveBgHex: 0x213739,
        pillActiveTextHex: 0xF2F6F5,
        seamBgHex: 0xF4F7F6,
        shadowHex: 0x162426
    )

    static let xiaoxiang = ShanshuiPalette(
        mode: .xiaoxiang,
        isDark: true,
        boardHex: 0x161A1C,
        boardOpacity: 0.93,
        boardBorderHex: 0xA5B4B8,
        boardBorderOpacity: 0.22,
        wusilanOpacity: 0.10,
        mountainHex: 0x9FB2B8,
        inkJiaoHex: 0xECEFED,
        inkNongHex: 0xC8CFCE,
        inkDanHex: 0x8A9496,
        inkQingHex: 0x5B6568,
        sealRedHex: 0xCC4B39,
        pillBgHex: 0x22282B,
        pillActiveBgHex: 0xDCE2E1,
        pillActiveTextHex: 0x15191B,
        seamBgHex: 0x181D1F,
        shadowHex: 0x050708
    )

    static func resolve(_ mode: ShanshuiThemeMode, systemIsDark: Bool = false) -> ShanshuiPalette {
        switch mode {
        case .xishan: return .xishan
        case .yanyu: return .yanyu
        case .xiaoxiang: return .xiaoxiang
        case .followSystem: return systemIsDark ? .xiaoxiang : .xishan
        }
    }

    @MainActor
    static func current(for mode: ShanshuiThemeMode) -> ShanshuiPalette {
        let isDark = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return resolve(mode, systemIsDark: isDark)
    }
}

private struct ShanshuiPaletteKey: EnvironmentKey {
    static let defaultValue: ShanshuiPalette = .xishan
}

extension EnvironmentValues {
    var shanshuiPalette: ShanshuiPalette {
        get { self[ShanshuiPaletteKey.self] }
        set { self[ShanshuiPaletteKey.self] = newValue }
    }
}

enum Theme {
    static let spring = Animation.spring(response: 0.36, dampingFraction: 0.84)
    static let quickSpring = Animation.spring(response: 0.22, dampingFraction: 0.82)
}

enum DateText {
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.unitsStyle = .short
        formatter.dateTimeStyle = .named
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    static func relative(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "刚刚" }
        if interval < 60 * 60 * 24 * 7 {
            return relativeFormatter.localizedString(for: date, relativeTo: Date())
        }
        if Calendar.current.isDateInYesterday(date) { return "昨天" }
        return dayFormatter.string(from: date)
    }

    static func dueShort(_ date: Date, isCompleted: Bool = false) -> String {
        if !isCompleted && date <= Date() { return "已逾时" }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "今日 \(timeFormatter.string(from: date))"
        }
        if calendar.isDateInTomorrow(date) {
            return "明日 \(timeFormatter.string(from: date))"
        }
        return "\(dayFormatter.string(from: date)) \(timeFormatter.string(from: date))"
    }

    static func dueFull(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return "今日 \(timeFormatter.string(from: date))"
        }
        if calendar.isDateInTomorrow(date) {
            return "明日 \(timeFormatter.string(from: date))"
        }
        if calendar.isDateInYesterday(date) {
            return "昨日 \(timeFormatter.string(from: date))"
        }
        return "\(dayFormatter.string(from: date)) \(timeFormatter.string(from: date))"
    }
}
