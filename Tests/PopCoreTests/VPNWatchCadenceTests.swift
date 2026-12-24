import Foundation
import Testing
@testable import PopCore

/// What the VPN module does between announcements, and what an announcement
/// makes it do.
@Suite(.serialized)
final class VPNWatchCadenceTests {

    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func decide(panelOpen: Bool = false, tracking: Bool = false, vanished: Bool = false,
                        lastChange: Date? = nil, readAgo: TimeInterval = 0) -> VPNWatchCadence {
        VPNWatchCadence.decide(panelOpen: panelOpen, tracking: tracking, vanished: vanished,
                               lastChange: lastChange,
                               lastListRead: now.addingTimeInterval(-readAgo), now: now)
    }

    // MARK: - Resting

    @Test func testIdlesWithNothingConnectedAndNothingOnScreen() {
        let plan = decide()
        #expect(plan.interval == VPNWatchCadence.idleInterval)
        #expect(!(plan.readsList))
    }

    @Test func testTheIdleFloorStillReadsTheListEventually() {
        #expect(decide(readAgo: VPNWatchCadence.idleInterval).readsList)
    }

    @Test func testATunnelUpIsMeasuredEveryFewSecondsWithoutRereadingTheList() {
        let plan = decide(tracking: true, readAgo: 4)
        #expect(plan.interval == VPNWatchCadence.watchInterval)
        #expect(!(plan.readsList))
    }

    @Test func testTheOpenPanelReadsTheListEveryTick() {
        let plan = decide(panelOpen: true)
        #expect(plan.interval == VPNWatchCadence.watchInterval)
        #expect(plan.readsList)
    }

    /// Free to learn and unambiguous: the list is already out of date.
    @Test func testAVanishedInterfaceReadsTheListAheadOfTheFloor() {
        #expect(decide(tracking: true, vanished: true).readsList)
    }

    // MARK: - After an announcement

    @Test func testAnAnnouncementReadsTheListAndSpeedsUp() {
        let plan = decide(lastChange: now)
        #expect(plan.interval == VPNWatchCadence.burstInterval)
        #expect(plan.readsList)
    }

    /// The point of the window: the signal precedes the tunnel, so the module has
    /// to keep looking after it rather than read once and settle.
    @Test func testTheWindowKeepsReadingUntilItRunsOut() {
        let inside = decide(lastChange: now.addingTimeInterval(-(VPNWatchCadence.burst - 1)))
        #expect(inside.interval == VPNWatchCadence.burstInterval)
        #expect(inside.readsList)
    }

    @Test func testTheWindowRunsOutAndTheModuleSettlesBack() {
        let after = decide(lastChange: now.addingTimeInterval(-VPNWatchCadence.burst))
        #expect(after.interval == VPNWatchCadence.idleInterval)
        #expect(!(after.readsList))
    }

    @Test func testTheWindowSettlesBackToWatchingWhileATunnelIsUp() {
        let after = decide(tracking: true, lastChange: now.addingTimeInterval(-VPNWatchCadence.burst))
        #expect(after.interval == VPNWatchCadence.watchInterval)
    }

    // MARK: - Announcements arriving together

    /// A tunnel coming up moves several keys at once, each arriving on its own.
    @Test func testASecondAnnouncementRidesOnTheFirstOnesReading() {
        #expect(!(VPNWatchCadence.worthReading(
            lastListRead: now.addingTimeInterval(-VPNWatchCadence.coalesce / 2), now: now)))
    }

    @Test func testAnAnnouncementAfterAQuietMomentEarnsItsOwnReading() {
        #expect(VPNWatchCadence.worthReading(
            lastListRead: now.addingTimeInterval(-1), now: now))
    }

    // MARK: - The shape of the whole thing

    /// The announcement has to beat the old behaviour by enough to be worth the
    /// machinery, and the floor has to stay behind it.
    @Test func testTheWindowIsFasterThanTheFloorByAnOrderOfMagnitude() {
        #expect((VPNWatchCadence.burstInterval * 10) < (VPNWatchCadence.idleInterval))
        #expect((VPNWatchCadence.burst) < (VPNWatchCadence.idleInterval))
    }
}
