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
        let savedInactive = defaults.object(forKey: ModuleActivation.inactiveKey)
        let saved = keys.map { defaults.object(forKey: $0) }
        let snapshot = Snapshot.active
        Snapshot.active = true
        defer {
            Snapshot.active = snapshot
            if let savedInactive { defaults.set(savedInactive, forKey: ModuleActivation.inactiveKey) }
            else { defaults.removeObject(forKey: ModuleActivation.inactiveKey) }
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: ModuleActivation.inactiveKey)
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
        let savedInactive = defaults.object(forKey: ModuleActivation.inactiveKey)
        let saved = keys.map { defaults.object(forKey: $0) }
        let snapshot = Snapshot.active
        Snapshot.active = true
        defer {
            Snapshot.active = snapshot
            if let savedInactive { defaults.set(savedInactive, forKey: ModuleActivation.inactiveKey) }
            else { defaults.removeObject(forKey: ModuleActivation.inactiveKey) }
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: ModuleActivation.inactiveKey)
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
        ModuleActivation.set("vpn", active: false)
        #expect(!(vpn.isWatched))
    }
}
