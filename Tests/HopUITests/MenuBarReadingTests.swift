import AppKit
import HopCore
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class MenuBarReadingTests {
    @Test func testLiveAwakeVPNAndTorrentReadings() {
        let model = AppModel(preview: true)
        let awake = MenuBarReading.live(.awake, model: model, detailed: true, lang: .en)
        #expect(!(awake.value.isEmpty))
        #expect(awake.value != "—")
        #expect(!(awake.label.isEmpty))

        let vpn = MenuBarReading.live(.vpn, model: model, detailed: false, lang: .en)
        #expect(vpn.tooltip(lang: .en).contains(vpn.value))
    }

    @Test func testExpandedHostWidthIsNotFrozenIntoTheReadings() throws {
        let defaults = UserDefaults.standard
        let keys = [SettingsKey.menuBarReadings, SettingsKey.menuBarIconOnly, SettingsKey.panelTabs]
        let saved = keys.map { defaults.object(forKey: $0) }
        let snapshot = Snapshot.active
        Snapshot.active = true
        defer {
            Snapshot.active = snapshot
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: SettingsKey.panelTabs)
        defaults.set(false, forKey: SettingsKey.menuBarIconOnly)
        var config = MenuBarReadings()
        config.enabled = [.awake]
        defaults.set(config.encoded, forKey: SettingsKey.menuBarReadings)
        let model = AppModel(preview: true)
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.isVisible = false
        defer { NSStatusBar.system.removeStatusItem(item) }
        let controller = StatusItemController(model: model, statusItem: item)
        controller.refreshButton()
        let compactWidth = item.length
        item.length = 1200
        controller.freezeMenuBarReadings()
        controller.refreshButton()
        #expect(item.length == compactWidth)
    }

    @Test func testVPNReadingKeepsWatchingWithoutLegacyMark() {
        let defaults = UserDefaults.standard
        let keys = [SettingsKey.menuBarReadings, SettingsKey.menuBarIconOnly,
                    SettingsKey.vpnMenuBarMark, SettingsKey.panelTabs]
        let saved = keys.map { defaults.object(forKey: $0) }
        let snapshot = Snapshot.active
        Snapshot.active = true
        defer {
            Snapshot.active = snapshot
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: SettingsKey.panelTabs)
        defaults.set(false, forKey: SettingsKey.vpnMenuBarMark)
        defaults.set(false, forKey: SettingsKey.menuBarIconOnly)
        var config = MenuBarReadings()
        config.enabled = [.vpn]
        defaults.set(config.encoded, forKey: SettingsKey.menuBarReadings)
        let vpn = VPNController(demo: true)
        #expect(vpn.isWatched)
        defaults.set(true, forKey: SettingsKey.menuBarIconOnly)
        #expect(!(vpn.isWatched))
        defaults.set(false, forKey: SettingsKey.menuBarIconOnly)
        var tabs = PanelTabsModel.migrate(moduleOrder: ["vpn"])
        tabs.setHidden("vpn", hidden: true)
        defaults.set(tabs.encoded(), forKey: SettingsKey.panelTabs)
        #expect(!(vpn.isWatched))
    }
}
