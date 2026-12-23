import Foundation
import Testing
@testable import HopCore

/// Pressing "start" on the drawing layer twice ran `tccutil reset` twice, and
/// the second reset threw away whatever the first had let the user decide —
/// with no dialog on screen to show that anything had been asked at all.
@Suite(.serialized)
final class PermissionAskTests {

    @Test func testHopsRowIsDroppedOnlyOnTheFirstAskOfARun() {
        for trigger in PermissionAsk.Trigger.allCases {
            #expect((PermissionAsk.plan(trigger, askedThisRun: false, droppedThisRun: false)?.dropsTheRow) == (true), "\(trigger)")
            #expect(PermissionAsk.plan(trigger, askedThisRun: true, droppedThisRun: true)?.dropsTheRow != true, "\(trigger)")
        }
    }

    @Test func testAFeatureStoppedByTheMissingPermissionAsksOncePerRun() {
        let first = PermissionAsk.plan(.featureStopped, askedThisRun: false, droppedThisRun: false)
        #expect(first == PermissionAsk.Plan(dropsTheRow: true, requests: true, opens: nil))
        #expect((PermissionAsk.plan(.featureStopped, askedThisRun: true, droppedThisRun: true)) == nil)
    }

    @Test func testAModuleThatReadsTheScreenOpensThePermissionsPageEveryTime() {
        let first = PermissionAsk.plan(.screenModule, askedThisRun: false, droppedThisRun: false)
        #expect(first == PermissionAsk.Plan(dropsTheRow: true, requests: true, opens: .permissionsPage))
        let again = PermissionAsk.plan(.screenModule, askedThisRun: true, droppedThisRun: true)
        #expect(again == PermissionAsk.Plan(dropsTheRow: false, requests: true, opens: .permissionsPage))
    }

    /// Once Hop's row has been dropped and asked for, the switch is in System
    /// Settings, and a request would only pull Hop back in front of it.
    @Test func testAButtonGoesToSystemSettingsOnceTheRowHasBeenDropped() {
        let first = PermissionAsk.plan(.button, askedThisRun: false, droppedThisRun: false)
        #expect(first == PermissionAsk.Plan(dropsTheRow: true, requests: true, opens: nil))
        let again = PermissionAsk.plan(.button, askedThisRun: true, droppedThisRun: true)
        #expect(again == PermissionAsk.Plan(dropsTheRow: false, requests: false, opens: .systemSettings))
    }
}
