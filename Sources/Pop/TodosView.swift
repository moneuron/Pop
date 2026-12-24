import SwiftUI
import PopCore

/// Section 4: To-do checklist — inline add, check/uncheck, click row to open
/// TaskCardView (title, notes, reminder date/time + repeat weekdays, delete),
/// clear empty state, hover highlight, reminder badge. No time tracking.
struct TodosView: View {
    @ObservedObject var todos: TodosController
    let lang: AppLanguage
    var onEditingChanged: ((Bool) -> Void)? = nil
    var onCardExpandedChanged: ((Bool) -> Void)? = nil

    private struct RowFrameKey: PreferenceKey {
        static let defaultValue: [UUID: CGRect] = [:]
        static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
            value.merge(nextValue(), uniquingKeysWith: { $1 })
        }
    }

    private static let listSpace = "todosList"

    @State private var adding = false
    @State private var draft = ""
    @State private var fieldFocused = false
    @State private var hovered: UUID?
    @State private var confirmingDelete: UUID?
    @State private var expanded: UUID?
    @State private var card: TaskCardDraft?
    @State private var blinkPhase = false
    @State private var blinking = false

    @State private var dragItem: UUID?
    @State private var dragTranslation: CGSize = .zero
    @State private var dropIndex: Int?
    @State private var rowFrames: [UUID: CGRect] = [:]
    @State private var dragRejected = false

    @AppStorage(TodosController.visibleRowsKey) private var visibleRows = TodosController.defaultVisibleRows
    @AppStorage(SettingsKey.todoImportantOnTop) private var importantOnTop = false

    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    private var capped: Bool {
        !Snapshot.active && RowCap.scrolls(stored: visibleRows, count: todos.list.displayItems.count)
    }

    private var displayItems: [TodoItem] {
        todos.list.displayItems(importantFirst: importantOnTop && !Snapshot.active)
    }

    private var remainingCount: Int {
        todos.list.items.filter { !$0.done }.count
    }

    private static let sinkAnimation: Animation = .easeInOut(duration: 0.22)

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMM d, HH:mm")
        return f
    }()

    var body: some View {
        let items = displayItems
        return VStack(alignment: .leading, spacing: 6) {
            PopSectionHeader(t(.todosLabel)) {
                if remainingCount > 0 {
                    Text("\(remainingCount)")
                        .font(Theme.digits(.caption, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            if items.isEmpty && !adding {
                Text(t(.todosEmpty))
                    .font(Theme.font(.callout))
                    .foregroundStyle(Theme.textTertiary)
                    .padding(.vertical, 2)
            } else if capped, let height = RowCap.listHeight(stored: visibleRows, count: items.count) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) { ForEach(items) { row($0) } }
                }
                .frame(height: height)
            } else if !items.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(items) { row($0) }
                }
            }

            addRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { commitOpenCard() }
        }
        .coordinateSpace(name: Self.listSpace)
        .onPreferenceChange(RowFrameKey.self) { rowFrames = $0 }
        .overlay(alignment: .topLeading) { dropIndicatorOverlay }
        .onChange(of: adding) { _, on in onEditingChanged?(on && !Snapshot.active) }
        .onChange(of: expanded) { _, id in onEditingChanged?(id != nil && !Snapshot.active) }
        .onAppear {
            todos.reconcile()
            acknowledgeWithBlink()
        }
        .onChange(of: todos.list.hasUnseenFiring) { _, unseen in
            if unseen { acknowledgeWithBlink() }
        }
        .onDisappear {
            endAdd()
            clearConfirms()
            commitOpenCard()
            resetDrag()
        }
    }

    private func acknowledgeWithBlink() {
        guard !Snapshot.active, todos.list.hasUnseenFiring else { return }
        guard !blinking else { return }
        blinking = true
        blinkPhase = false
        let fade = 0.5
        for phase in 0..<6 {
            DispatchQueue.main.asyncAfter(deadline: .now() + fade * Double(phase)) {
                withAnimation(.easeInOut(duration: fade)) { blinkPhase = phase % 2 == 0 }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + fade * 6) {
            withAnimation(.easeInOut(duration: fade)) { blinkPhase = false }
            blinking = false
            todos.acknowledgeFirings()
        }
    }

    @ViewBuilder private func row(_ item: TodoItem) -> some View {
        if expanded == item.id, card != nil, !Snapshot.active {
            VStack(alignment: .leading, spacing: 6) {
                collapsedRow(item)
                TaskCardView(draft: Binding(get: { card ?? TaskCardDraft(text: item.text,
                                                                        note: item.note,
                                                                        important: item.important) },
                                            set: { card = $0 }),
                             lang: lang,
                             onCommit: { commitCard(item) },
                             deletion: CardDeletion(needsConfirm: false,
                                                    delete: { deleteFromCard(item) }),
                             onImportant: { todos.setImportant(item.id, $0) },
                             onReminderArmed: { reminder in
                                 if let date = reminder?.date {
                                     todos.setReminder(item.id, at: date,
                                                       repeatDays: reminder?.repeatDays ?? [])
                                 } else {
                                     todos.clearReminder(item.id)
                                 }
                             })
                    .background {
                        Color.clear.contentShape(Rectangle()).onTapGesture { }
                    }
            }
            .background(rowFrameReader(item.id))
        } else {
            collapsedRow(item)
        }
    }

    private func collapsedRow(_ item: TodoItem) -> some View {
        HStack(spacing: 8) {
            Button { withAnimation(Self.sinkAnimation) { todos.toggle(item.id) } } label: {
                TransportCircle(systemName: item.done ? "checkmark" : "",
                                filled: item.done,
                                diameter: RowCircle.checkboxDiameter,
                                iconSize: 9,
                                fillColor: Theme.accent,
                                strokeColor: Theme.controlStroke,
                                glyphColor: Theme.onAccent)
                    .frame(width: RowCircle.gutter, height: RowCircle.gutter, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(t(.todoDoneLabel))
            .hoverDim()

            Text(Substitutions.isolate(item.text))
                .font(Theme.font(.body))
                .foregroundStyle(item.done ? Theme.textTertiary : Theme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .overlay {
                    if item.done {
                        Rectangle()
                            .fill(Theme.textTertiary.opacity(0.8))
                            .frame(height: 1)
                            .offset(y: 0.5)
                    }
                }

            Spacer(minLength: 6)

            if confirmingDelete != item.id, hovered == item.id {
                HoverDeleteX(action: { confirmingDelete = item.id },
                             commandAction: { deleteNow(item) },
                             help: t(.todoDeleteHint))
            }

            if item.important {
                Button { withAnimation(Self.sinkAnimation) { todos.setImportant(item.id, false) } } label: {
                    StarGlyph(color: Theme.accent, box: RowMark.glyph)
                        .offset(y: RowMark.starDrop)
                        .frame(width: RowMark.box, height: RowMark.box)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.todoImportantLabel))
                .hoverDim()
            }

            if !item.note.isEmpty {
                Image(systemName: "text.alignleft")
                    .font(.system(size: RowMark.glyph))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(width: RowMark.box, height: RowMark.box)
                    .help(t(.tipHasNote))
            }

            if let firing = RemindSchedule.effectiveFiring(item), confirmingDelete != item.id {
                reminderBadge(for: item, firing: firing)
            }

            if confirmingDelete == item.id {
                RowDeleteConfirm(lang: lang,
                                 onDelete: {
                                     todos.delete(item.id)
                                     confirmingDelete = nil
                                 },
                                 onCancel: { confirmingDelete = nil })
            }
        }
        .padding(.vertical, 4)
        .background(rowFrameReader(item.id))
        .contentShape(Rectangle())
        .hoverHighlight(6, bleed: 6)
        .onTapGesture { expanded == item.id ? commitOpenCard() : expandCard(item) }
        .gesture(dragGesture(item.id), including: capped ? .subviews : .all)
        .opacity(dragItem == item.id ? 0.4 : 1)
        .offset(dragItem == item.id ? dragTranslation : .zero)
        .zIndex(dragItem == item.id ? 2 : 0)
        .onHover { inside in
            if inside { hovered = item.id } else if hovered == item.id { hovered = nil }
        }
    }

    private func reminderBadge(for item: TodoItem, firing: Date) -> some View {
        let fired = firing <= Date()
        let activeHighlight = !fired || (item.firedUnseen && blinkPhase)
        let label = Calendar.current.isDateInToday(firing)
            ? Self.timeFormatter.string(from: firing)
            : Self.dateTimeFormatter.string(from: firing)
        return HStack(spacing: 3) {
            Image(systemName: fired ? "bell" : "bell.fill")
                .font(.system(size: 8.5, weight: .semibold))
            Text(label)
                .font(Theme.digits(.micro, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(activeHighlight ? Theme.accent : Theme.textTertiary)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(activeHighlight ? Theme.accentSoft : Theme.rowBg, in: Capsule())
        .fixedSize()
        .help(t(.todoRemindLabel))
    }

    @ViewBuilder private var addRow: some View {
        if adding, !Snapshot.active {
            HStack(spacing: 8) {
                SteadyField(text: $draft, placeholder: t(.todosNew), size: 13,
                            focus: $fieldFocused,
                            onSubmit: { commitAndContinue() },
                            onCancel: { endAdd() })
                    .frame(height: 22)
                    .onAppear { fieldFocused = true }
                Button("", action: commit)
                    .keyboardShortcut(.return, modifiers: .command)
                    .opacity(0)
                    .frame(width: 0, height: 0)
                FieldCommitButtons(onCommit: { commit() }, onCancel: { endAdd() })
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.accentBorder, lineWidth: 1))
            .frame(height: 30)
        } else {
            Button { beginAdd() } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                    Text(t(.todosNew))
                        .font(Theme.font(.callout, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer(minLength: 0)
                }
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverHighlight(6, bleed: 6)
        }
    }

    // MARK: - Drag to reorder

    private func dragGesture(_ id: UUID) -> some Gesture {
        DragGesture(minimumDistance: 3, coordinateSpace: .named(Self.listSpace))
            .onChanged { value in
                if dragRejected { return }
                if dragItem == nil {
                    guard abs(value.translation.height) > abs(value.translation.width) else {
                        dragRejected = true
                        return
                    }
                    dragItem = id
                    endAdd()
                    clearConfirms()
                    commitOpenCard()
                }
                dragTranslation = value.translation
                dropIndex = TodoDisplay.clampedInsertion(
                    todos.list.items, dragging: id, rawInsertion: resolveDrop(at: value.location.y),
                    importantFirst: importantOnTop)
            }
            .onEnded { value in
                if dragItem == id { commitDrop(id, resolveDrop(at: value.location.y)) }
                resetDrag()
            }
    }

    private func resolveDrop(at y: CGFloat) -> Int {
        let others = todos.list.items.map(\.id).filter { $0 != dragItem }
        return others.filter { (rowFrames[$0]?.midY ?? .greatestFiniteMagnitude) < y }.count
    }

    private func commitDrop(_ id: UUID, _ toDisplayIndex: Int?) {
        guard let toDisplayIndex else { return }
        withAnimation(Self.sinkAnimation) {
            todos.reorder(dragging: id, toDisplayInsertion: toDisplayIndex,
                          importantFirst: importantOnTop)
        }
    }

    private func resetDrag() {
        dragItem = nil
        dragTranslation = .zero
        dropIndex = nil
        dragRejected = false
    }

    private func indicatorY(for toIndex: Int) -> CGFloat? {
        let ids = TodoDisplay.order(todos.list.items, importantFirst: importantOnTop)
            .map(\.id).filter { $0 != dragItem }
        if ids.isEmpty { return nil }
        if toIndex <= 0 { return rowFrames[ids.first!]?.minY }
        if toIndex >= ids.count { return rowFrames[ids.last!]?.maxY }
        if let a = rowFrames[ids[toIndex - 1]]?.maxY, let b = rowFrames[ids[toIndex]]?.minY { return (a + b) / 2 }
        return rowFrames[ids[toIndex]]?.minY
    }

    @ViewBuilder private var dropIndicatorOverlay: some View {
        if let idx = dropIndex, let y = indicatorY(for: idx) {
            Rectangle()
                .fill(Theme.accent)
                .frame(height: 2)
                .frame(maxWidth: .infinity)
                .offset(y: y - 1)
                .allowsHitTesting(false)
        }
    }

    private func rowFrameReader(_ id: UUID) -> some View {
        GeometryReader { geo in
            Color.clear.preference(key: RowFrameKey.self,
                                   value: [id: geo.frame(in: .named(Self.listSpace))])
        }
    }

    // MARK: - Add & Card lifecycle

    private func beginAdd() {
        guard !Snapshot.active else { return }
        clearConfirms()
        draft = ""
        adding = true
    }

    private func clearConfirms() {
        confirmingDelete = nil
    }

    private func expandCard(_ item: TodoItem) {
        guard !Snapshot.active else { return }
        guard expanded != item.id else { return }
        commitOpenCard()
        endAdd()
        clearConfirms()
        card = TaskCardDraft(text: item.text, note: item.note, important: item.important,
                             reminder: ReminderDraft(date: item.remindAt,
                                                     repeatDays: item.repeatDays))
        expanded = item.id
        onCardExpandedChanged?(true)
    }

    private func collapseCard() {
        let wasExpanded = expanded != nil
        expanded = nil
        card = nil
        if wasExpanded { onCardExpandedChanged?(false) }
    }

    private func commitOpenCard() {
        guard let id = expanded, let item = todos.list.items.first(where: { $0.id == id }) else {
            return collapseCard()
        }
        commitCard(item)
    }

    private func deleteFromCard(_ item: TodoItem) {
        collapseCard()
        todos.delete(item.id)
    }

    private func deleteNow(_ item: TodoItem) {
        if expanded == item.id { collapseCard() }
        if confirmingDelete == item.id { confirmingDelete = nil }
        hovered = nil
        withAnimation(Self.sinkAnimation) { todos.delete(item.id) }
    }

    private func commitCard(_ item: TodoItem) {
        guard let card else { return collapseCard() }
        todos.setText(item.id, to: card.text)
        todos.setNote(item.id, to: card.note)
        withAnimation(Self.sinkAnimation) { todos.setImportant(item.id, card.important) }
        if let date = card.reminder?.date {
            todos.setReminder(item.id, at: date, repeatDays: card.reminder?.repeatDays ?? [])
        } else if item.remindAt != nil {
            todos.clearReminder(item.id)
        }
        collapseCard()
    }

    private func commit() {
        todos.add(text: draft)
        endAdd()
    }

    private func commitAndContinue() {
        guard !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return endAdd() }
        todos.add(text: draft)
        draft = ""
        fieldFocused = true
    }

    private func endAdd() {
        adding = false
        fieldFocused = false
        draft = ""
    }
}
