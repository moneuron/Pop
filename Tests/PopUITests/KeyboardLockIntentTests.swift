import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
@MainActor
final class KeyboardLockIntentTests {
    @Test func testChipLightsOnClickWhileTheProbeRuns() {
        let lock = KeyboardLockController()
        lock.trusted = { true }
        lock.installTapHook = { true }
        var finish: ((Bool) -> Void)?
        lock.proofHook = { finish = $0 }
        lock.lock(seconds: 300)
        #expect(lock.locking == 300)
        #expect(!(lock.isLocked))
        #expect((finish) != nil)
        // a second click while proving changes nothing
        var secondAnswer: Bool?
        lock.lock(seconds: 900) { secondAnswer = $0 }
        #expect(secondAnswer == false)
        #expect(lock.locking == 300)
        #expect(lock.duration == 300)
        UserDefaults.standard.removeObject(forKey: KeyboardLockController.durationKey)
    }
}
