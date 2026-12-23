import AppKit
import FuJianCore
import SwiftUI

/// AppKit-backed 2-digit numeric input field supporting:
/// 1. Click-to-select-all & immediate 2-digit keyboard typing (`14` -> auto-advances to minutes -> `35` = `14:35`),
/// 2. Up/Down arrow keys (`↑`/`↓`) and mouse scroll-wheel stepping,
/// 3. Return key confirmation and Tab navigation, with zero clash against custom paper themes.
private struct EditableTimeUnitField: NSViewRepresentable {
    let value: Int
    let maxVal: Int
    let textColor: NSColor
    let font: NSFont
    let focusTrigger: Bool
    let onFocus: () -> Void
    let onCommitValue: (Int) -> Void
    let onStep: (Int) -> Void
    let onAutoAdvance: () -> Void
    let onSubmit: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> SelectAllTimeTextField {
        let tf = SelectAllTimeTextField()
        tf.delegate = context.coordinator
        tf.isBordered = false
        tf.drawsBackground = false
        tf.focusRingType = .none
        tf.alignment = .center
        tf.isEditable = true
        tf.isSelectable = true
        tf.font = font
        tf.textColor = textColor
        tf.stringValue = String(format: "%02d", value)
        tf.onBecameFocused = { context.coordinator.parent.onFocus() }
        tf.onStepDelta = { delta in context.coordinator.parent.onStep(delta) }
        return tf
    }

    func updateNSView(_ nsView: SelectAllTimeTextField, context: Context) {
        context.coordinator.parent = self
        nsView.font = font
        nsView.textColor = textColor
        nsView.onBecameFocused = { context.coordinator.parent.onFocus() }
        nsView.onStepDelta = { delta in context.coordinator.parent.onStep(delta) }

        let isEditingThis = (nsView.window?.firstResponder as? NSTextView)?.delegate === nsView
        if !isEditingThis {
            let formatted = String(format: "%02d", value)
            if nsView.stringValue != formatted {
                nsView.stringValue = formatted
            }
        }

        if focusTrigger, !isEditingThis, let win = nsView.window {
            DispatchQueue.main.async {
                win.makeFirstResponder(nsView)
                nsView.currentEditor()?.selectAll(nil)
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: EditableTimeUnitField

        init(parent: EditableTimeUnitField) {
            self.parent = parent
        }

        func controlTextDidChange(_ obj: Notification) {
            guard let tf = obj.object as? NSTextField else { return }
            let digitsOnly = tf.stringValue.filter(\.isNumber)
            let clipped = String(digitsOnly.suffix(2))
            if tf.stringValue != clipped {
                tf.stringValue = clipped
            }
            guard let parsed = Int(clipped) else { return }
            let clamped = min(max(0, parsed), parent.maxVal)
            parent.onCommitValue(clamped)

            // Auto-advance when 2 digits are typed (e.g. "14") or first digit cannot form a valid 2-digit number (e.g. "3" for hours > 23, "6" for minutes > 59)
            let tensThreshold = parent.maxVal / 10
            if clipped.count >= 2 || (clipped.count == 1 && parsed > tensThreshold) {
                tf.stringValue = String(format: "%02d", clamped)
                parent.onAutoAdvance()
            }
        }

        func controlTextDidEndEditing(_ obj: Notification) {
            guard let tf = obj.object as? NSTextField else { return }
            let digitsOnly = tf.stringValue.filter(\.isNumber)
            if let parsed = Int(digitsOnly) {
                let clamped = min(max(0, parsed), parent.maxVal)
                parent.onCommitValue(clamped)
                tf.stringValue = String(format: "%02d", clamped)
            } else {
                tf.stringValue = String(format: "%02d", parent.value)
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.moveUp(_:)) {
                parent.onStep(1)
                DispatchQueue.main.async {
                    control.stringValue = String(format: "%02d", self.parent.value)
                    textView.selectAll(nil)
                }
                return true
            }
            if commandSelector == #selector(NSResponder.moveDown(_:)) {
                parent.onStep(-1)
                DispatchQueue.main.async {
                    control.stringValue = String(format: "%02d", self.parent.value)
                    textView.selectAll(nil)
                }
                return true
            }
            if commandSelector == #selector(NSResponder.insertTab(_:)) {
                parent.onAutoAdvance()
                return true
            }
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                if let parsed = Int(control.stringValue.filter(\.isNumber)) {
                    parent.onCommitValue(min(max(0, parsed), parent.maxVal))
                }
                parent.onSubmit()
                return true
            }
            return false
        }
    }
}

