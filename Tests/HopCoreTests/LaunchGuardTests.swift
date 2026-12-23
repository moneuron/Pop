import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class LaunchGuardTests {
    private var defaults: UserDefaults!

    init() {
        defaults = UserDefaults(suiteName: "LaunchGuardTests")!
        defaults.removePersistentDomain(forName: "LaunchGuardTests")
    }

    deinit {
        defaults.removePersistentDomain(forName: "LaunchGuardTests")
        try? FileManager.default.removeItem(at: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/LaunchGuardTests.plist"))
    }

    @Test func testFirstLaunchIsNotCrashLoop() {
        #expect(!(LaunchGuard.registerLaunch(defaults: defaults)))
    }

    @Test func testThresholdTriggersSafeMode() {
        #expect(!(LaunchGuard.registerLaunch(defaults: defaults))) // 1
        #expect(!(LaunchGuard.registerLaunch(defaults: defaults))) // 2
        #expect(LaunchGuard.registerLaunch(defaults: defaults))  // 3 — crash loop
    }

    @Test func testMarkStableResetsCounter() {
        _ = LaunchGuard.registerLaunch(defaults: defaults)
        _ = LaunchGuard.registerLaunch(defaults: defaults)
        LaunchGuard.markStable(defaults: defaults)
        #expect(!(LaunchGuard.registerLaunch(defaults: defaults)))
    }

    @Test func testStaysInSafeModeWhileCrashing() {
        for _ in 1...3 { _ = LaunchGuard.registerLaunch(defaults: defaults) }
        // safe mode crashed too — the next launch is safe mode again
        #expect(LaunchGuard.registerLaunch(defaults: defaults))
    }
}
