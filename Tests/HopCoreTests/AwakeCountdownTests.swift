import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class AwakeCountdownTests {
    @Test func testTheRowShowsWholeMinutesRoundedUp() {
        #expect(AwakeCountdown.minutes(remaining: 61) == 2)
        #expect(AwakeCountdown.minutes(remaining: 60) == 1)
        #expect(AwakeCountdown.minutes(remaining: 1) == 1)
        #expect(AwakeCountdown.minutes(remaining: 0) == 1)
    }

    /// An endless session shows the same sign for hours; publishing a heartbeat
    /// for it redraws the panel and the menu bar for nothing.
    @Test func testAnEndlessSessionNeverPublishes() {
        #expect(!(AwakeCountdown.publishes(remaining: nil, shown: nil)))
        #expect(!(AwakeCountdown.publishes(remaining: nil, shown: 5)))
    }

    @Test func testSecondsInsideOneMinuteDoNotPublish() {
        #expect(!(AwakeCountdown.publishes(remaining: 610, shown: 11)))
        #expect(!(AwakeCountdown.publishes(remaining: 601, shown: 11)))
    }

    @Test func testCrossingAMinutePublishesOnce() {
        #expect(AwakeCountdown.publishes(remaining: 599, shown: 11))
        #expect(!(AwakeCountdown.publishes(remaining: 599, shown: 10)))
    }
}
