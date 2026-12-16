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
    let tabFillHex: UInt32     // 贴边书耳设色宣纸底（层次分明的宋画矿物淡彩）
    let capsuleHex: UInt32     // 静默玉筹条色粒（墨分五色与山水矿物色）
    let brushStartHex: UInt32
    let brushMidHex: UInt32
    let borderHex: UInt32

    var background: Color { Color(hex: backgroundHex) }
    var tabFill: Color { Color(hex: tabFillHex) }
    var capsuleColor: Color { Color(hex: capsuleHex) }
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
            return CardWashStyle(backgroundHex: 0x1D2224, tabFillHex: 0x252B2E, capsuleHex: 0xB8C2C4, brushStartHex: 0xB8C2C4, brushMidHex: 0x566163, borderHex: 0x394347)
        case (true, _, .yuanshan):
            return CardWashStyle(backgroundHex: 0x1E2528, tabFillHex: 0x243138, capsuleHex: 0x76A2B5, brushStartHex: 0x7FA1B0, brushMidHex: 0x3E535C, borderHex: 0x374A54)
        case (true, _, .huaqing):
            return CardWashStyle(backgroundHex: 0x1C2429, tabFillHex: 0x20313D, capsuleHex: 0x5B96BA, brushStartHex: 0x6C98B3, brushMidHex: 0x385161, borderHex: 0x334D5E)
        case (true, _, .shilv):
            return CardWashStyle(backgroundHex: 0x1C2522, tabFillHex: 0x21342C, capsuleHex: 0x63A388, brushStartHex: 0x709E8B, brushMidHex: 0x395449, borderHex: 0x334F43)
        case (true, _, .qianjiang):
            return CardWashStyle(backgroundHex: 0x24211F, tabFillHex: 0x332924, capsuleHex: 0xC28B72, brushStartHex: 0xB08F80, brushMidHex: 0x594840, borderHex: 0x4D3E36)
        case (true, _, .sumo):
            return CardWashStyle(backgroundHex: 0x202426, tabFillHex: 0x2B2A33, capsuleHex: 0x958FAD, brushStartHex: 0x9BA4A6, brushMidHex: 0x4C5354, borderHex: 0x3E3D4A)

        // 烟雨江南（湿宣青黛）
        case (false, .yanyu, .nongmo):
            return CardWashStyle(backgroundHex: 0xF6F9F8, tabFillHex: 0xEEF2F0, capsuleHex: 0x2D3E40, brushStartHex: 0x213234, brushMidHex: 0x687D7F, borderHex: 0xC4D2D1)
        case (false, .yanyu, .yuanshan):
            return CardWashStyle(backgroundHex: 0xEDF3F2, tabFillHex: 0xDCE9E8, capsuleHex: 0x467378, brushStartHex: 0x3E5E61, brushMidHex: 0x7F9FA2, borderHex: 0xB7CECC)
        case (false, .yanyu, .huaqing):
            return CardWashStyle(backgroundHex: 0xEAF1F4, tabFillHex: 0xD3E4EC, capsuleHex: 0x346982, brushStartHex: 0x315769, brushMidHex: 0x739BAE, borderHex: 0xAFC9D6)
        case (false, .yanyu, .shilv):
            return CardWashStyle(backgroundHex: 0xECF3EE, tabFillHex: 0xD7E8DC, capsuleHex: 0x437A62, brushStartHex: 0x3F6655, brushMidHex: 0x7FA695, borderHex: 0xB3CEBC)
        case (false, .yanyu, .qianjiang):
            return CardWashStyle(backgroundHex: 0xF3F0EC, tabFillHex: 0xECDFD3, capsuleHex: 0x94644E, brushStartHex: 0x6E554B, brushMidHex: 0xA68E84, borderHex: 0xD4C2B2)
        case (false, .yanyu, .sumo):
            return CardWashStyle(backgroundHex: 0xF2F5F4, tabFillHex: 0xE2E3EA, capsuleHex: 0x676B82, brushStartHex: 0x4B595A, brushMidHex: 0x8B9A9B, borderHex: 0xC5C7D4)

        // 溪山墨韵（默认 · 净皮生宣矿物淡彩）
        case (false, _, .nongmo):
            return CardWashStyle(backgroundHex: 0xFAF9F5, tabFillHex: 0xF5F2E8, capsuleHex: 0x30363A, brushStartHex: 0x23282B, brushMidHex: 0x6E767A, borderHex: 0xD5D0C3)
        case (false, _, .yuanshan):
            return CardWashStyle(backgroundHex: 0xF4F6F6, tabFillHex: 0xDFE8EC, capsuleHex: 0x52707D, brushStartHex: 0x495861, brushMidHex: 0x8A99A1, borderHex: 0xBCCCD3)
        case (false, _, .huaqing):
            return CardWashStyle(backgroundHex: 0xF0F4F6, tabFillHex: 0xD6E6EF, capsuleHex: 0x356B88, brushStartHex: 0x36586B, brushMidHex: 0x7BA0B3, borderHex: 0xB0C9D8)
        case (false, _, .shilv):
            return CardWashStyle(backgroundHex: 0xF1F5F2, tabFillHex: 0xDCEADF, capsuleHex: 0x487D64, brushStartHex: 0x45695B, brushMidHex: 0x85A89A, borderHex: 0xB6CEBC)
        case (false, _, .qianjiang):
            return CardWashStyle(backgroundHex: 0xF7F3EE, tabFillHex: 0xF0E1D1, capsuleHex: 0x9C6349, brushStartHex: 0x755648, brushMidHex: 0xB09486, borderHex: 0xD9C2AC)
        case (false, _, .sumo):
            return CardWashStyle(backgroundHex: 0xF4F4F3, tabFillHex: 0xE5E3EC, capsuleHex: 0x6F6A82, brushStartHex: 0x525659, brushMidHex: 0x94999C, borderHex: 0xC8C5D4)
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
