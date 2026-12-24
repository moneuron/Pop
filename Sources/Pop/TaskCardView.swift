import PopCore
import SwiftUI

struct ReminderDraft: Equatable {
    var date: Date?
    var repeatDays: [Int]
}

struct CardDeletion {
    var needsConfirm: Bool
    var delete: () -> Void
}

struct TaskCardDraft: Equatable {
    var text: String
    var note: String
    var important: Bool
    var reminder: ReminderDraft?

    init(text: String, note: String, important: Bool, reminder: ReminderDraft? = nil) {
        self.text = text
        self.note = note
        self.important = important
        self.reminder = reminder
    }
}

/// Expanded task editor card: title, notes, reminder date/time + repeat weekdays,
/// star toggle, and delete. Native SF Pro + Signal Coral accent.
struct TaskCardView: View {
    @Binding var draft: TaskCardDraft
    let lang: AppLanguage
    let onCommit: () -> Void
    var deletion: CardDeletion? = nil
    var onImportant: ((Bool) -> Void)? = nil
    var onReminderArmed: ((ReminderDraft?) -> Void)? = nil

    @FocusState private var titleFocused: Bool
    @State private var confirmingDelete = false
    @AppStorage(SettingsKey.firstWeekday) private var firstWeekdaySetting = FirstWeekday.auto

    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            title
            NativeHairline()
            description
            controls
            if draft.reminder?.date != nil {
                repeatRow
            }
        }
        .padding(12)
        .background(Theme.cardBg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.divider, lineWidth: 1))
        .background {
            if !confirmingDelete {
                Button("", action: onCommit)
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .frame(width: 0, height: 0)
            }
        }
    }

    // MARK: - Text

    @ViewBuilder private var title: some View {
        if Snapshot.active {
            Text(draft.text)
                .font(Theme.font(.body, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            editor(text: $draft.text, font: Theme.font(.body, weight: .semibold),
                   color: Theme.textPrimary, minHeight: 20, maxHeight: 64)
                .focused($titleFocused)
                .onAppear { titleFocused = true }
        }
    }

    @ViewBuilder private var description: some View {
        if Snapshot.active {
            Text(draft.note.isEmpty ? t(.todoNotePlaceholder) : draft.note)
                .font(Theme.font(.callout))
                .foregroundStyle(draft.note.isEmpty ? Theme.textTertiary : Theme.textSecondary)
                .frame(maxWidth: .infinity, minHeight: 32, alignment: .topLeading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            editor(text: $draft.note, font: Theme.font(.callout), color: Theme.textSecondary,
                   minHeight: 36, maxHeight: 120)
                .overlay(alignment: .topLeading) {
                    if draft.note.isEmpty {
                        Text(t(.todoNotePlaceholder))
                            .font(Theme.font(.callout))
                            .foregroundStyle(Theme.textTertiary)
                            .allowsHitTesting(false)
                    }
                }
        }
    }

    private func editor(text: Binding<String>, font: Font, color: Color,
                        minHeight: CGFloat, maxHeight: CGFloat) -> some View {
        TextEditor(text: text)
            .font(font)
            .foregroundStyle(color)
            .scrollContentBackground(.hidden)
            .scrollIndicators(.hidden)
            .background(.clear)
            .frame(minHeight: minHeight, maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, -5)
    }

    // MARK: - Controls

    @ViewBuilder private var controls: some View {
        if confirmingDelete, let deletion {
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                RowDeleteConfirm(lang: lang,
                                 onDelete: deletion.delete,
                                 onCancel: { confirmingDelete = false },
                                 reserve: 0)
            }
            .padding(.top, 2)
        } else {
            iconRow
        }
    }

    private var iconRow: some View {
        HStack(spacing: 6) {
            if draft.reminder != nil { bellButton }
            if draft.reminder?.date != nil {
                dayChip
                HStack(spacing: 2) {
                    clockField(hourBinding, range: 0...23)
                    Text(":")
                        .font(Theme.digits(.callout, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                    clockField(minuteBinding, range: 0...59)
                }
            }
            Spacer(minLength: 8)
            if let deletion {
                HoverIconButton(symbol: "trash",
                                action: { deletion.needsConfirm ? (confirmingDelete = true)
                                                               : deletion.delete() },
                                help: t(.trackerDelete))
            }
            starButton
            HoverIconButton(symbol: "chevron.up", action: onCommit, help: t(.tipCollapse))
            Button("", action: onCommit)
                .keyboardShortcut(.return, modifiers: .command)
                .opacity(0)
                .frame(width: 0, height: 0)
        }
        .padding(.top, 2)
    }

    @ViewBuilder private func clockField(_ value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        if Snapshot.active {
            Text(ClockField.formatted(value.wrappedValue))
                .font(Theme.digits(.callout, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 32, height: 24)
                .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
        } else {
            ClockField(value: value, range: range)
                .frame(width: 32, height: 24)
                .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
        }
    }

    private var bellButton: some View {
        let armed = draft.reminder?.date != nil
        return Button {
            if armed {
                draft.reminder?.date = nil
                draft.reminder?.repeatDays = []
            } else {
                setDay(offset: 0)
            }
            onReminderArmed?(draft.reminder)
        } label: {
            Image(systemName: armed ? "bell.fill" : "bell")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(armed ? Theme.accent : Theme.textTertiary)
                .frame(width: 24, height: 24)
                .background(armed ? Theme.accentSoft : .clear, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverDim()
        .help(armed ? t(.todoRemindClear) : t(.todoRemindLabel))
    }

    private var starButton: some View {
        Button {
            draft.important.toggle()
            onImportant?(draft.important)
        } label: {
            StarGlyph(color: draft.important ? Theme.accent : Theme.textTertiary,
                      box: 11.5, filled: draft.important)
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverDim()
        .help(t(.todoImportantLabel))
    }

    private var dayChipLabel: some View {
        HStack(spacing: 4) {
            Text(dayChipTitle)
                .font(Theme.font(.callout, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 8)
        .frame(height: 24)
        .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.divider, lineWidth: 1))
    }

    @ViewBuilder private var dayChip: some View {
        if Snapshot.active {
            dayChipLabel
        } else {
            Menu {
                Button(t(.todoRemindToday)) { setDay(offset: 0) }
                Button(t(.todoRemindTomorrow)) { setDay(offset: 1) }
                Divider()
                ForEach(2..<31, id: \.self) { offset in
                    Button(Self.dayLabel(offset: offset)) { setDay(offset: offset) }
                }
            } label: {
                dayChipLabel
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private var dayChipTitle: String {
        guard let date = draft.reminder?.date else { return t(.todoRemindPickDate) }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return t(.todoRemindToday) }
        if calendar.isDateInTomorrow(date) { return t(.todoRemindTomorrow) }
        return Self.shortDate.string(from: date)
    }

    private static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("d MMM")
        return formatter
    }()

    private static func dayLabel(offset: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        return shortDate.string(from: date)
    }

    private func setDay(offset: Int) {
        let calendar = Calendar.current
        let base = calendar.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let existing = draft.reminder?.date
        var components = calendar.dateComponents([.year, .month, .day], from: base)
        if let existing {
            let time = calendar.dateComponents([.hour, .minute], from: existing)
            components.hour = time.hour
            components.minute = time.minute
        } else {
            let start = RemindSchedule.nextFullHour(after: Date(), calendar: calendar)
            let time = calendar.dateComponents([.hour, .minute], from: start)
            components.hour = time.hour
            components.minute = time.minute
        }
        if draft.reminder == nil { draft.reminder = ReminderDraft(date: nil, repeatDays: []) }
        draft.reminder?.date = calendar.date(from: components)
    }

    private var hourBinding: Binding<Int> { timeBinding(component: .hour, range: 0...23) }
    private var minuteBinding: Binding<Int> { timeBinding(component: .minute, range: 0...59) }

    private func timeBinding(component: Calendar.Component, range: ClosedRange<Int>) -> Binding<Int> {
        Binding(
            get: {
                guard let date = draft.reminder?.date else { return range.lowerBound }
                return Calendar.current.component(component, from: date)
            },
            set: { newValue in
                guard let date = draft.reminder?.date else { return }
                draft.reminder?.date = RemindSchedule.replacing(
                    component, with: min(max(newValue, range.lowerBound), range.upperBound),
                    in: date, calendar: .current)
            }
        )
    }

    // MARK: - Repeat

    private var repeatRow: some View {
        HStack(spacing: 4) {
            Text(t(.todoRepeatLabel))
                .font(Theme.font(.caption))
                .foregroundStyle(Theme.textTertiary)
                .fixedSize()
                .padding(.trailing, 4)
            ForEach(firstWeekdaySetting.weekOrder, id: \.self) { weekday in
                weekdaySquare(weekday)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 2)
    }

    private func weekdaySquare(_ weekday: Int) -> some View {
        let on = draft.reminder?.repeatDays.contains(weekday) ?? false
        return Button { toggleWeekday(weekday) } label: {
            Text(FirstWeekday.initial(for: weekday))
                .font(Theme.font(.micro, weight: .semibold))
                .foregroundStyle(on ? Theme.onAccent : Theme.textSecondary)
                .frame(width: 22, height: 22)
                .background(on ? Theme.accent : Theme.fieldBg,
                            in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(t(.todoRepeatLabel))
        .hoverDim()
    }

    private func toggleWeekday(_ weekday: Int) {
        guard var reminder = draft.reminder else { return }
        var days = Set(reminder.repeatDays)
        if days.contains(weekday) { days.remove(weekday) } else { days.insert(weekday) }
        reminder.repeatDays = TodoItem.normalizedWeekdays(Array(days))
        draft.reminder = reminder
    }
}
