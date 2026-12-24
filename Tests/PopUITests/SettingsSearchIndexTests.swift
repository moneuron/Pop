import Foundation
import Testing
@testable import Pop

/// SPEC: docs/spec.md — "Settings window", the search field.
/// The settings window has thirty pages and no way to jump to one. The search
/// field filters the sidebar's pages by the words each page answers to, so a
/// question like "where is the shortcut" is answered by typing it.
@Suite(.serialized)
final class SettingsSearchIndexTests {
    private func entry(_ section: String, _ title: String, _ keywords: String = "") -> SettingsSearchEntry {
        SettingsSearchEntry(section: section, title: title, keywords: keywords)
    }

    @Test func testEmptyQueryKeepsEveryPage() {
        let entries = [entry("general", "general"), entry("module.clipboard", "clipboard")]
        #expect(SettingsSearchIndex.filter(entries, query: "") == entries)
        #expect(SettingsSearchIndex.filter(entries, query: "   ") == entries)
    }

    @Test func testQueryMatchesTheTitle() {
        let entries = [entry("general", "general"), entry("module.clipboard", "clipboard")]
        let found = SettingsSearchIndex.filter(entries, query: "clip")
        #expect(found.map(\.section) == ["module.clipboard"])
    }

    @Test func testQueryMatchesTheKeywords() {
        // The hotkeys page answers to "shortcut" even though the word is not
        // in its title: the keywords carry what the page holds.
        let entries = [entry("hotkeys", "hotkeys", "hotkeys shortcut key chord")]
        #expect(SettingsSearchIndex.filter(entries, query: "shortcut").count == 1)
    }

    @Test func testMatchIgnoresCaseAndDiacritics() {
        let entries = [entry("module.clipboard", "буфер обмена", "буфер обмена")]
        #expect(SettingsSearchIndex.filter(entries, query: "БУФЕР").count == 1)
        let accented = [entry("module.clipboard", "presse-papiers", "presse-papiers")]
        #expect(SettingsSearchIndex.filter(accented, query: "presse").count == 1)
    }

    @Test func testNoMatchLeavesNothing() {
        let entries = [entry("general", "general"), entry("module.clipboard", "clipboard")]
        #expect(SettingsSearchIndex.filter(entries, query: "zzz").isEmpty)
    }

    @Test func testFilterKeepsTheSidebarOrder() {
        let entries = [entry("general", "general"), entry("module.clipboard", "clipboard"),
                       entry("module.clipboardHistory", "clipboard history")]
        let found = SettingsSearchIndex.filter(entries, query: "clipboard")
        #expect(found.map(\.section) == ["module.clipboard", "module.clipboardHistory"])
    }
}
