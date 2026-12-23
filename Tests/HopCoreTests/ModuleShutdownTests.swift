import Foundation
import Testing
@testable import HopCore

/// SPEC: docs/spec.md — "Switching a module off".
@Suite(.serialized)
final class ModuleShutdownTests {

    @Test func testAnIdleModuleIsSwitchedOffWithoutAQuestion() {
        let quiet = ModuleShutdown.Activity()
        for module in ModuleCatalog.allIDs {
            #expect((ModuleShutdown.consequence(module: module, activity: quiet)) == nil, Comment(rawValue: module))
            #expect(!(ModuleShutdown.needsConfirmation(module: module, activity: quiet)), Comment(rawValue: module))
        }
    }

    @Test func testEachBusyModuleNamesWhatItWillStop() {
        #expect(ModuleShutdown.consequence(module: "timer",
                                       activity: .init(timerRunning: true)) == .countdownStops)
        #expect(ModuleShutdown.consequence(module: "awake",
                                       activity: .init(keepAwakeActive: true)) == .sleepAllowedAgain)
        #expect(ModuleShutdown.consequence(module: "tracker",
                                       activity: .init(trackerRunning: true)) == .openStretchFiled)
        #expect(ModuleShutdown.consequence(module: "torrent",
                                       activity: .init(activeDownloads: 2)) == .downloadsPause)
        #expect(ModuleShutdown.consequence(module: "todos",
                                       activity: .init(armedReminders: 1)) == .remindersGoQuiet)
    }

    @Test func testTheTwoJobModulesShareTheirSentence() {
        #expect(ModuleShutdown.consequence(module: "convert",
                                       activity: .init(converterBusy: true)) == .jobFinishesInItsWindow)
        #expect(ModuleShutdown.consequence(module: "archive",
                                       activity: .init(archiveRunning: true)) == .jobFinishesInItsWindow)
    }

    @Test func testAModuleAnswersOnlyForItself() {
        let busy = ModuleShutdown.Activity(timerRunning: true, keepAwakeActive: true,
                                           trackerRunning: true, activeDownloads: 3,
                                           converterBusy: true, archiveRunning: true,
                                           armedReminders: 5)
        #expect((ModuleShutdown.consequence(module: "clipboard", activity: busy)) == nil)
        #expect((ModuleShutdown.consequence(module: "system", activity: busy)) == nil)
        #expect((ModuleShutdown.consequence(module: "vpn", activity: busy)) == nil)
        #expect((ModuleShutdown.consequence(module: "nothing-of-the-sort", activity: busy)) == nil)
        #expect(ModuleShutdown.consequence(module: "timer", activity: busy) == .countdownStops)
    }

    @Test func testPausedDownloadsAreNotBusy() {
        #expect((ModuleShutdown.consequence(module: "torrent",
                                                activity: .init(activeDownloads: 0))) == nil)
    }
}
