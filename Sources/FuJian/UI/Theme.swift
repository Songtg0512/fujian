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

/// Full-suite UI copy lexicon that transforms tone & terminology across Shanshui, Kawaii Sticker, and Pop Manga worlds.
struct StyleCopy: Equatable, Sendable {
    let brandBadge: String
    let settingsTitle: String
    let settingsSubtitle: String
    let boardTitle: String
    let newNoteButton: String
    let newNoteShort: String
    let openBoardButton: String
    let closeBoardButton: String
    let closeShort: String
    let settingsShort: String
    let completeAction: String
    let completedLabel: String
    let uncompleteAction: String
    let pinBadge: String
    let pinAction: String
    let unpinAction: String
    let hideCompletedLabel: String
    let hiddenCompletedLabel: String
    let clearCompletedPrefix: String
    let newGroupButton: String
    let groupSuffix: String
    let allGroupsTab: String
    let completedTab: String
    let emptyBoardActive: String
    let emptyBoardCompleted: String
    let emptyCardPrompt: String
    let editorPlaceholderTitle: String
    let editorPlaceholderHint: String
    let colorPickerLabel: String
    let dueButtonIdle: String
    let duePickerBadge: String
    let duePickerTitle: String
    let dueTimeSectionTitle: String
    let dueConfirmButton: String
    let dueClearButton: String
    let dueAlertPrefix: String
    let dueAlertCompleteButton: String
    let dueAlertAckButton: String
    let toastCompletedHeadline: String
    let toastDeletedHeadline: String
    let noteUnit: String
    let groupUnit: String

    static let shanshui = StyleCopy(
        brandBadge: "浮笺",
        settingsTitle: "偏好规制",
        settingsSubtitle: "一笺山水 · 顺手合度",
        boardTitle: "山水笺匣 · 全局总览",
        newNoteButton: "＋ 研墨题新笺",
        newNoteShort: "研墨题笺",
        openBoardButton: "展卷总览全匣",
        closeBoardButton: "收起山水笺匣",
        closeShort: "收卷",
        settingsShort: "规制",
        completeAction: "落印已毕",
        completedLabel: "已毕",
        uncompleteAction: "撤回为待办",
        pinBadge: "镇纸",
        pinAction: "镇纸置顶",
        unpinAction: "撤去镇纸置顶",
        hideCompletedLabel: "隐去已毕",
        hiddenCompletedLabel: "✓ 已隐去已毕",
        clearCompletedPrefix: "清理已毕",
        newGroupButton: "+ 新立卷宗",
        groupSuffix: "卷",
        allGroupsTab: "全卷",
        completedTab: "已毕",
        emptyBoardActive: "空山新雨，一笺未题",
        emptyBoardCompleted: "尚无已毕归卷之笺",
        emptyCardPrompt: "轻点宣笺，研墨题写…",
        editorPlaceholderTitle: "首行题名，落笔生宣…",
        editorPlaceholderHint: "支持直接选择上方卷宗，亦可在文中书写 #卷名 归类",
        colorPickerLabel: "设色",
        dueButtonIdle: "提醒时辰",
        duePickerBadge: "司晨",
        duePickerTitle: "约定提醒时辰",
        dueTimeSectionTitle: "更漏定刻",
        dueConfirmButton: "落印定约",
        dueClearButton: "撤去提醒",
        dueAlertPrefix: "司晨响笺",
        dueAlertCompleteButton: "✓ 记为已毕",
        dueAlertAckButton: "知悉",
        toastCompletedHeadline: "已落印「已毕」归档",
        toastDeletedHeadline: "已移除一页宣笺",
        noteUnit: "笺",
        groupUnit: "卷"
    )

