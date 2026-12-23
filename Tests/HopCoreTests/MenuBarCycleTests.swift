import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class MenuBarCycleTests {
    private func date(_ seconds: TimeInterval) -> Date {
        Date(timeIntervalSinceReferenceDate: seconds)
    }

    // MARK: - Whose turn it is

    @Test func testASingleReadingKeepsTheLine() {
        // nothing to take turns with: the answer is the same at every moment
        #expect(MenuBarCycle.index(count: 1, now: date(0)) == 0)
        #expect(MenuBarCycle.index(count: 1, now: date(7.3)) == 0)
        #expect(MenuBarCycle.index(count: 1, now: date(999)) == 0)
    }

    @Test func testTwoReadingsAlternateEveryFiveSeconds() {
        #expect(MenuBarCycle.index(count: 2, now: date(0)) == 0)
        #expect(MenuBarCycle.index(count: 2, now: date(4.9)) == 0)
        #expect(MenuBarCycle.index(count: 2, now: date(5)) == 1)
        #expect(MenuBarCycle.index(count: 2, now: date(9.9)) == 1)
        #expect(MenuBarCycle.index(count: 2, now: date(10)) == 0)
    }

    @Test func testThreeReadingsGoRound() {
        #expect(MenuBarCycle.index(count: 3, now: date(2)) == 0)
        #expect(MenuBarCycle.index(count: 3, now: date(7)) == 1)
        #expect(MenuBarCycle.index(count: 3, now: date(12)) == 2)
        #expect(MenuBarCycle.index(count: 3, now: date(17)) == 0)
    }

    @Test func testTheTurnIsAFunctionOfTheClockNotOfCallOrder() {
        // two redraws at the same instant must agree, and a redraw that arrives
        // late must not shift the rotation
        let moment = date(123.4)
        #expect(MenuBarCycle.index(count: 2, now: moment) == MenuBarCycle.index(count: 2, now: moment))
    }

    // MARK: - The handover

    @Test func testTheDigitsAreFullyLegibleThroughTheMiddleOfATurn() {
        #expect(MenuBarCycle.opacity(now: date(2.5)) == 1)
        #expect(MenuBarCycle.opacity(now: date(7.5)) == 1)
    }

    @Test func testTheDigitsVanishExactlyOnTheBoundary() {
        #expect(abs((MenuBarCycle.opacity(now: date(5))) - (0)) <= 0.0001)
        #expect(abs((MenuBarCycle.opacity(now: date(10))) - (0)) <= 0.0001)
    }

    @Test func testTheFadeIsHalfOutAndHalfIn() {
        // a quarter second either side of the boundary, half legible
        #expect(abs((MenuBarCycle.opacity(now: date(4.875))) - (0.5)) <= 0.01)
        #expect(abs((MenuBarCycle.opacity(now: date(5.125))) - (0.5)) <= 0.01)
    }

    @Test func testOpacityNeverLeavesItsRange() {
        for step in stride(from: 0.0, through: 20.0, by: 0.05) {
            let value = MenuBarCycle.opacity(now: date(step))
            #expect((value) >= (0))
            #expect((value) <= (1))
        }
    }

    // MARK: - When the fine tick is needed

    @Test func testTheFineTickIsAskedForJustBeforeAHandover() {
        // the fade starts a quarter second before the boundary
        #expect(abs((MenuBarCycle.untilFade(now: date(1))) - (3.75)) <= 0.001)
        #expect(abs((MenuBarCycle.untilFade(now: date(4.5))) - (0.25)) <= 0.001)
    }

    @Test func testInsideTheFadeThereIsNothingToWaitFor() {
        #expect(abs((MenuBarCycle.untilFade(now: date(4.9))) - (0)) <= 0.001)
        #expect(abs((MenuBarCycle.untilFade(now: date(5))) - (0)) <= 0.001)
        // and while the digits are still climbing back in
        #expect(abs((MenuBarCycle.untilFade(now: date(5.1))) - (0)) <= 0.001)
    }
}
