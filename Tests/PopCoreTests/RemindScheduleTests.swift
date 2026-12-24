import Foundation
import Testing
@testable import PopCore

/// Reminder arithmetic: when a repeating reminder fires next, what a firing does
/// to an item, and how a list is brought back to a truthful state after the Mac
/// was asleep or shut down.
@Suite(.serialized)
final class RemindScheduleTests {

    // A fixed calendar and zone so the assertions do not drift with the machine.
    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()

    private func date(_ string: String) -> Date {
        let f = DateFormatter()
        f.calendar = cal
        f.timeZone = cal.timeZone
        f.locale = cal.locale
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: string)!
    }

    // MARK: - next()

    @Test func testNextIsLaterTodayWhenTodayIsListedAndTheTimeHasNotPassed() {
        // 2026-07-28 is a Tuesday (weekday 3).
        let next = RemindSchedule.next(after: date("2026-07-28 09:00"), hour: 15, minute: 0,
                                       weekdays: [3], calendar: cal)
        #expect(next == date("2026-07-28 15:00"))
    }

    @Test func testNextSkipsToTheNextListedDayWhenTodaysTimeHasPassed() {
        // Tuesday 16:00, repeating Tue + Thu → Thursday.
        let next = RemindSchedule.next(after: date("2026-07-28 16:00"), hour: 15, minute: 0,
                                       weekdays: [3, 5], calendar: cal)
        #expect(next == date("2026-07-30 15:00"))
    }

    @Test func testNextWrapsAcrossTheWeekEnd() {
        // Saturday, repeating Mondays only → the coming Monday.
        let next = RemindSchedule.next(after: date("2026-08-01 20:00"), hour: 8, minute: 30,
                                       weekdays: [2], calendar: cal)
        #expect(next == date("2026-08-03 08:30"))
    }

    @Test func testNextWithASingleWeekdayIsAFullWeekLater() {
        let next = RemindSchedule.next(after: date("2026-07-28 15:01"), hour: 15, minute: 0,
                                       weekdays: [3], calendar: cal)
        #expect(next == date("2026-08-04 15:00"))
    }

    @Test func testNextIsNilForAnEmptyWeekdaySet() {
        #expect((RemindSchedule.next(after: date("2026-07-28 09:00"), hour: 15, minute: 0,
                                         weekdays: [], calendar: cal)) == nil)
    }

    @Test func testNextIgnoresImpossibleWeekdays() {
        // A hand-edited file could carry anything; 99 must not silently win.
        let next = RemindSchedule.next(after: date("2026-07-28 09:00"), hour: 15, minute: 0,
                                       weekdays: [99, 3], calendar: cal)
        #expect(next == date("2026-07-28 15:00"))
    }

    @Test func testNextHandlesTheSpringForwardGap() {
        // Europe/Berlin loses 02:00–03:00 on 2027-03-28, a Sunday (weekday 1).
        // A 02:30 reminder must land on a real instant rather than vanish.
        let next = RemindSchedule.next(after: date("2027-03-27 12:00"), hour: 2, minute: 30,
                                       weekdays: [1], calendar: cal)
        #expect((next) != nil)
        #expect(cal.component(.day, from: next!) == 28)
    }

    // MARK: - fired()

    @Test func testFiredOneShotKeepsItsTimeAndMarksUnseen() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"))

        let out = RemindSchedule.fired(item, now: date("2026-07-28 15:00"), calendar: cal)

        #expect((out.remindAt) == (date("2026-07-28 15:00")), "the past time stays, struck through")
        #expect(out.firedAt == date("2026-07-28 15:00"))
        #expect(out.firedUnseen)
        #expect(!(out.done))
    }

    @Test func testFiredRepeatingRollsForwardAndUnticksDone() {
        let item = TodoItem(text: "a", done: true,
                            remindAt: date("2026-07-28 15:00"), repeatDays: [3, 5])

        let out = RemindSchedule.fired(item, now: date("2026-07-28 15:00"), calendar: cal)

        #expect(out.remindAt == date("2026-07-30 15:00"))
        #expect(!(out.done), "a repeating task comes back as active")
        #expect(out.firedUnseen)
    }

    @Test func testFiredClearsASnooze() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"),
                            snoozedUntil: date("2026-07-28 15:10"))

        let out = RemindSchedule.fired(item, now: date("2026-07-28 15:10"), calendar: cal)

        #expect((out.snoozedUntil) == nil)
    }

    // MARK: - reconcile()

    @Test func testReconcileFiresAPastOneShotExactlyOnce() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"))

        let first = RemindSchedule.reconcile(item, now: date("2026-07-28 18:00"), calendar: cal)
        #expect(first.firedUnseen)

        // The user saw it and the app relaunches days later: it must NOT fire again.
        var seen = first
        seen.firedUnseen = false
        let second = RemindSchedule.reconcile(seen, now: date("2026-08-05 09:00"), calendar: cal)
        #expect(!(second.firedUnseen))
    }

    @Test func testReconcileCollapsesAWeekOfMissedRepeatsIntoOneUnseenFiring() {
        // Mac off from Tue the 28th to Wed Aug 5th; daily reminder at 09:00.
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 09:00"),
                            repeatDays: [1, 2, 3, 4, 5, 6, 7])

        let out = RemindSchedule.reconcile(item, now: date("2026-08-05 12:00"), calendar: cal)

        #expect(out.firedUnseen)
        #expect((out.remindAt) == (date("2026-08-06 09:00")), "rolled to the next future slot")
    }

    @Test func testReconcileLeavesAFutureReminderAlone() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"))

        let out = RemindSchedule.reconcile(item, now: date("2026-07-28 09:00"), calendar: cal)

        #expect(out == item)
    }

    @Test func testReconcileLeavesAnItemWithoutAReminderAlone() {
        let item = TodoItem(text: "a", note: "no reminder here")

        let out = RemindSchedule.reconcile(item, now: date("2026-07-28 09:00"), calendar: cal)

        #expect(out == item)
    }

    @Test func testReconcileFiresAPassedSnooze() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"),
                            snoozedUntil: date("2026-07-28 15:10"),
                            firedAt: date("2026-07-28 15:00"))

        let out = RemindSchedule.reconcile(item, now: date("2026-07-28 15:11"), calendar: cal)

        #expect((out.snoozedUntil) == nil)
        #expect(out.firedUnseen)
    }

    @Test func testReconcileLeavesALiveSnoozeAlone() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"),
                            snoozedUntil: date("2026-07-28 15:10"),
                            firedAt: date("2026-07-28 15:00"))

        let out = RemindSchedule.reconcile(item, now: date("2026-07-28 15:05"), calendar: cal)

        #expect(out == item)
    }

    // MARK: - nextFullHour() — a new reminder must never start in the past

    @Test func testNextFullHourIsTheComingHour() {
        #expect(RemindSchedule.nextFullHour(after: date("2026-07-28 10:20"), calendar: cal) == date("2026-07-28 11:00"))
    }

    @Test func testNextFullHourRollsIntoTomorrowLateAtNight() {
        // the bug: clamping the hour to 23 produced 23:00, already in the past
        #expect(RemindSchedule.nextFullHour(after: date("2026-07-28 23:40"), calendar: cal) == date("2026-07-29 00:00"))
    }

    @Test func testNextFullHourOnTheHourGoesToTheNextOne() {
        #expect(RemindSchedule.nextFullHour(after: date("2026-07-28 10:00"), calendar: cal) == date("2026-07-28 11:00"))
    }

    // MARK: - replacing() — the bug that made a typed time silently wrong

    @Test func testReplacingMinuteKeepsTheHourEvenWhenTheMinuteIsEarlier() {
        // The regression: Calendar's own date(bySetting:) returned 23:17 here.
        let out = RemindSchedule.replacing(.minute, with: 17,
                                           in: date("2026-07-28 22:30"), calendar: cal)
        #expect(out == date("2026-07-28 22:17"))
    }

    @Test func testReplacingHourKeepsTheMinuteAndTheDay() {
        let out = RemindSchedule.replacing(.hour, with: 9,
                                           in: date("2026-07-28 22:30"), calendar: cal)
        #expect(out == date("2026-07-28 09:30"))
    }

    @Test func testReplacingClampsOutOfRangeValues() {
        #expect(RemindSchedule.replacing(.hour, with: 99,
                                                in: date("2026-07-28 10:00"), calendar: cal) == date("2026-07-28 23:00"))
        #expect(RemindSchedule.replacing(.minute, with: -5,
                                                in: date("2026-07-28 10:30"), calendar: cal) == date("2026-07-28 10:00"))
    }

    @Test func testReplacingAnythingElseLeavesTheDateAlone() {
        let original = date("2026-07-28 10:30")
        #expect(RemindSchedule.replacing(.day, with: 3, in: original, calendar: cal) == original)
    }

    // MARK: - effectiveFiring()

    @Test func testEffectiveFiringPrefersTheSnooze() {
        let item = TodoItem(text: "a", remindAt: date("2026-07-28 15:00"),
                            snoozedUntil: date("2026-07-28 15:10"))

        #expect(RemindSchedule.effectiveFiring(item) == date("2026-07-28 15:10"))
    }

    @Test func testEffectiveFiringIsNilWithoutAReminder() {
        #expect((RemindSchedule.effectiveFiring(TodoItem(text: "a"))) == nil)
    }

    // MARK: - list-level reconciliation

    @Test func testListReconciliationReportsWhetherAnythingChanged() {
        var list = TodoList(items: [TodoItem(text: "a", remindAt: date("2026-07-28 15:00")),
                                    TodoItem(text: "b")])

        do { let _v = list.reconcileReminders(now: date("2026-07-28 16:00"), calendar: cal); #expect(_v) }
        #expect(list.hasUnseenFiring)

        do { let _v = !(list.reconcileReminders(now: date("2026-07-28 17:00"), calendar: cal)); #expect(_v, "nothing left to fire — the caller must not save again") }
    }
}