    static let kawaii = StyleCopy(
        brandBadge: "浮笺",
        settingsTitle: "手账偏好",
        settingsSubtitle: "萌宠贴纸 · 元气桌面",
        boardTitle: "萌宠手账匣 · 全部便签",
        newNoteButton: "＋ 记一笔手账",
        newNoteShort: "记一笔",
        openBoardButton: "打开手账总览",
        closeBoardButton: "收起手账总览",
        closeShort: "收起",
        settingsShort: "设置",
        completeAction: "搞定!",
        completedLabel: "已搞定",
        uncompleteAction: "恢复为待办",
        pinBadge: "置顶",
        pinAction: "贴纸置顶",
        unpinAction: "取消贴纸置顶",
        hideCompletedLabel: "隐藏已搞定",
        hiddenCompletedLabel: "✓ 已隐藏搞定",
        clearCompletedPrefix: "清空已搞定",
        newGroupButton: "+ 新建贴纸组",
        groupSuffix: "",
        allGroupsTab: "全部",
        completedTab: "已搞定",
        emptyBoardActive: "手账本还是空的，快贴上第一张小便签吧～",
        emptyBoardCompleted: "还没有已搞定的手账贴纸哦",
        emptyCardPrompt: "点这里记下今天的小灵感…",
        editorPlaceholderTitle: "第一行写标题，记下今天的小美好…",
        editorPlaceholderHint: "可在上方切换分类贴纸，或在正文输入 #标签 自动归类",
        colorPickerLabel: "贴纸色",
        dueButtonIdle: "设个闹钟",
        duePickerBadge: "闹钟",
        duePickerTitle: "设定提醒时间",
        dueTimeSectionTitle: "提醒时刻",
        dueConfirmButton: "定好闹钟!",
        dueClearButton: "取消提醒",
        dueAlertPrefix: "叮当提醒",
        dueAlertCompleteButton: "✓ 搞定啦!",
        dueAlertAckButton: "知道啦",
        toastCompletedHeadline: "太棒啦！已盖章「搞定」",
        toastDeletedHeadline: "已撕下一张手账贴纸",
        noteUnit: "张",
        groupUnit: "组"
    )

    static let manga = StyleCopy(
        brandBadge: "FUJIAN!",
        settingsTitle: "漫格设定",
        settingsSubtitle: "热血分镜 · 高能桌面",
        boardTitle: "次元漫格匣 · 全部分镜",
        newNoteButton: "＋ 新建漫格!",
        newNoteShort: "新分镜!",
        openBoardButton: "展开全部分镜",
        closeBoardButton: "收起漫格总览",
        closeShort: "收起",
        settingsShort: "设定",
        completeAction: "★ 搞定!",
        completedLabel: "★ K.O.!",
        uncompleteAction: "重开此任务",
        pinBadge: "TOP!",
        pinAction: "主线置顶",
        unpinAction: "取消主线置顶",
        hideCompletedLabel: "隐藏 K.O.",
        hiddenCompletedLabel: "✓ 已隐藏 K.O.",
        clearCompletedPrefix: "清空 K.O.",
        newGroupButton: "+ 新建分镜卷",
        groupSuffix: "",
        allGroupsTab: "全分镜",
        completedTab: "K.O.完结",
        emptyBoardActive: "原稿空白待命！快开启第一格主线任务吧！",
        emptyBoardCompleted: "暂无已 K.O. 的完结分镜",
        emptyCardPrompt: "点击分镜框，写下你的主线任务！",
        editorPlaceholderTitle: "第一行写分镜标题，开启今日高能主线！",
        editorPlaceholderHint: "可在上方切换分镜分类，或在正文输入 #标签 自动归档",
        colorPickerLabel: "网点色",
        dueButtonIdle: "定时警报",
        duePickerBadge: "TIME!",
        duePickerTitle: "锁定任务提醒时刻",
        dueTimeSectionTitle: "精准时刻",
        dueConfirmButton: "确认锁定!",
        dueClearButton: "解除警报",
        dueAlertPrefix: "高能提醒!",
        dueAlertCompleteButton: "★ K.O. 搞定!",
        dueAlertAckButton: "收到!",
        toastCompletedHeadline: "★ K.O.! 任务已完结归档",
        toastDeletedHeadline: "已移除一格漫画分镜",
        noteUnit: "格",
        groupUnit: "卷"
    )
}

/// Complete Five-Shades-of-Ink + Cartoon/Anime multi-world palette.
struct ShanshuiPalette: Equatable, Sendable {
    var visualStyle: VisualStyle = .shanshui
    var animeMode: AnimeThemeMode = .kawaii
    let mode: ShanshuiThemeMode
    let isDark: Bool

    let boardHex: UInt32
    let boardOpacity: Double
    let boardBorderHex: UInt32
    let boardBorderOpacity: Double
    let wusilanOpacity: Double
    let mountainHex: UInt32

    let inkJiaoHex: UInt32   // 主标题色
    let inkNongHex: UInt32   // 正文色
    let inkDanHex: UInt32    // 次级注脚色
    let inkQingHex: UInt32   // 弱化提示色
    let sealRedHex: UInt32   // 核心点睛强调色（西泠朱砂 / 草莓粉 / 漫画绯红）

    let pillBgHex: UInt32
    let pillActiveBgHex: UInt32
    let pillActiveTextHex: UInt32
    let seamBgHex: UInt32
    let shadowHex: UInt32

    var isAnime: Bool { visualStyle == .anime }
    var isKawaii: Bool { visualStyle == .anime && animeMode == .kawaii }
    var isManga: Bool { visualStyle == .anime && animeMode == .manga }

    var copy: StyleCopy {
        switch visualStyle {
        case .shanshui: return .shanshui
        case .anime: return animeMode == .manga ? .manga : .kawaii
        }
    }

