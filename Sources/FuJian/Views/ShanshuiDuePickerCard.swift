import FuJianCore
import SwiftUI

/// Bespoke Xuan-paper Shanshui due-time selector (`司晨择时笺`), replacing stock gray macOS `NSPopover` and blue `NSDatePicker`.
struct ShanshuiDuePickerCard: View {
    @Binding var draftDate: Date
    let hasExistingDue: Bool
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let onConfirm: (Date) -> Void
    let onClear: () -> Void
    let onCancel: () -> Void

    @State private var displayedMonth: Date
    @State private var activePresetTag: String?

    private let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "zh_CN")
        cal.firstWeekday = 1 // Sunday first: 日 一 二 三 四 五 六
        return cal
    }()

    init(
        draftDate: Binding<Date>,
        hasExistingDue: Bool,
        palette: ShanshuiPalette,
        fontMode: TypographyMode,
        onConfirm: @escaping (Date) -> Void,
        onClear: @escaping () -> Void,
        onCancel: @escaping () -> Void
    ) {
        self._draftDate = draftDate
        self.hasExistingDue = hasExistingDue
        self.palette = palette
        self.fontMode = fontMode
        self.onConfirm = onConfirm
        self.onClear = onClear
        self.onCancel = onCancel

        let initial = draftDate.wrappedValue
        let comps = Calendar.current.dateComponents([.year, .month], from: initial)
        let monthStart = Calendar.current.date(from: comps) ?? initial
        self._displayedMonth = State(initialValue: monthStart)
    }

    private var selectedHour: Int {
        calendar.component(.hour, from: draftDate)
    }

    private var selectedMinute: Int {
        calendar.component(.minute, from: draftDate)
    }

    static func shichenName(for date: Date, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        let names = ["子时", "丑时", "寅时", "卯时", "辰时", "巳时", "午时", "未时", "申时", "酉时", "戌时", "亥时"]
        return names[((hour + 1) / 2) % 12]
    }

    private static let chineseMonths = [
        "一月", "二月", "三月", "四月", "五月", "六月",
        "七月", "八月", "九月", "十月", "十一月", "十二月"
    ]

    private var monthHeaderTitle: String {
        let y = calendar.component(.year, from: displayedMonth)
        let m = max(1, min(12, calendar.component(.month, from: displayedMonth)))
        return "\(y)年 · \(Self.chineseMonths[m - 1])"
    }

    var body: some View {
        ShanshuiFrostedContainer(
            palette: palette,
            density: .mist,
            cornerRadius: 11,
            showCorners: true
        ) {
            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: palette.sealRed,
                    midColor: palette.inkDan.opacity(0.45),
                    height: 3.2
                )

                VStack(alignment: .leading, spacing: 10) {
                    headerRow
                    quickPresetsRow
                    WusilanRule(palette: palette, verticalPadding: 0)
                    almanacCalendarSection
                    WusilanRule(palette: palette, verticalPadding: 0)
                    waterClockTimeSection
                    footerActionRow
                }
                .padding(.horizontal, 15)
                .padding(.top, 12)
                .padding(.bottom, 13)
            }
        }
        .frame(width: 356)
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(palette.boardBorder, lineWidth: 1.0)
        )
        .shadow(color: palette.shadow.opacity(palette.isDark ? 0.46 : 0.24), radius: 20, y: 8)
    }

    // MARK: - 1. Header & Live Shichen Readout

    private var headerRow: some View {
        HStack(spacing: 8) {
            XilingSealStamp(
                text: "司晨",
                variant: .whiteCut,
                fontSize: 10.6,
                sealColor: palette.sealRed
            )

            Text("约定提醒时辰")
                .font(FuJianTypography.titleFont(13.8, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.inkJiao)

            Spacer(minLength: 4)

            Text("\(DateText.dueFull(draftDate)) · \(Self.shichenName(for: draftDate, calendar: calendar))")
                .font(FuJianTypography.bodyFont(11.0, mode: fontMode, weight: .semibold))
                .foregroundStyle(palette.sealRed)
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .fill(palette.sealRedWash)
                )
        }
    }

    // MARK: - 2. Quick Ink-Wash Presets (须臾捷约)

    private var quickPresetsRow: some View {
        HStack(spacing: 6) {
            presetChip(tag: "1m", title: "1 分钟后") {
                applyPreset(tag: "1m", date: Date().addingTimeInterval(60))
            }
            presetChip(tag: "15m", title: "一刻钟后") {
                applyPreset(tag: "15m", date: Date().addingTimeInterval(900))
            }
            presetChip(tag: "1h", title: "一小时后") {
                applyPreset(tag: "1h", date: Date().addingTimeInterval(3600))
            }
            presetChip(tag: "tmr9", title: "明早九点") {
                let tmr = calendar.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                let nine = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: tmr) ?? tmr
                applyPreset(tag: "tmr9", date: nine)
            }
        }
    }

    private func presetChip(tag: String, title: String, action: @escaping () -> Void) -> some View {
        let active = activePresetTag == tag
        return Button(action: action) {
            Text(title)
                .font(FuJianTypography.bodyFont(11.0, mode: fontMode, weight: active ? .semibold : .regular))
                .foregroundStyle(active ? palette.pillActiveText : palette.inkJiao)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4.5)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(active ? palette.pillActiveBg : palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(active ? palette.sealRed : palette.boardBorder, lineWidth: active ? 1.05 : 0.8)
                )
        }
        .buttonStyle(.plain)
    }

    private func applyPreset(tag: String, date: Date) {
        activePresetTag = tag
        draftDate = date
        syncDisplayedMonth(to: date)
    }

    // MARK: - 3. Song-Edition Miniature Monthly Almanac (宋刻择日小历)

    private var almanacCalendarSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(monthHeaderTitle)
                    .font(FuJianTypography.titleFont(12.2, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.inkJiao)

                Spacer()

                quickDayJumpButton("今日", dayOffset: 0)
                quickDayJumpButton("明日", dayOffset: 1)

                HStack(spacing: 3) {
                    monthArrowButton(symbol: "chevron.left") {
                        shiftMonth(by: -1)
                    }
                    monthArrowButton(symbol: "chevron.right") {
                        shiftMonth(by: 1)
                    }
                }
            }

            // Weekday row
            let weekdays = ["日", "一", "二", "三", "四", "五", "六"]
            HStack(spacing: 3) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { idx, label in
                    Text(label)
                        .font(FuJianTypography.titleFont(10.2, mode: fontMode, weight: .medium))
                        .foregroundStyle((idx == 0 || idx == 6) ? palette.sealRed.opacity(0.82) : palette.inkDan)
                        .frame(maxWidth: .infinity)
                }
            }

            // 7-column day cells
            let cells = monthDayCells()
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7),
                spacing: 3
            ) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, cellDate in
                    if let cellDate {
                        dayCell(for: cellDate)
                    } else {
                        Color.clear.frame(height: 22)
                    }
                }
            }
        }
    }

    private func quickDayJumpButton(_ label: String, dayOffset: Int) -> some View {
        let targetDay = calendar.date(byAdding: .day, value: dayOffset, to: Date()) ?? Date()
        let isMatch = calendar.isDate(draftDate, inSameDayAs: targetDay)
        return Button {
            selectCalendarDay(targetDay)
            syncDisplayedMonth(to: targetDay)
        } label: {
            Text(label)
                .font(FuJianTypography.bodyFont(10.4, mode: fontMode, weight: isMatch ? .semibold : .regular))
                .foregroundStyle(isMatch ? palette.sealRed : palette.inkDan)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isMatch ? palette.sealRedWash : palette.inkWash.opacity(0.6))
                )
        }
        .buttonStyle(.plain)
    }

    private func monthArrowButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(palette.inkJiao)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(palette.seamBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(palette.boardBorder, lineWidth: 0.75)
                )
        }
        .buttonStyle(.plain)
    }

    private func dayCell(for date: Date) -> some View {
        let dayNumber = calendar.component(.day, from: date)
        let isSelected = calendar.isDate(date, inSameDayAs: draftDate)
        let isToday = calendar.isDateInToday(date)
        let todayStart = calendar.startOfDay(for: Date())
        let isPast = date < todayStart

        return Button {
            selectCalendarDay(date)
        } label: {
            ZStack(alignment: .bottom) {
                Text("\(dayNumber)")
                    .font(FuJianTypography.monoFont(11.0, weight: isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(
                        isSelected
                            ? Color(hex: 0xFAF7F0)
                            : (isPast ? palette.inkQing.opacity(0.55) : palette.inkJiao)
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .fill(isSelected ? palette.sealRed : (isToday ? palette.sealRedWash.opacity(0.6) : Color.clear))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .strokeBorder(
                                isToday && !isSelected ? palette.sealRed.opacity(0.55) : Color.clear,
                                lineWidth: 0.85
                            )
                    )

                if isToday && !isSelected {
                    Circle()
                        .fill(palette.sealRed)
                        .frame(width: 3, height: 3)
                        .padding(.bottom, 1.5)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func monthDayCells() -> [Date?] {
        let comps = calendar.dateComponents([.year, .month], from: displayedMonth)
        guard let firstOfMonth = calendar.date(from: comps),
              let dayRange = calendar.range(of: .day, in: .month, for: firstOfMonth) else {
            return []
        }
        let weekdayOfFirst = calendar.component(.weekday, from: firstOfMonth) // 1 = Sun ... 7 = Sat
        let leadingBlanks = max(0, weekdayOfFirst - 1)

        var result: [Date?] = Array(repeating: nil, count: leadingBlanks)
        for day in dayRange {
            if let d = calendar.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                result.append(d)
            }
        }
        return result
    }

    private func shiftMonth(by delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: displayedMonth) {
            displayedMonth = next
        }
    }

    private func syncDisplayedMonth(to date: Date) {
        let comps = calendar.dateComponents([.year, .month], from: date)
        if let m = calendar.date(from: comps) {
            displayedMonth = m
        }
    }

    private func selectCalendarDay(_ day: Date) {
        activePresetTag = nil
        var targetComps = calendar.dateComponents([.year, .month, .day], from: day)
        targetComps.hour = selectedHour
        targetComps.minute = selectedMinute
        targetComps.second = 0
        if let updated = calendar.date(from: targetComps) {
            draftDate = updated
        }
    }

    // MARK: - 4. Water-Clock Hour & Minute Dial (更漏定刻)

    private var waterClockTimeSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text("更漏定刻")
                        .font(FuJianTypography.titleFont(11.8, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.inkJiao)
                    Text(Self.shichenName(for: draftDate, calendar: calendar))
                        .font(FuJianTypography.bodyFont(10.2, mode: fontMode))
                        .foregroundStyle(palette.inkDan)
                }

                Spacer()

                HStack(spacing: 6) {
                    timeUnitStepper(
                        valueText: String(format: "%02d 时", selectedHour),
                        onDecrement: { adjustHour(by: -1) },
                        onIncrement: { adjustHour(by: 1) }
                    )

                    Text(":")
                        .font(FuJianTypography.titleFont(13, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkDan)

                    timeUnitStepper(
                        valueText: String(format: "%02d 分", selectedMinute),
                        onDecrement: { adjustMinute(by: -1) },
                        onIncrement: { adjustMinute(by: 1) }
                    )
                }
            }

            // Quarter-hour & +5m quick ticks (刻分捷点)
            HStack(spacing: 5) {
                Text("快捷刻分")
                    .font(FuJianTypography.bodyFont(10.3, mode: fontMode))
                    .foregroundStyle(palette.inkDan)

                Spacer()

                ForEach([0, 15, 30, 45], id: \.self) { quarter in
                    let active = selectedMinute == quarter && activePresetTag == nil
                    Button {
                        setExactMinute(quarter)
                    } label: {
                        Text(String(format: ":%02d", quarter))
                            .font(FuJianTypography.monoFont(10.5, weight: active ? .bold : .regular))
                            .foregroundStyle(active ? palette.sealRed : palette.inkNong)
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 2.5)
                            .background(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(active ? palette.sealRedWash : palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(active ? palette.sealRed.opacity(0.75) : palette.boardBorder, lineWidth: 0.75)
                            )
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    adjustMinute(by: 5)
                } label: {
                    Text("+5分")
                        .font(FuJianTypography.bodyFont(10.5, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.inkNong)
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 2.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(palette.seamBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .strokeBorder(palette.boardBorder, lineWidth: 0.75)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func timeUnitStepper(
        valueText: String,
        onDecrement: @escaping () -> Void,
        onIncrement: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 0) {
            Button(action: onDecrement) {
                Image(systemName: "minus")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(palette.inkJiao)
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.8, height: 14)

            Text(valueText)
                .font(FuJianTypography.monoFont(12.0, weight: .semibold))
                .foregroundStyle(palette.inkJiao)
                .frame(width: 50, height: 26)

            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.8, height: 14)

            Button(action: onIncrement) {
                Image(systemName: "plus")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(palette.inkJiao)
                    .frame(width: 24, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .background(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .fill(palette.seamBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                .strokeBorder(palette.boardBorder, lineWidth: 0.85)
        )
    }

    private func adjustHour(by delta: Int) {
        activePresetTag = nil
        var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: draftDate)
        let nextHour = ((selectedHour + delta) % 24 + 24) % 24
        comps.hour = nextHour
        comps.second = 0
        if let updated = calendar.date(from: comps) {
            draftDate = updated
        }
    }

    private func adjustMinute(by delta: Int) {
        activePresetTag = nil
        if let updated = calendar.date(byAdding: .minute, value: delta, to: alignedToMinute(draftDate)) {
            draftDate = updated
            syncDisplayedMonth(to: updated)
        }
    }

    private func setExactMinute(_ minute: Int) {
        activePresetTag = nil
        var comps = calendar.dateComponents([.year, .month, .day, .hour], from: draftDate)
        comps.minute = max(0, min(59, minute))
        comps.second = 0
        if let updated = calendar.date(from: comps) {
            draftDate = updated
        }
    }

    private func alignedToMinute(_ date: Date) -> Date {
        var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        comps.second = 0
        return calendar.date(from: comps) ?? date
    }

    // MARK: - 5. Footer Action Bar

    private var footerActionRow: some View {
        HStack(spacing: 8) {
            if hasExistingDue {
                Button(action: onClear) {
                    Text("撤去提醒")
                        .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.sealRed)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(palette.sealRedWash)
                        )
                }
                .buttonStyle(.plain)
            } else if draftDate <= Date() {
                Text("定约后即刻响笺")
                    .font(FuJianTypography.bodyFont(10.5, mode: fontMode))
                    .foregroundStyle(palette.sealRed)
            }

            Spacer(minLength: 4)

            Button(action: onCancel) {
                Text("取消")
                    .font(FuJianTypography.bodyFont(11.5, mode: fontMode, weight: .medium))
                    .foregroundStyle(palette.inkNong)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .fill(palette.seamBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .strokeBorder(palette.boardBorder, lineWidth: 0.85)
                    )
            }
            .buttonStyle(.plain)

            Button {
                onConfirm(draftDate)
            } label: {
                Text("落印定约")
                    .font(FuJianTypography.titleFont(11.8, mode: fontMode, weight: .bold))
                    .foregroundStyle(Color(hex: 0xFAF7F0))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .fill(palette.sealRed)
                    )
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.top, 2)
    }
}
