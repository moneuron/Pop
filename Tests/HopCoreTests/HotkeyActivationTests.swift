import Foundation
import Testing
@testable import HopCore

/// SPEC: docs/spec.md — "Which combination may be claimed".
@Suite(.serialized)
final class HotkeyActivationTests {

    @Test func testEveryActionIsRegistrable() {
        let actions = HotkeyActivation.registrable()
        let expected = ModuleCatalog.modules.reduce(1) { $0 + $1.actions.count }

        #expect(actions.count == expected)
        #expect(actions.contains { $0.storageKey == "hotkey_awake" })
        #expect(actions.contains(ModuleCatalog.panelAction))
    }

    @Test func testASwitchedOffModuleClaimsNothing() {
        let actions = HotkeyActivation.registrable(inactiveModules: ["awake"])
        #expect(!(actions.contains { $0.storageKey == "hotkey_awake" }))
        #expect(actions.contains { $0.storageKey == "hotkey_keyboardLock" }, "another module keeps its key")
    }

    @Test func testThePanelKeepsItsKeyWhateverIsSwitchedOff() {
        let actions = HotkeyActivation.registrable(
            inactiveModules: Set(ModuleCatalog.allIDs))
        #expect(actions == [ModuleCatalog.panelAction])
    }

    @Test func testTheMasterSwitchClaimsNothingAndLeavesTheChoicesAlone() {
        #expect(HotkeyActivation.registrable(masterOn: false).isEmpty)

        let chosen = HotkeyActivation.registrable(inactiveModules: ["awake"])
        #expect(!(chosen.contains { $0.storageKey == "hotkey_awake" }))
        #expect((HotkeyActivation.registrable(masterOn: true, inactiveModules: ["awake"])) == (chosen), "switching on again brings back exactly the earlier choice")
    }

    @Test func testThePanelKeyCanBeSwitchedOff() {
        let panel = ModuleCatalog.panelAction
        #expect(HotkeyActivation.combo(stored: nil, for: panel) == panel.defaultCombo)
        #expect((HotkeyActivation.combo(stored: "", for: panel)) == nil)
        let custom = ModuleCombo(keyCode: 5, modifiers: ModuleCombo.control)
        #expect(HotkeyActivation.combo(stored: "\(custom.modifiers):\(custom.keyCode)", for: panel) == custom)
        #expect(HotkeyActivation.combo(stored: "garbage", for: panel) == panel.defaultCombo)
    }
}