    var cardCornerRadius: CGFloat {
        if isKawaii { return 18 }
        if isManga { return 11 }
        return 11
    }

    var containerCornerRadius: CGFloat {
        if isKawaii { return 20 }
        if isManga { return 12 }
        return 13
    }

    var strokeWidth: CGFloat {
        if isManga { return 2.2 }
        if isKawaii { return 1.5 }
        return 1.0
    }

    var boardBackground: Color { Color(hex: boardHex, opacity: boardOpacity) }
    var boardBorder: Color { Color(hex: boardBorderHex, opacity: boardBorderOpacity) }
    var wusilanLine: Color { Color(hex: boardBorderHex, opacity: wusilanOpacity) }
    var mountainInk: Color { Color(hex: mountainHex) }

    var inkJiao: Color { Color(hex: inkJiaoHex) }
    var inkNong: Color { Color(hex: inkNongHex) }
    var inkDan: Color { Color(hex: inkDanHex) }
    var inkQing: Color { Color(hex: inkQingHex) }
    var sealRed: Color { Color(hex: sealRedHex) }
    var sealRedWash: Color { Color(hex: sealRedHex, opacity: isDark ? 0.16 : (isAnime ? 0.14 : 0.09)) }
    var inkWash: Color { Color(hex: isKawaii ? 0xFFE6EE : (isManga ? 0xEFEAD8 : boardBorderHex), opacity: isKawaii ? 0.72 : (isManga ? 0.85 : (isDark ? 0.12 : 0.065))) }

    var pillBg: Color { Color(hex: pillBgHex, opacity: isAnime ? 0.96 : 0.88) }
    var pillActiveBg: Color { Color(hex: pillActiveBgHex) }
    var pillActiveText: Color { Color(hex: pillActiveTextHex) }
    var seamBg: Color { Color(hex: seamBgHex, opacity: 0.98) }
    var shadow: Color { Color(hex: shadowHex) }

    var nsInkJiao: NSColor { NSColor(hex: inkJiaoHex) }
    var nsInkNong: NSColor { NSColor(hex: inkNongHex) }
    var nsInkDan: NSColor { NSColor(hex: inkDanHex) }
    var nsSealRed: NSColor { NSColor(hex: sealRedHex) }

    func groupName(_ group: TagGroup) -> String {
        group.displayName(for: visualStyle, animeMode: animeMode)
    }

    func groupSeal(_ group: TagGroup) -> String {
        group.displaySeal(for: visualStyle, animeMode: animeMode)
    }

