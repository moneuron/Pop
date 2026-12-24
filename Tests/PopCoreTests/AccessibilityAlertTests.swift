import Foundation
import Testing
@testable import PopCore

/// What the panel owes the user about accessibility, and what the watchdog does
/// under a live keyboard lock.
@Suite(.serialized)
final class AccessibilityAlertTests {

    // MARK: - The alert

    @Test func testNothingIsOwedWhileThePermissionWorks() {
        #expect(AccessibilityVerdict.alert(granted: true, wasGrantedBefore: true,
                                       suppressionProven: true) == .none)
    }

    @Test func testAPermissionNeverGivenIsMissing() {
        #expect(AccessibilityVerdict.alert(granted: false, wasGrantedBefore: false,
                                       suppressionProven: nil) == .missing)
    }

    @Test func testAPermissionThatUsedToWorkIsLost() {
        #expect(AccessibilityVerdict.alert(granted: false, wasGrantedBefore: true,
                                       suppressionProven: nil) == .lost)
    }

    @Test func testATrustedProcessThatSuppressesNothingIsStale() {
        #expect(AccessibilityVerdict.alert(granted: true, wasGrantedBefore: true,
                                       suppressionProven: false) == .stale)
    }

    @Test func testAnUnmeasuredPermissionIsNotCalledStale() {
        #expect(AccessibilityVerdict.alert(granted: true, wasGrantedBefore: false,
                                       suppressionProven: nil) == .none)
    }

    @Test func testARefusalOutranksAnOldMeasurement() {
        #expect(AccessibilityVerdict.alert(granted: false, wasGrantedBefore: true,
                                       suppressionProven: false) == .lost)
    }

    // MARK: - Whether the panel carries it

    @Test func testAWorkingPermissionCarriesNoBanner() {
        #expect(!(AccessibilityVerdict.showsBanner(.none, featureWasBlocked: true)))
    }

    @Test func testAPermissionNeverNeededIsNotAnnounced() {
        #expect(!(AccessibilityVerdict.showsBanner(.missing, featureWasBlocked: false)))
    }

    @Test func testAMissingPermissionIsAnnouncedOnceItStopsSomething() {
        #expect(AccessibilityVerdict.showsBanner(.missing, featureWasBlocked: true))
    }

    @Test func testNoStateIsAnnouncedBeforeItStopsSomething() {
        #expect(!(AccessibilityVerdict.showsBanner(.lost, featureWasBlocked: false)))
        #expect(!(AccessibilityVerdict.showsBanner(.stale, featureWasBlocked: false)))
    }

    @Test func testEveryBrokenStateIsAnnouncedOnceItDoes() {
        #expect(AccessibilityVerdict.showsBanner(.lost, featureWasBlocked: true))
        #expect(AccessibilityVerdict.showsBanner(.stale, featureWasBlocked: true))
    }

    // MARK: - The watchdog

    @Test func testALiveTapIsLeftAlone() {
        #expect(TapWatchdog.step(tapEnabled: true, reArmedLastTick: false) == .fine)
        #expect(TapWatchdog.step(tapEnabled: true, reArmedLastTick: true) == .fine)
    }

    @Test func testATapFoundOffIsArmedAgain() {
        #expect(TapWatchdog.step(tapEnabled: false, reArmedLastTick: false) == .reArm)
    }

    @Test func testATapThatStaysOffAfterBeingArmedEndsTheLock() {
        #expect(TapWatchdog.step(tapEnabled: false, reArmedLastTick: true) == .giveUp)
    }
}
