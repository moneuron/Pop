import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
@MainActor
final class AwakeBackgroundTests {
    private func countingGuard() -> (AppNapGuard, () -> (Int, Int)) {
        var begun = 0, ended = 0
        let napGuard = AppNapGuard(reason: "test", begin: { begun += 1; return NSObject() },
                                   end: { _ in ended += 1 })
        return (napGuard, { (begun, ended) })
    }

    @Test func testTheGuardBeginsAndEndsOneActivityPerTransition() {
        let (napGuard, counts) = countingGuard()
        napGuard.hold(true); napGuard.hold(true)
        #expect(napGuard.isHeld)
        napGuard.hold(false); napGuard.hold(false)
        #expect(!(napGuard.isHeld))
        #expect(counts() == (1, 1))
    }

    @Test func testAwakeHoldsTheGuardWhileOnAndReleasesItWhenTurnedOff() {
        let saved = Snapshot.active; Snapshot.active = true
        defer { Snapshot.active = saved }
        let (napGuard, counts) = countingGuard()
        let awake = KeepAwakeController(demo: true, napGuard: napGuard)
        #expect(napGuard.isHeld)
        awake.deactivate(silent: true)
        #expect(!(napGuard.isHeld))
        #expect(counts() == (1, 1))
    }

    @Test func testLidAloneHoldsTheGuard() async {
        let saved = Snapshot.active; Snapshot.active = true
        defer { Snapshot.active = saved }
        let (napGuard, _) = countingGuard()
        let awake = KeepAwakeController(demo: true, lidApplier: { _ in true }, napGuard: napGuard)
        awake.deactivate(silent: true)
        awake.setLidEnabled(true)
        for _ in 0..<100 where awake.lidChanging { await Task.yield() }
        #expect(awake.lidApplied)
        #expect(napGuard.isHeld)
        awake.setLidEnabled(false)
        for _ in 0..<100 where awake.lidChanging { await Task.yield() }
        #expect(!(awake.lidApplied))
        #expect(!(napGuard.isHeld))
    }

    @Test func testDisablingLidLeavesAwakeRunning() async {
        let saved = Snapshot.active; Snapshot.active = true
        defer { Snapshot.active = saved }
        let awake = KeepAwakeController(demo: true, lidApplier: { _ in true })
        let deadline = awake.until
        awake.setLidEnabled(true)
        for _ in 0..<100 where awake.lidChanging { await Task.yield() }
        #expect(awake.lidApplied)
        awake.setLidEnabled(false)
        for _ in 0..<100 where awake.lidChanging { await Task.yield() }
        #expect(!(awake.lidApplied))
        #expect(awake.isActive)
        #expect(awake.until == deadline)
    }
}