    func cardStyle(for color: NoteColor) -> CardWashStyle {
        if isKawaii {
            switch color {
            case .nongmo: // 焦糖可可
                return CardWashStyle(backgroundHex: 0xFFFDF8, tabFillHex: 0xF7EDE2, capsuleHex: 0x8D6E63, brushStartHex: 0xA47E6F, brushMidHex: 0xD7BFA8, borderHex: 0xEAD4C0)
            case .yuanshan: // 晴空奶蓝
                return CardWashStyle(backgroundHex: 0xF8FCFF, tabFillHex: 0xDFF2FF, capsuleHex: 0x56B4E9, brushStartHex: 0x5AB9EA, brushMidHex: 0xA8DCFA, borderHex: 0xBDE3FA)
            case .huaqing: // 海盐汽水
                return CardWashStyle(backgroundHex: 0xF6FBFF, tabFillHex: 0xD8ECFF, capsuleHex: 0x4A90E2, brushStartHex: 0x5B9BF0, brushMidHex: 0xA4C8FA, borderHex: 0xB8D6FA)
            case .shilv: // 薄荷抹茶
                return CardWashStyle(backgroundHex: 0xF7FDF9, tabFillHex: 0xDCF5E6, capsuleHex: 0x52B788, brushStartHex: 0x5CC493, brushMidHex: 0xA6E3C5, borderHex: 0xBCEAD1)
            case .qianjiang: // 草莓奶昔
                return CardWashStyle(backgroundHex: 0xFFF8FA, tabFillHex: 0xFFE0E9, capsuleHex: 0xFF758F, brushStartHex: 0xFF758F, brushMidHex: 0xFFB3C6, borderHex: 0xFFC4D4)
            case .sumo: // 芋泥波波
                return CardWashStyle(backgroundHex: 0xFCF9FF, tabFillHex: 0xECE2FF, capsuleHex: 0x9B7EDE, brushStartHex: 0xA385E8, brushMidHex: 0xD0BFFA, borderHex: 0xDACBFA)
            }
        }

        if isManga {
            switch color {
            case .nongmo: // 原稿纯黑
                return CardWashStyle(backgroundHex: 0xFFFDF5, tabFillHex: 0xFFE600, capsuleHex: 0x111111, brushStartHex: 0x111111, brushMidHex: 0xFFE600, borderHex: 0x111111)
            case .yuanshan: // 闪电天青
                return CardWashStyle(backgroundHex: 0xF9FEFF, tabFillHex: 0x4CE0D2, capsuleHex: 0x00B4D8, brushStartHex: 0x00B4D8, brushMidHex: 0x4CE0D2, borderHex: 0x111111)
            case .huaqing: // 少年电蓝
                return CardWashStyle(backgroundHex: 0xF8FCFF, tabFillHex: 0x38B6FF, capsuleHex: 0x1D8CF8, brushStartHex: 0x1D8CF8, brushMidHex: 0x38B6FF, borderHex: 0x111111)
            case .shilv: // 奇袭薄荷
                return CardWashStyle(backgroundHex: 0xF8FFF9, tabFillHex: 0x52E59B, capsuleHex: 0x18B76E, brushStartHex: 0x18B76E, brushMidHex: 0x52E59B, borderHex: 0x111111)
            case .qianjiang: // 热血绯红
                return CardWashStyle(backgroundHex: 0xFFF9FA, tabFillHex: 0xFF4D6D, capsuleHex: 0xFF2E54, brushStartHex: 0xFF2E54, brushMidHex: 0xFF859B, borderHex: 0x111111)
            case .sumo: // 星漫紫灰
                return CardWashStyle(backgroundHex: 0xFBF9FF, tabFillHex: 0xB388FF, capsuleHex: 0x7C4DFF, brushStartHex: 0x7C4DFF, brushMidHex: 0xB388FF, borderHex: 0x111111)
            }
        }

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

    /// Cartoon/Anime A: Kawaii Pastel Sticker Notebook (萌宠手账 · 奶油点阵草莓马卡龙).
    static let kawaii = ShanshuiPalette(
        visualStyle: .anime,
        animeMode: .kawaii,
        mode: .xishan,
        isDark: false,
        boardHex: 0xFFFBF7,
        boardOpacity: 0.96,
        boardBorderHex: 0xF3B6C8,
        boardBorderOpacity: 0.92,
        wusilanOpacity: 0.36,
        mountainHex: 0xFF9EB5,
        inkJiaoHex: 0x382A3B,
        inkNongHex: 0x5E4C63,
        inkDanHex: 0x8F7C95,
        inkQingHex: 0xB8A6BD,
        sealRedHex: 0xFF6384,
        pillBgHex: 0xFFF0F5,
        pillActiveBgHex: 0xFF6384,
        pillActiveTextHex: 0xFFFFFF,
        seamBgHex: 0xFFFFFF,
        shadowHex: 0xB67D92
    )

    /// Cartoon/Anime B: Pop Manga Halftone Comic (波普漫画 · G笔粗黑描边 + 电光黄与热血绯红).
    static let manga = ShanshuiPalette(
        visualStyle: .anime,
        animeMode: .manga,
        mode: .xishan,
        isDark: false,
        boardHex: 0xFAF6EC,
        boardOpacity: 0.98,
        boardBorderHex: 0x111111,
        boardBorderOpacity: 1.0,
        wusilanOpacity: 0.28,
        mountainHex: 0xFF3355,
        inkJiaoHex: 0x111111,
        inkNongHex: 0x262626,
        inkDanHex: 0x575757,
        inkQingHex: 0x868686,
        sealRedHex: 0xFF2E54,
        pillBgHex: 0xFFFDF7,
        pillActiveBgHex: 0xFFE600,
        pillActiveTextHex: 0x111111,
        seamBgHex: 0xFFFDF7,
        shadowHex: 0x111111
    )

    static func resolve(_ mode: ShanshuiThemeMode, systemIsDark: Bool = false) -> ShanshuiPalette {
        switch mode {
        case .xishan: return .xishan
        case .yanyu: return .yanyu
        case .xiaoxiang: return .xiaoxiang
        case .followSystem: return systemIsDark ? .xiaoxiang : .xishan
        }
    }

    static func resolveAnime(_ mode: AnimeThemeMode) -> ShanshuiPalette {
        switch mode {
        case .kawaii: return .kawaii
        case .manga: return .manga
        }
    }

    @MainActor
    static func current(for mode: ShanshuiThemeMode) -> ShanshuiPalette {
        let isDark = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return resolve(mode, systemIsDark: isDark)
    }

    @MainActor
    static func current(for preferences: AppPreferences) -> ShanshuiPalette {
        switch preferences.visualStyle {
        case .shanshui:
            return current(for: preferences.themeMode)
        case .anime:
            return resolveAnime(preferences.animeThemeMode)
        }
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
