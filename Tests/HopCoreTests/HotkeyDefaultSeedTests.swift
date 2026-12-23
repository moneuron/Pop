import Foundation
import Testing
@testable import HopCore

/// SPEC: docs/spec.md — "Which combination may be claimed".
@Suite(.serialized)
final class HotkeyDefaultSeedTests {
    private func makeDefaults() -> UserDefaults {
        let suite = "HotkeyDefaultSeedTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private let controlOption = ModuleCombo.control | ModuleCombo.option

    private var actions: [ModuleAction] {
        [
            ModuleAction(id: "open", storageKey: "hotkey_timer", hotKeyID: 2,
                         defaultCombo: ModuleCombo(keyCode: 17, modifiers: controlOption)),
            ModuleAction(id: "open", storageKey: "hotkey_awake", hotKeyID: 3,
                         defaultCombo: ModuleCombo(keyCode: 0, modifiers: controlOption)),
            ModuleAction(id: "muteMic", storageKey: "hotkey_mute", hotKeyID: 9),
        ]
    }

    @Test func testAFreshInstallIsLeftAloneSoEverythingStaysOn() {
        let defaults = makeDefaults()
        #expect(HotkeyDefaultSeed.run(defaults: defaults, freshInstall: true, actions: actions) == 0)
        #expect((defaults.string(forKey: "hotkey_timer")) == nil)
        #expect((defaults.string(forKey: "hotkey_awake")) == nil)
    }

    @Test func testAnUpdateFreezesTheCombosItEffectivelyHad() {
        let defaults = makeDefaults()
        #expect(HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions) == 2)
        #expect(defaults.string(forKey: "hotkey_timer") == "\(controlOption):17")
        #expect((defaults.string(forKey: "hotkey_mute")) == nil, "an action with no factory combo needs no freeze")
    }

    @Test func testAKeyTheUserAlreadyTouchedIsNeverRewritten() {
        let defaults = makeDefaults()
        defaults.set("custom", forKey: "hotkey_timer")
        defaults.set("", forKey: "hotkey_awake")
        HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions)
        #expect(defaults.string(forKey: "hotkey_timer") == "custom")
        #expect(defaults.string(forKey: "hotkey_awake") == "")
    }

    @Test func testTheInstallClassIsCapturedOnlyOnce() {
        let defaults = makeDefaults()
        HotkeyDefaultSeed.run(defaults: defaults, freshInstall: true, actions: actions)
        #expect(HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions) == 0)
        #expect((defaults.string(forKey: "hotkey_timer")) == nil, "a fresh install stays fresh once the wizard is behind it")
    }

    @Test func testAModuleAddedByALaterUpdateFreezesForAnUpdatedInstall() {
        let defaults = makeDefaults()
        HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions)
        let added = ModuleAction(id: "open", storageKey: "hotkey_newmodule", hotKeyID: 50,
                                 defaultCombo: ModuleCombo(keyCode: 5, modifiers: controlOption))
        #expect(HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions + [added]) == 1)
        #expect(defaults.string(forKey: "hotkey_newmodule") == "\(controlOption):5")
    }

    @Test func testFreezingIsSteadyOnceEverythingIsWritten() {
        let defaults = makeDefaults()
        HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions)
        #expect(HotkeyDefaultSeed.run(defaults: defaults, freshInstall: false, actions: actions) == 0)
    }
}
