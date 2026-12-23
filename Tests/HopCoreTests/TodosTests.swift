import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class TodosTests {

    // MARK: - TodoList model

    @Test func testAddAppendsAtBottomAndReturnsID() {
        var list = TodoList.empty
        let first = list.add(text: "buy milk")
        let second = list.add(text: "call bank")

        #expect((first) != nil)
        #expect((second) != nil)
        #expect(list.items.map(\.text) == ["buy milk", "call bank"])
        #expect(list.items.first?.id == first)
        #expect(list.items.last?.id == second)
    }

    @Test func testAddTrimsWhitespace() {
        var list = TodoList.empty
        list.add(text: "  padded  ")
        #expect(list.items.first?.text == "padded")
    }

    @Test func testAddEmptyOrWhitespaceIsNoOp() {
        var list = TodoList.empty
        #expect((list.add(text: "")) == nil)
        #expect((list.add(text: "   \n")) == nil)
        #expect(list.items.isEmpty)
    }

    @Test func testNewItemIsNotDone() {
        var list = TodoList.empty
        list.add(text: "task")
        #expect(list.items.first?.done == false)
    }

    @Test func testToggleFlipsDoneAndKeepsPosition() {
        var list = TodoList.empty
        list.add(text: "a")
        let bID = list.add(text: "b")!
        list.add(text: "c")

        list.toggle(bID)

        #expect((list.items.map(\.text)) == (["a", "b", "c"]), "completing keeps order")
        #expect(list.items[1].done == true)

        list.toggle(bID)
        #expect((list.items[1].done) == (false), "toggle is symmetric")
        #expect(list.items.map(\.text) == ["a", "b", "c"])
    }

    @Test func testToggleUnknownIDIsNoOp() {
        var list = TodoList.empty
        list.add(text: "a")
        list.toggle(UUID())
        #expect(list.items.first?.done == false)
    }

    @Test func testDeleteRemovesByID() {
        var list = TodoList.empty
        let aID = list.add(text: "a")!
        list.add(text: "b")

        list.delete(aID)

        #expect(list.items.map(\.text) == ["b"])
    }

    @Test func testDeleteUnknownIDIsNoOp() {
        var list = TodoList.empty
        list.add(text: "a")
        list.delete(UUID())
        #expect(list.items.count == 1)
    }

    // MARK: - Reordering: move(from:to:)

    @Test func testMoveReordersItems() {
        var list = TodoList.empty
        list.add(text: "a")
        list.add(text: "b")
        list.add(text: "c")

        list.move(from: 0, to: 2)   // a to the end
        #expect(list.items.map(\.text) == ["b", "c", "a"])
    }

    @Test func testMoveClampsDestinationPastTheEnd() {
        var list = TodoList.empty
        list.add(text: "a")
        list.add(text: "b")
        list.add(text: "c")

        list.move(from: 2, to: 99)   // clamps to last
        #expect(list.items.map(\.text) == ["a", "b", "c"])

        list.move(from: 0, to: 99)
        #expect(list.items.map(\.text) == ["b", "c", "a"])
    }

    @Test func testMoveFromOutOfRangeIsNoOp() {
        var list = TodoList.empty
        list.add(text: "a")
        list.add(text: "b")

        list.move(from: 5, to: 0)
        #expect(list.items.map(\.text) == ["a", "b"])
    }

    // MARK: - Completed items and the next day

    private let day = 86_400.0

    @Test func testToggleStampsDoneAtAndUntoggleClearsIt() {
        var list = TodoList.empty
        let id = list.add(text: "a")!
        let ticked = Date(timeIntervalSince1970: 1_000)

        list.toggle(id, now: ticked)
        #expect(list.items[0].doneAt == ticked)

        list.toggle(id, now: ticked + 10)
        #expect((list.items[0].doneAt) == nil)
    }

    @Test func testSweepLiftsYesterdaysCompletedAndKeepsTodays() {
        var list = TodoList.empty
        let open = list.add(text: "open")!
        let yesterday = list.add(text: "yesterday")!
        let today = list.add(text: "today")!
        let dayStart = Date(timeIntervalSince1970: 10 * day)
        list.toggle(yesterday, now: dayStart - 3_600)
        list.toggle(today, now: dayStart + 3_600)

        let swept = list.sweepCompleted(before: dayStart, now: dayStart + 7_200)

        #expect(swept.map(\.id) == [yesterday])
        #expect(list.items.map(\.id) == [open, today])
    }

    @Test func testSweepKeepsListOrderOfTheRest() {
        var list = TodoList.empty
        let a = list.add(text: "a")!
        let b = list.add(text: "b")!
        let c = list.add(text: "c")!
        let dayStart = Date(timeIntervalSince1970: 10 * day)
        list.toggle(a, now: dayStart - 1)
        list.toggle(c, now: dayStart - 1)

        list.sweepCompleted(before: dayStart, now: dayStart)

        #expect(list.items.map(\.id) == [b])
    }

    @Test func testSweepStampsUndatedCompletedItemsInsteadOfLiftingThem() {
        // A completed item saved by a build that kept no date: it is not
        // swept on sight but dated now, and goes the day after like any other.
        var list = TodoList(items: [TodoItem(text: "old", done: true)])
        let dayStart = Date(timeIntervalSince1970: 10 * day)
        let now = dayStart + 60

        let swept = list.sweepCompleted(before: dayStart, now: now)

        #expect(swept.isEmpty)
        #expect(list.items[0].doneAt == now)
        #expect(list.sweepCompleted(before: dayStart + day, now: now + day).map(\.text) == ["old"])
        #expect(list.items.isEmpty)
    }

    @Test func testSweepKeepsARepeatingTaskTickedOff() {
        // A task that repeats is not finished because this week's instance was
        // ticked: the reminder rolls it back to active on its next weekday.
        // Sweeping it would take the repeat with it, and `reconcile` sweeps
        // BEFORE it rolls reminders forward — so the task would be gone for good.
        var list = TodoList.empty
        let id = list.add(text: "bins out")!
        let dayStart = Date(timeIntervalSince1970: 10 * day)
        list.setReminder(id, at: dayStart + 5 * day, repeatDays: [2])
        list.toggle(id, now: dayStart - 3_600)

        let swept = list.sweepCompleted(before: dayStart, now: dayStart)

        #expect(swept.isEmpty)
        #expect(list.items.map(\.id) == [id])
    }

    @Test func testSweepOfNothingReturnsEmptyAndChangesNothing() {
        var list = TodoList.empty
        list.add(text: "a")
        let before = list
        #expect(list.sweepCompleted(before: Date(), now: Date()).isEmpty)
        #expect(list == before)
    }

    @Test func testDoneAtRoundTripsAndDecodesWhenMissing() throws {
        var list = TodoList.empty
        let id = list.add(text: "a")!
        list.toggle(id, now: Date(timeIntervalSince1970: 1_000))
        let data = try JSONEncoder().encode(list)
        #expect(try JSONDecoder().decode(TodoList.self, from: data) == list)

        let legacy = Data(#"{"items":[{"id":"11111111-2222-4333-8444-555555555555","text":"x","done":true}]}"#.utf8)
        let decoded = try JSONDecoder().decode(TodoList.self, from: legacy)
        #expect(decoded.items[0].done == true)
        #expect((decoded.items[0].doneAt) == nil)
    }

    @Test func testArchiveAppendsAcrossCalls() throws {
        let first = TodoItem(text: "first", done: true)
        let second = TodoItem(text: "second", done: true)
        try TodosStore.archive([first], to: dir)
        try TodosStore.archive([second], to: dir)
        try TodosStore.archive([], to: dir)   // nothing to add writes nothing

        let raw = try Data(contentsOf: dir.appendingPathComponent("todos-archive.json"))
        let archived = try JSONDecoder().decode(TodoList.self, from: raw)
        #expect(archived.items == [first, second])
    }

    @Test func testArchiveMovesAnUndecodableArchiveAsideAndStartsOver() throws {
        let fileURL = dir.appendingPathComponent("todos-archive.json")
        try Data([0xFF, 0x00]).write(to: fileURL)
        let item = TodoItem(text: "kept", done: true)

        try TodosStore.archive([item], to: dir)

        #expect(FileManager.default.fileExists(atPath: dir.appendingPathComponent("todos-archive.json.bak").path))
        let archived = try JSONDecoder().decode(TodoList.self, from: try Data(contentsOf: fileURL))
        #expect(archived.items == [item])
    }

    @Test func testReorderedListPersistsThroughTheStore() throws {
        var list = TodoList.empty
        list.add(text: "a")
        list.add(text: "b")
        list.add(text: "c")
        list.move(from: 0, to: 2)   // [b, c, a]

        try TodosStore.save(list, to: dir)

        #expect(TodosStore.load(from: dir).items.map(\.text) == ["b", "c", "a"])
    }

    // MARK: - TodosStore

    private var dir: URL!

    init() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("TodosStoreTests-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: dir)
        dir = nil
    }

    @Test func testLoadFromEmptyDirectoryReturnsEmpty() {
        #expect(TodosStore.load(from: dir) == .empty)
    }

    @Test func testSaveThenLoadRoundTrips() throws {
        var list = TodoList.empty
        let id = list.add(text: "ship 8.4")!
        list.add(text: "write tests")
        list.toggle(id)

        try TodosStore.save(list, to: dir)

        #expect(TodosStore.load(from: dir) == list)
    }

    @Test func testTolerantDecodeOfMissingItemsKeyYieldsEmpty() throws {
        let fileURL = dir.appendingPathComponent("todos.json")
        try Data("{}".utf8).write(to: fileURL)

        let loaded = TodosStore.load(from: dir)

        #expect(loaded == .empty)
        // A well-formed (if minimal) file decodes — it is NOT treated as
        // corrupt, so no backup is written.
        #expect(!(FileManager.default.fileExists(atPath: dir.appendingPathComponent("todos.json.bak").path)))
    }

    @Test func testLoadOfGarbageBytesReturnsEmptyAndBacksUpTheFile() throws {
        let fileURL = dir.appendingPathComponent("todos.json")
        let garbage = Data([0xFF, 0x00, 0xDE, 0xAD, 0xBE, 0xEF])
        try garbage.write(to: fileURL)

        let loaded = TodosStore.load(from: dir)

        #expect(loaded == .empty)
        let bakURL = dir.appendingPathComponent("todos.json.bak")
        #expect(FileManager.default.fileExists(atPath: bakURL.path))
        #expect(try Data(contentsOf: bakURL) == garbage)
        #expect(!(FileManager.default.fileExists(atPath: fileURL.path)))
    }

    @Test func testLoadOfGarbageBytesReplacesAnOlderBackup() throws {
        let fileURL = dir.appendingPathComponent("todos.json")
        let bakURL = dir.appendingPathComponent("todos.json.bak")
        try Data("stale backup".utf8).write(to: bakURL)
        let garbage = Data([0x01, 0x02, 0x03])
        try garbage.write(to: fileURL)

        let loaded = TodosStore.load(from: dir)

        #expect(loaded == .empty)
        #expect(try Data(contentsOf: bakURL) == garbage)
    }

    /// A file that EXISTS but cannot be read (a directory in its place) is
    /// backed up before the next save can overwrite it, not silently dropped.
    @Test func testLoadOfUnreadableFileBacksItUpBeforeOverwrite() throws {
        let fileURL = dir.appendingPathComponent("todos.json")
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: false)

        let loaded = TodosStore.load(from: dir)

        #expect(loaded == .empty)
        let bakURL = dir.appendingPathComponent("todos.json.bak")
        #expect(FileManager.default.fileExists(atPath: bakURL.path))
        #expect(!(FileManager.default.fileExists(atPath: fileURL.path)))
    }

    // MARK: - Note, reminder and importance fields

    /// A file written before these fields existed must load with defaults. A
    /// decode failure would move the user's list aside as a .bak.
    @Test func testDecodesLegacyItemWithoutNewKeys() throws {
        let json = Data("""
        {"items":[{"id":"0E7A6E1A-0000-4000-8000-000000000001","text":"a","done":true}]}
        """.utf8)

        let list = try JSONDecoder().decode(TodoList.self, from: json)

        #expect(list.items.count == 1)
        #expect(list.items[0].note == "")
        #expect((list.items[0].remindAt) == nil)
        #expect(list.items[0].repeatDays == [])
        #expect((list.items[0].snoozedUntil) == nil)
        #expect((list.items[0].firedAt) == nil)
        #expect(!(list.items[0].firedUnseen))
        #expect(!(list.items[0].important))
    }

    @Test func testWeekdaysAreSortedDeduplicatedAndRangeChecked() {
        #expect(TodoItem.normalizedWeekdays([7, 1, 1, 0, 8, 4, -2]) == [1, 4, 7])
        #expect(TodoItem.normalizedWeekdays([]) == [])
    }

    @Test func testDecodeNormalizesStoredWeekdays() throws {
        let json = Data("""
        {"items":[{"id":"0E7A6E1A-0000-4000-8000-000000000002","text":"a","done":false,\
        "repeatDays":[5,2,2,99]}]}
        """.utf8)

        let list = try JSONDecoder().decode(TodoList.self, from: json)

        #expect(list.items[0].repeatDays == [2, 5])
    }

    // MARK: - Editing mutators

    @Test func testSetTextTrimsAndRejectsBlank() {
        var list = TodoList(items: [TodoItem(text: "a")])
        let id = list.items[0].id

        list.setText(id, to: "  new title  ")
        #expect(list.items[0].text == "new title")

        list.setText(id, to: "   ")
        #expect((list.items[0].text) == ("new title"), "a blank commit never wipes the title")
    }

    @Test func testSetNoteStoresTheComment() {
        var list = TodoList(items: [TodoItem(text: "a")])
        let id = list.items[0].id

        list.setNote(id, to: "  ask for the second copy  ")

        #expect(list.items[0].note == "ask for the second copy")
    }

    @Test func testSetReminderNormalizesWeekdaysAndClearsAStaleFiring() {
        var list = TodoList(items: [TodoItem(text: "a", firedAt: .distantPast, firedUnseen: true)])
        let id = list.items[0].id
        let when = Date(timeIntervalSinceReferenceDate: 800_000_000)

        list.setReminder(id, at: when, repeatDays: [5, 2, 2])

        #expect(list.items[0].remindAt == when)
        #expect(list.items[0].repeatDays == [2, 5])
        #expect((list.items[0].firedAt) == nil, "a re-armed reminder is not an old firing")
        #expect(!(list.items[0].firedUnseen))
    }

    @Test func testClearReminderRemovesEveryTraceOfIt() {
        var list = TodoList(items: [TodoItem(text: "a", remindAt: Date(), repeatDays: [3],
                                             snoozedUntil: Date(), firedUnseen: true)])
        let id = list.items[0].id

        list.clearReminder(id)

        #expect((list.items[0].remindAt) == nil)
        #expect(list.items[0].repeatDays == [])
        #expect((list.items[0].snoozedUntil) == nil)
        #expect(!(list.items[0].firedUnseen))
    }

    @Test func testSnoozeSetsTheNewFiringAndClearsTheUnseenMark() {
        var list = TodoList(items: [TodoItem(text: "a", remindAt: Date(), firedUnseen: true)])
        let id = list.items[0].id
        let until = Date(timeIntervalSinceReferenceDate: 900_000_000)

        list.snooze(id, until: until)

        #expect(list.items[0].snoozedUntil == until)
        #expect(!(list.items[0].firedUnseen), "snoozing is an acknowledgement")
    }

    @Test func testAcknowledgeClearsEveryUnseenFiring() {
        var list = TodoList(items: [TodoItem(text: "a", firedUnseen: true),
                                    TodoItem(text: "b", firedUnseen: true)])

        do { let _v = list.acknowledgeFirings(); #expect(_v) }
        #expect(!(list.hasUnseenFiring))
        do { let _v = !(list.acknowledgeFirings()); #expect(_v, "nothing left to acknowledge") }
    }

    @Test func testUnknownIDIsANoOpForEveryMutator() {
        var list = TodoList(items: [TodoItem(text: "a")])
        let before = list
        let stranger = UUID()

        list.setText(stranger, to: "x")
        list.setNote(stranger, to: "x")
        list.setImportant(stranger, true)
        list.setReminder(stranger, at: Date(), repeatDays: [1])
        list.clearReminder(stranger)
        list.snooze(stranger, until: Date())

        #expect(list == before)
    }

    @Test func testNewFieldsSurviveTheStoreRoundTrip() throws {
        let at = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let list = TodoList(items: [
            TodoItem(text: "a", note: "call first", remindAt: at, repeatDays: [3, 5],
                     firedAt: at, firedUnseen: true, important: true)
        ])

        try TodosStore.save(list, to: dir)

        #expect(TodosStore.load(from: dir) == list)
    }
}