private final class SelectAllTimeTextField: NSTextField {
    var onBecameFocused: (() -> Void)?
    var onStepDelta: ((Int) -> Void)?
    private var scrollAccumulator: CGFloat = 0

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        onBecameFocused?()
        DispatchQueue.main.async { [weak self] in
            self?.currentEditor()?.selectAll(nil)
        }
    }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok {
            onBecameFocused?()
            DispatchQueue.main.async { [weak self] in
                self?.currentEditor()?.selectAll(nil)
            }
        }
        return ok
    }

    override func scrollWheel(with event: NSEvent) {
        scrollAccumulator += event.scrollingDeltaY
        let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 8.0 : 0.8
        if abs(scrollAccumulator) >= threshold {
            let step = scrollAccumulator > 0 ? 1 : -1
            scrollAccumulator = 0
            onStepDelta?(step)
        }
    }
}

/// Multi-world due-time selector supporting:
/// - Direct keyboard numeric typing (`HH:mm` with auto-advance, arrow keys, and scroll wheel),
/// - 1-click visual 24-hour & 5-minute dropdown matrix selection,
/// - `- / +` fine-tuning steppers & quick presets, themed across Shanshui, Kawaii Sticker, and Pop Manga.
struct ShanshuiDuePickerCard: View {
    private enum TimePickerTab {
        case hour
        case minute
    }

    @Binding var draftDate: Date
    let hasExistingDue: Bool
    let palette: ShanshuiPalette
    let fontMode: TypographyMode
    let onConfirm: (Date) -> Void
    let onClear: () -> Void
    let onCancel: () -> Void

