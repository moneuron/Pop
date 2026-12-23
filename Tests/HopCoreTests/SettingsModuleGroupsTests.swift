import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class SettingsModuleGroupsTests {
    @Test func testEveryModuleAppearsExactlyOnceInLogicalGroups() {
        let groups = ModuleCatalog.settingsGroups(in: [])
        #expect(groups.map(\.id) == ["time", "system", "network"])
        let ids = groups.flatMap(\.modules)
        #expect(ids.count == Set(ids).count)
        #expect(Set(ids) == Set(ModuleCatalog.allIDs))
        #expect(groups.first { $0.id == "time" }?.modules == ["todos"])
        #expect(Set(groups.first { $0.id == "system" }?.modules ?? []) == ["awake", "keyboard"])
        #expect(Set(groups.first { $0.id == "network" }?.modules ?? []) == ["vpn", "torrent"])
    }

    @Test func testPanelOrderWinsWithinEachGroupWithoutMovingBetweenGroups() {
        let groups = ModuleCatalog.settingsGroups(in: ["vpn", "todos", "keyboard", "awake"])
        #expect(groups.first?.modules == ["todos"])
        #expect(groups.first { $0.id == "system" }?.modules == ["keyboard", "awake"])
        #expect(groups.last?.modules.first == "vpn")
        #expect(groups.map(\.id) == ["time", "system", "network"])
    }

    @Test func testUnknownDuplicateAndMissingPanelIDsNeverDropOrDuplicateModules() {
        let groups = ModuleCatalog.settingsGroups(in: ["unknown", "apps:custom", "keyboard", "keyboard"])
        #expect(groups.flatMap(\.modules).count == ModuleCatalog.allIDs.count)
        #expect(Set(groups.flatMap(\.modules)) == Set(ModuleCatalog.allIDs))
        #expect(groups.first { $0.id == "system" }?.modules.first == "keyboard")
        #expect(groups == ModuleCatalog.settingsGroups(in: ["keyboard"]))
    }
}
