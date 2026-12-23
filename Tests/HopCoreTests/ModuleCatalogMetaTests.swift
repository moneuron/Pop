import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class ModuleCatalogMetaTests {
    @Test func testEventTappersCostAccessibility() {
        #expect(ModuleCatalogMeta.permissions(for: "keyboard").contains(.accessibility))
    }

    @Test func testFreeModulesCostNothing() {
        for module in ["awake", "vpn", "todos", "torrent"] {
            #expect(ModuleCatalogMeta.permissions(for: module).isEmpty, Comment(rawValue: module))
        }
    }

    @Test func testAdaptiveUnionCoversOnlyEnabled() {
        let perms = ModuleCatalogMeta.permissions(forEnabled: ["awake", "keyboard"])
        #expect(perms == [.accessibility])
        let none = ModuleCatalogMeta.permissions(forEnabled: ["awake", "todos"])
        #expect(none == [])
    }

    @Test func testEveryCatalogModuleDecides() {
        let ids = Set(ModuleCatalog.allIDs)
        for key in ModuleCatalogMeta.permissionNeeds.keys {
            #expect(ids.contains(key), "permission row for unknown module \(key)")
        }
        for key in ModuleCatalogMeta.agentControllable {
            #expect(ids.contains(key), "automation row for unknown module \(key)")
        }
    }

    @Test func testShortcutOptInExcludesKeyless() {
        #expect(!(ModuleCatalogMeta.hasShortcutOptIn("todos")))
        #expect(ModuleCatalogMeta.hasShortcutOptIn("awake"))
        #expect(ModuleCatalogMeta.hasShortcutOptIn("keyboard"))
    }
}
