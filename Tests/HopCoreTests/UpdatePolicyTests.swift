import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class UpdatePolicyTests {
    private let threshold: TimeInterval = 20 * 60

    /// A fully idle machine: past the quiet window, nothing running.
    private func canInstall(
        critical: Bool = false,
        timerBusy: Bool = false,
        keepAwakeActive: Bool = false,
        panelOpen: Bool = false,
        converterBusy: Bool = false,
        secondsSinceInteraction: TimeInterval = 20 * 60
    ) -> Bool {
        UpdateInstallPolicy.canInstall(
            critical: critical,
            timerBusy: timerBusy,
            keepAwakeActive: keepAwakeActive,
            panelOpen: panelOpen,
            converterBusy: converterBusy,
            secondsSinceInteraction: secondsSinceInteraction,
            idleThreshold: threshold
        )
    }

    // MARK: - install allowed

    @Test func testIdleUnusedMachineInstalls() {
        #expect(canInstall())
    }

    @Test func testInstallsExactlyAtThreshold() {
        #expect(canInstall(secondsSinceInteraction: threshold))
    }

    // MARK: - non-critical blockers

    @Test func testRecentInteractionBlocks() {
        #expect(!(canInstall(secondsSinceInteraction: threshold - 1)))
        #expect(!(canInstall(secondsSinceInteraction: 0)))
    }

    @Test func testKeepAwakeBlocks() {
        #expect(!(canInstall(keepAwakeActive: true)))
    }

    @Test func testOpenPanelBlocks() {
        #expect(!(canInstall(panelOpen: true)))
    }

    @Test func testActiveConversionBlocks() {
        #expect(!(canInstall(converterBusy: true)))
    }

    // MARK: - the timer is sacred, even for critical

    @Test func testRunningTimerBlocksNonCritical() {
        #expect(!(canInstall(timerBusy: true)))
    }

    @Test func testRunningTimerBlocksEvenCritical() {
        #expect(!(canInstall(critical: true, timerBusy: true)))
    }

    // MARK: - critical bypasses the soft blockers

    @Test func testCriticalIgnoresRecentUseAndPanel() {
        #expect(canInstall(
            critical: true,
            keepAwakeActive: false,
            panelOpen: true,
            converterBusy: false,
            secondsSinceInteraction: 0
        ))
    }

    @Test func testCriticalCannotInterruptConversionOrOtherActiveWork() {
        #expect(!(canInstall(critical: true, converterBusy: true)))
        for critical in [true, false] {
            #expect(!(UpdateInstallPolicy.canInstall(critical: critical, timerBusy: false,
                keepAwakeActive: false, panelOpen: false, converterBusy: false,
                secondsSinceInteraction: 100000, operationsBusy: true)))
        }
    }

    // MARK: - ActivityTracker

    @Test func testTrackerStartsIdle() {
        let t = ActivityTracker()
        // .distantPast → an enormous idle age, well past any threshold
        #expect((t.secondsSinceInteraction(now: Date(timeIntervalSince1970: 0))) > (threshold))
    }

    @Test func testNoteResetsIdleAge() {
        let t = ActivityTracker()
        let now = Date(timeIntervalSince1970: 10_000)
        t.note(at: now)
        #expect(abs((t.secondsSinceInteraction(now: now)) - (0)) <= 0.001)
        #expect(abs((t.secondsSinceInteraction(now: now.addingTimeInterval(300))) - (300)) <= 0.001)
    }

    @Test func testNoteNeverMovesStampBackwards() {
        let t = ActivityTracker()
        let later = Date(timeIntervalSince1970: 10_000)
        t.note(at: later)
        t.note(at: later.addingTimeInterval(-500)) // stale, out-of-order event
        // still measured from the later stamp, not the earlier one
        #expect(abs((t.secondsSinceInteraction(now: later)) - (0)) <= 0.001)
    }
    @Test func testTimedAwakeAlwaysDefersButEndlessCanUpdate() {
        for critical in [true, false] {
            #expect(!(UpdateInstallPolicy.canInstall(critical: critical, timerBusy: false,
                keepAwakeActive: true, panelOpen: false, converterBusy: false,
                secondsSinceInteraction: 100000)))
            #expect(UpdateInstallPolicy.canInstall(critical: critical, timerBusy: false,
                keepAwakeActive: true, panelOpen: false, converterBusy: false,
                secondsSinceInteraction: 100000, keepAwakeEndless: true))
        }
    }

}
