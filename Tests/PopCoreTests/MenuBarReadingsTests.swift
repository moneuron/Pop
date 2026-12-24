import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class MenuBarReadingsTests {
    @Test func testDefaultsKeepNewReadingsOff() {
        let settings = MenuBarReadings.decode("")
        #expect(settings.enabled.isEmpty)
        #expect(settings.order == MenuBarMetric.allCases)
        #expect(settings.layout == .rotating)
    }

    @Test func testPersistenceAndOrderSurviveReload() {
        var settings = MenuBarReadings()
        settings.enabled = [.vpn, .torrents]
        settings.move(.vpn, by: -1)
        settings.layout = .together
        settings.detailed = true
        #expect(MenuBarReadings.decode(settings.encoded) == settings)
    }

    @Test func testUnknownAndDuplicateEntriesDoNotLoseKnownPreferences() {
        let settings = MenuBarReadings.decode("{\"order\":[\"vpn\",\"future\",\"vpn\"],\"enabled\":[\"vpn\",\"future\"],\"layout\":\"future\"}")
        #expect(settings.order.first == .vpn)
        #expect(Set(settings.order).count == MenuBarMetric.allCases.count)
        #expect(settings.enabled == [.vpn])
        #expect(settings.layout == .rotating)
    }

    @Test func testMoveAtEdgesIsSafeAndCorruptStorageUsesDefaults() {
        var settings = MenuBarReadings()
        settings.move(.awake, by: -1)
        #expect(settings.order.first == .awake)
        #expect(MenuBarReadings.decode("not json") == MenuBarReadings())
    }

    @Test func testModuleFiltering() {
        var settings = MenuBarReadings()
        settings.enabled = [.vpn, .awake, .torrents]
        #expect(settings.visible(inactive: ["vpn"]) == [.awake, .torrents])
        #expect(settings.visible(inactive: []) == [.awake, .vpn, .torrents])
    }

    @Test func testWideRowsRotateWithoutDroppingSelectedReadings() {
        var settings = MenuBarReadings()
        settings.layout = .together
        #expect(!(settings.rotates(texts: ["30m", "✓"])))
        #expect(settings.rotates(texts: Array(repeating: "awake 30m", count: 12)))
    }
}