    @State private var displayedMonth: Date
    @State private var activePresetTag: String?
    @State private var activePickerTab: TimePickerTab? = nil
    @State private var requestMinuteFocus = false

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
        let radius: CGFloat = palette.isKawaii ? 18 : 11
        ShanshuiFrostedContainer(
            palette: palette,
            density: .mist,
            cornerRadius: radius,
            showCorners: true
        ) {
            VStack(alignment: .leading, spacing: 0) {
                InkBrushTopBar(
                    startColor: palette.sealRed,
                    midColor: palette.inkDan.opacity(0.45),
                    height: 3.2,
                    palette: palette
                )

                VStack(alignment: .leading, spacing: 9) {
                    headerRow
                    quickPresetsRow
                    WusilanRule(palette: palette, verticalPadding: 0)
                    almanacCalendarSection
                    WusilanRule(palette: palette, verticalPadding: 0)
                    waterClockTimeSection
                    footerActionRow
                }
                .padding(.horizontal, 15)
                .padding(.top, 11)
                .padding(.bottom, 12)
            }
        }
        .frame(width: 360)
        .background {
            if palette.isManga {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Color(hex: 0x111111))
                    .offset(x: 4.5, y: 4.5)
            }
        }
        .shadow(
            color: palette.isManga ? .clear : palette.shadow.opacity(palette.isDark ? 0.46 : 0.22),
            radius: 18,
            y: 7
        )
    }

    // MARK: - 1. Header & Live Readout

    private var headerRow: some View {
        HStack(spacing: 8) {
            XilingSealStamp(
                text: palette.copy.duePickerBadge,
                variant: .whiteCut,
                fontSize: 10.4,
                sealColor: palette.sealRed,
                palette: palette
            )

            Text(palette.copy.duePickerTitle)
                .font(FuJianTypography.titleFont(13.6, mode: fontMode, weight: .bold))
                .foregroundStyle(palette.inkJiao)

            Spacer(minLength: 4)

            let summaryText = palette.isAnime
                ? DateText.dueFull(draftDate)
                : "\(DateText.dueFull(draftDate)) · \(Self.shichenName(for: draftDate, calendar: calendar))"

            Text(summaryText)
                .font(FuJianTypography.bodyFont(11.0, mode: fontMode, weight: .semibold))
                .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : palette.sealRed)
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: palette.isKawaii ? 8 : 4.5, style: .continuous)
                        .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRedWash)
                )
                .overlay {
                    if palette.isManga {
                        RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                            .strokeBorder(Color(hex: 0x111111), lineWidth: 1.3)
                    }
                }
        }
    }

    // MARK: - 2. Quick Presets

    private var quickPresetsRow: some View {
        HStack(spacing: 6) {
            presetChip(tag: "15m", title: palette.isAnime ? "15 分钟后" : "一刻钟后") {
                applyPreset(tag: "15m", date: Date().addingTimeInterval(900))
            }
            presetChip(tag: "1h", title: palette.isAnime ? "1 小时后" : "一小时后") {
                applyPreset(tag: "1h", date: Date().addingTimeInterval(3600))
            }
            presetChip(tag: "tonight20", title: "今晚 20:00") {
                let now = Date()
                let twenty = calendar.date(bySettingHour: 20, minute: 0, second: 0, of: now) ?? now.addingTimeInterval(7200)
                let target = twenty > now ? twenty : (calendar.date(byAdding: .day, value: 1, to: twenty) ?? twenty)
                applyPreset(tag: "tonight20", date: target)
            }
            presetChip(tag: "tmr9", title: palette.isAnime ? "明早 09:00" : "明早九点") {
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

    // MARK: - 4. Direct-Input + Dropdown Grid Hour & Minute Selector

    private var waterClockTimeSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(palette.copy.dueTimeSectionTitle)
                        .font(FuJianTypography.titleFont(11.8, mode: fontMode, weight: .semibold))
                        .foregroundStyle(palette.inkJiao)
                    Text(
                        palette.isAnime
                            ? "可直接键入数字，或点选时分列表"
                            : "\(Self.shichenName(for: draftDate, calendar: calendar)) · 可直输或点选"
                    )
                    .font(FuJianTypography.bodyFont(10.0, mode: fontMode))
                    .foregroundStyle(palette.inkDan)
                }

                Spacer(minLength: 4)

                HStack(spacing: 5) {
                    editableTimeControl(
                        value: selectedHour,
                        maxVal: 23,
                        unit: "时",
                        tab: .hour,
                        focusTrigger: false,
                        onSetValue: { setExactHour($0) },
                        onStep: { adjustHour(by: $0) },
                        onAutoAdvance: {
                            requestMinuteFocus = true
                            withAnimation(Theme.quickSpring) {
                                activePickerTab = .minute
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                                requestMinuteFocus = false
                            }
                        }
                    )

                    Text(":")
                        .font(FuJianTypography.titleFont(13.5, mode: fontMode, weight: .bold))
                        .foregroundStyle(palette.inkDan)

                    editableTimeControl(
                        value: selectedMinute,
                        maxVal: 59,
                        unit: "分",
                        tab: .minute,
                        focusTrigger: requestMinuteFocus,
                        onSetValue: { setExactMinute($0) },
                        onStep: { adjustMinute(by: $0) },
                        onAutoAdvance: {}
                    )
                }
            }

            if let tab = activePickerTab {
                quickTimeGridDropdown(tab: tab)
                    .transition(.opacity.combined(with: .scale(scale: 0.98, anchor: .top)))
            } else {
                // Quarter-hour & +5m quick ticks
                HStack(spacing: 5) {
                    Button {
                        withAnimation(Theme.quickSpring) {
                            activePickerTab = .hour
                        }
                    } label: {
                        HStack(spacing: 2.5) {
                            Text("点选时分")
                                .font(FuJianTypography.bodyFont(10.3, mode: fontMode, weight: .medium))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8.5, weight: .bold))
                        }
                        .foregroundStyle(palette.sealRed)
                    }
                    .buttonStyle(.plain)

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
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 4, style: .continuous)
                                        .fill(active ? palette.sealRedWash : palette.seamBg)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 4, style: .continuous)
                                        .strokeBorder(
                                            active ? palette.sealRed.opacity(0.8) : palette.boardBorder,
                                            lineWidth: palette.isManga ? 1.3 : 0.75
                                        )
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
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 4, style: .continuous)
                                    .fill(palette.seamBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: palette.isKawaii ? 6 : 4, style: .continuous)
                                    .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.3 : 0.75)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func editableTimeControl(
        value: Int,
        maxVal: Int,
        unit: String,
        tab: TimePickerTab,
        focusTrigger: Bool,
        onSetValue: @escaping (Int) -> Void,
        onStep: @escaping (Int) -> Void,
        onAutoAdvance: @escaping () -> Void
    ) -> some View {
        let isFocusedTab = activePickerTab == tab
        let corner: CGFloat = palette.isKawaii ? 8 : 5.5
        let numberFont = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .bold)

        return HStack(spacing: 0) {
            Button {
                onStep(-1)
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 9.2, weight: .bold))
                    .foregroundStyle(palette.inkJiao)
                    .frame(width: 21, height: 27)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("减 1 \(unit)")

            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.8, height: 14)

            HStack(spacing: 1) {
                EditableTimeUnitField(
                    value: value,
                    maxVal: maxVal,
                    textColor: palette.nsInkJiao,
                    font: numberFont,
                    focusTrigger: focusTrigger,
                    onFocus: {
                        withAnimation(Theme.quickSpring) {
                            activePickerTab = tab
                        }
                    },
                    onCommitValue: onSetValue,
                    onStep: onStep,
                    onAutoAdvance: onAutoAdvance,
                    onSubmit: { onConfirm(draftDate) }
                )
                .frame(width: 24, height: 24)

                Button {
                    withAnimation(Theme.quickSpring) {
                        activePickerTab = (activePickerTab == tab) ? nil : tab
                    }
                } label: {
                    HStack(spacing: 2) {
                        Text(unit)
                            .font(FuJianTypography.bodyFont(10.8, mode: fontMode, weight: .semibold))
                        Image(systemName: isFocusedTab ? "chevron.up" : "chevron.down")
                            .font(.system(size: 7.5, weight: .bold))
                    }
                    .foregroundStyle(isFocusedTab ? palette.sealRed : palette.inkDan)
                    .padding(.trailing, 4)
                    .frame(height: 27)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("点击展开\(unit == "时" ? " 24 小时" : "分钟")快捷点选列表")
            }

            Rectangle()
                .fill(palette.boardBorder)
                .frame(width: 0.8, height: 14)

            Button {
                onStep(1)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 9.2, weight: .bold))
                    .foregroundStyle(palette.inkJiao)
                    .frame(width: 21, height: 27)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("加 1 \(unit)")
        }
        .background(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(palette.seamBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(
                    isFocusedTab ? palette.sealRed : palette.boardBorder,
                    lineWidth: isFocusedTab ? (palette.isManga ? 1.8 : 1.3) : (palette.isManga ? 1.4 : 0.85)
                )
        )
    }

    /// Inline 1-click visual picker matrix for 24 Hours (`00`..`23`) and 5-Minute slots (`:00`..`:55`).
    private func quickTimeGridDropdown(tab: TimePickerTab) -> some View {
        let corner: CGFloat = palette.isKawaii ? 10 : 6.5
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Button {
                    withAnimation(Theme.quickSpring) { activePickerTab = .hour }
                } label: {
                    Text(String(format: "选择小时 (%02d时)", selectedHour))
                        .font(FuJianTypography.bodyFont(10.6, mode: fontMode, weight: tab == .hour ? .bold : .regular))
                        .foregroundStyle(tab == .hour ? palette.sealRed : palette.inkDan)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(tab == .hour ? palette.sealRedWash : Color.clear)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(Theme.quickSpring) { activePickerTab = .minute }
                } label: {
                    Text(String(format: "选择分钟 (:%02d)", selectedMinute))
                        .font(FuJianTypography.bodyFont(10.6, mode: fontMode, weight: tab == .minute ? .bold : .regular))
                        .foregroundStyle(tab == .minute ? palette.sealRed : palette.inkDan)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(tab == .minute ? palette.sealRedWash : Color.clear)
                        )
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    withAnimation(Theme.quickSpring) { activePickerTab = nil }
                } label: {
                    Text("收起 ▴")
                        .font(FuJianTypography.bodyFont(10.2, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.inkDan)
                }
                .buttonStyle(.plain)
            }

            if tab == .hour {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 3.5), count: 8),
                    spacing: 3.5
                ) {
                    ForEach(0..<24, id: \.self) { hr in
                        let isSel = selectedHour == hr
                        Button {
                            setExactHour(hr)
                            withAnimation(Theme.quickSpring) {
                                activePickerTab = .minute
                            }
                        } label: {
                            Text(String(format: "%02d", hr))
                                .font(FuJianTypography.monoFont(10.6, weight: isSel ? .bold : .regular))
                                .foregroundStyle(isSel ? Color.white : palette.inkJiao)
                                .frame(maxWidth: .infinity)
                                .frame(height: 21)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(isSel ? palette.sealRed : palette.inkWash.opacity(0.65))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 6),
                    spacing: 4
                ) {
                    ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { mins in
                        let isSel = selectedMinute == mins
                        Button {
                            setExactMinute(mins)
                            withAnimation(Theme.quickSpring) {
                                activePickerTab = nil
                            }
                        } label: {
                            Text(String(format: ":%02d", mins))
                                .font(FuJianTypography.monoFont(10.8, weight: isSel ? .bold : .regular))
                                .foregroundStyle(isSel ? Color.white : palette.inkJiao)
                                .frame(maxWidth: .infinity)
                                .frame(height: 22)
                                .background(
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(isSel ? palette.sealRed : palette.inkWash.opacity(0.65))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(palette.seamBg)
        )
        .overlay(
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.4 : 0.85)
        )
    }

    private func setExactHour(_ hour: Int) {
        activePresetTag = nil
        var comps = calendar.dateComponents([.year, .month, .day, .minute], from: draftDate)
        comps.hour = max(0, min(23, hour))
        comps.second = 0
        if let updated = calendar.date(from: comps) {
            draftDate = updated
        }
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
        let btnRadius: CGFloat = palette.isKawaii ? 10 : 5.5
        return HStack(spacing: 8) {
            if hasExistingDue {
                Button(action: onClear) {
                    Text(palette.copy.dueClearButton)
                        .font(FuJianTypography.bodyFont(11.2, mode: fontMode, weight: .medium))
                        .foregroundStyle(palette.sealRed)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: btnRadius, style: .continuous)
                                .fill(palette.sealRedWash)
                        )
                }
                .buttonStyle(.plain)
            } else if draftDate <= Date() {
                Text(palette.isAnime ? "确认后将立即提醒" : "定约后即刻响笺")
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
                        RoundedRectangle(cornerRadius: btnRadius, style: .continuous)
                            .fill(palette.seamBg)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: btnRadius, style: .continuous)
                            .strokeBorder(palette.boardBorder, lineWidth: palette.isManga ? 1.5 : 0.85)
                    )
            }
            .buttonStyle(.plain)

            Button {
                onConfirm(draftDate)
            } label: {
                Text(palette.copy.dueConfirmButton)
                    .font(FuJianTypography.titleFont(11.8, mode: fontMode, weight: .bold))
                    .foregroundStyle(palette.isManga ? Color(hex: 0x111111) : Color(hex: 0xFAF7F0))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5.5)
                    .background(
                        RoundedRectangle(cornerRadius: btnRadius, style: .continuous)
                            .fill(palette.isManga ? Color(hex: 0xFFE600) : palette.sealRed)
                    )
                    .overlay {
                        if palette.isManga {
                            RoundedRectangle(cornerRadius: btnRadius, style: .continuous)
                                .strokeBorder(Color(hex: 0x111111), lineWidth: 1.8)
                        }
                    }
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.top, 2)
    }
}
