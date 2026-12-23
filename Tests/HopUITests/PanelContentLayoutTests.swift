import AppKit
import HopCore
import SwiftUI
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class PanelContentLayoutTests {
    private let migrationKeys = [SettingsKey.trackerTabSeeded, SettingsKey.todosSeeded,
                                 SettingsKey.moduleVisibilityMigrated, SettingsKey.canonicalLayoutSeeded,
                                 SettingsKey.optInModulesSeeded, SettingsKey.optInModulesSeeded170]

    @Test func testSingleSpaceRemovesTheWholeServiceHeader() {
        let keys = [SettingsKey.panelTabs, "activeSpaceID", "onboardingDone",
                    Theme.themeKey, SettingsKey.appLanguage] + migrationKeys
        let defaults = UserDefaults.standard
        let saved = keys.map { defaults.object(forKey: $0) }
        let wasSnapshot = Snapshot.active
        defer {
            Snapshot.active = wasSnapshot
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        for key in migrationKeys { defaults.set(true, forKey: key) }
        defaults.set(false, forKey: "onboardingDone")
        Snapshot.active = true
        let tab = PanelTab(icon: "house", moduleKeys: ModuleCatalog.allIDs)
        let single = panelHeight(tabs: [tab])
        let multiple = panelHeight(tabs: [tab, PanelTab(icon: "clock", moduleKeys: [])])
        #expect(abs((multiple - single) - (50)) <= 1, "A single space must remove the 34pt header and its 16pt gap")
    }

    private func panelHeight(tabs: [PanelTab]) -> CGFloat {
        UserDefaults.standard.set(PanelTabsModel(tabs: tabs, hidden: []).encoded(), forKey: SettingsKey.panelTabs)
        let model = AppModel(preview: true)
        let view = PanelView(initial: .firstSpace).environmentObject(model)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.nsImage?.size.height ?? 0
    }
}
