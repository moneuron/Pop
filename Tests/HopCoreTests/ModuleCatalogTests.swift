import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class ModuleCatalogTests {

    @Test func testIdentifiersAreUniqueAndMatchThePanelDefaults() {
        let ids = ModuleCatalog.modules.map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(ids == ["awake", "vpn", "keyboard", "todos", "torrent"])
    }

    @Test func testOnlyModulesAKeyCanShowCarryAnAction() {
        let withActions = ModuleCatalog.modules.filter { !$0.actions.isEmpty }.map(\.id)
        #expect(Set(withActions) == ["awake", "keyboard"])
        for module in ModuleCatalog.modules where !module.actions.isEmpty {
            #expect((module.actions.filter { $0.id == "open" }.count) == (1), "module \(module.id)")
        }
    }

    @Test func testOnlyTheOpeningActionsCarryADefaultCombo() {
        let withDefaults = ModuleCatalog.modules
            .flatMap(\.actions)
            .filter { $0.defaultCombo != nil }
            .map(\.storageKey)
        #expect(Set(withDefaults) == ["hotkey_awake", "hotkey_keyboardLock"])
        #expect((ModuleCatalog.panelAction.defaultCombo) != nil)
    }

    @Test func testNoTwoActionsShipTheSameCombination() {
        let combos = (ModuleCatalog.allActions).compactMap(\.defaultCombo)
        var seen: [ModuleCombo: String] = [:]
        for action in ModuleCatalog.allActions {
            guard let combo = action.defaultCombo else { continue }
            #expect((seen[combo]) == nil, "\(action.id) ships the combination of \(seen[combo] ?? "")")
            seen[combo] = action.id
        }
        #expect(Set(combos).count == combos.count)
    }

    @Test func testHotKeyIdentifiersAreUnique() {
        var ids = ModuleCatalog.modules.flatMap(\.actions).map(\.hotKeyID)
        ids.append(ModuleCatalog.panelAction.hotKeyID)
        #expect(Set(ids).count == ids.count)
    }

    @Test func testStorageKeysOfKeptModulesAreUnchanged() {
        #expect(ModuleCatalog.panelAction.storageKey == "hotkey_panel")
        #expect(ModuleCatalog.module("awake")?.actions.first?.storageKey == "hotkey_awake")
        #expect(ModuleCatalog.module("keyboard")?.actions.first?.storageKey == "hotkey_keyboardLock")
    }

    @Test func testModulesThatShipHiddenAreTheOptInOnes() {
        let hidden = ModuleCatalog.modules.filter(\.hiddenOnFirstRun).map(\.id)
        #expect(Set(hidden) == ["vpn"])
    }

    @Test func testStorageKeysAreUniqueSoTwoActionsCannotShareASavedCombo() {
        var keys = ModuleCatalog.modules.flatMap(\.actions).map(\.storageKey)
        keys.append(ModuleCatalog.panelAction.storageKey)
        #expect(Set(keys).count == keys.count)
    }

    @Test func testAnActionIsItsOwnIdentityInASet() throws {
        let all = ModuleCatalog.modules.flatMap(\.actions)
        let actions = Set(all)
        #expect(actions.count == all.count)
        #expect(actions.contains(try #require(ModuleCatalog.open("awake"))))
        #expect(!(actions.contains(ModuleCatalog.panelAction)))
    }

    @Test func testGuideLettersAreUnique() {
        let letters = Dictionary(uniqueKeysWithValues: ModuleCatalog.modules.map { ($0.id, $0.guideLetter) })
        #expect(letters["awake"] == "a")
        #expect(letters["keyboard"] == "k")
        #expect(letters["vpn"] == "n")
        #expect(letters["torrent"] == "d")
        #expect(letters["todos"] == "l")
        #expect(Set(letters.values).count == letters.count)
    }

    @Test func testGuideCodeCarriesOnlyWhatTheUserStillSees() {
        #expect(ModuleCatalog.guideCode(shown: ["awake", "vpn", "todos"]) == "anl")
        #expect(ModuleCatalog.guideCode(shown: []) == "")
        #expect(ModuleCatalog.guideCode(shown: ["nothing-of-the-sort"]) == "")
    }

    @Test func testTheOpenActionIsReachableByModuleIdentifier() {
        #expect(ModuleCatalog.open("awake") == ModuleCatalog.module("awake")?.openAction)
        #expect(ModuleCatalog.open("awake")?.storageKey == "hotkey_awake")
        #expect((ModuleCatalog.open("nothing-of-the-sort")) == nil)
    }

    @Test func testTheOnboardingGroupsCoverEveryModuleExactlyOnce() {
        let listed = ModuleCatalog.onboardingGroups.flatMap(\.modules)
        #expect((Set(listed).count) == (listed.count), "a module is listed twice")
        #expect(Set(listed) == Set(ModuleCatalog.allIDs))
        #expect(ModuleCatalog.onboardingGroups.allSatisfy { !$0.modules.isEmpty })
    }

    @Test func testEveryModuleWithSettingsIsAModuleThatExists() {
        let ids = Set(ModuleCatalog.allIDs)
        for id in ModuleCatalog.modulesWithSettings {
            #expect(ids.contains(id), "no module answers to \(id)")
        }
        #expect(ModuleCatalog.hasSettings("awake"))
        #expect(ModuleCatalog.hasSettings("todos"))
        #expect(ModuleCatalog.hasSettings("vpn"))
        #expect(ModuleCatalog.hasSettings("torrent"))
        #expect(!(ModuleCatalog.hasSettings("keyboard")))
        #expect(!(ModuleCatalog.hasSettings("nothing-of-the-sort")))
    }

    @Test func testTheDefaultOrderIsMadeOfRealModules() {
        let order = ModuleCatalog.defaultModuleOrder.split(separator: ",").map(String.init)
        #expect((Set(order).count) == (order.count), "a module is listed twice")
        for id in order {
            #expect((ModuleCatalog.module(id)) != nil, "\(id) is in the order and not in the catalog")
        }
    }

    @Test func testNoKeptModuleNeedsScreenRecording() {
        #expect(ModuleCatalog.needsScreenRecording.isEmpty)
    }

    @Test func testEveryOnboardingGroupNamesItsTitle() {
        let ids = ModuleCatalog.onboardingGroups.map(\.titleID)
        #expect((Set(ids).count) == (ids.count), "two groups share a title")
        for id in ids {
            #expect(!(id.isEmpty), "a group with no title is a screen with no heading")
        }
    }

    @Test func testTheWizardShowsEveryModule() {
        let shown = Set(ModuleCatalog.onboardingGroups.flatMap(\.modules))
        for module in ModuleCatalog.modules {
            #expect(shown.contains(module.id), "\(module.id) is in no onboarding group")
        }
    }
}
