import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class SearchMatcherTests {
    private func candidate(_ title: String, text: String = "") -> SearchMatcher.Candidate {
        SearchMatcher.Candidate(title: title, text: text)
    }

    @Test func testEmptyQueryMatchesEverything() {
        #expect(SearchMatcher.matches(candidate("timer"), query: ""))
        #expect(SearchMatcher.matches(candidate("timer"), query: "   "))
        #expect(SearchMatcher.score(candidate("timer"), query: "") == 0)
    }

    @Test func testSingleTokenMatchesTitleAndText() {
        #expect((SearchMatcher.score(candidate("hotkeys", text: "keyboard"), query: "hotkey")) != nil)
        #expect((SearchMatcher.score(candidate("settings", text: "change the shortcut"), query: "shortcut")) != nil)
        #expect((SearchMatcher.score(candidate("timer"), query: "shortcut")) == nil)
    }

    @Test func testEveryTokenMustMatch() {
        let c = candidate("time tracker", text: "record sessions")
        #expect((SearchMatcher.score(c, query: "time sessions")) != nil)
        #expect((SearchMatcher.score(c, query: "time banana")) == nil)
    }

    @Test func testCaseAndDiacriticInsensitive() {
        #expect((SearchMatcher.score(candidate("Réglages"), query: "reglages")) != nil)
        #expect((SearchMatcher.score(candidate("café"), query: "CAFE")) != nil)
    }

    @Test func testTitleOutranksText() {
        let titleHit = candidate("clipboard", text: "")
        let textHit = candidate("modules", text: "the clipboard keeps history")
        let qt = SearchMatcher.score(titleHit, query: "clipboard")!
        let xh = SearchMatcher.score(textHit, query: "clipboard")!
        #expect((qt) > (xh))
    }

    @Test func testWholeQueryInTitleIsStrongest() {
        let exact = candidate("system settings")
        let scattered = candidate("system", text: "settings and more settings")
        #expect((SearchMatcher.score(exact, query: "system settings")!) > (SearchMatcher.score(scattered, query: "system settings")!))
    }

    @Test func testRankOrdersByScoreAndKeepsTieOrder() {
        let items = ["clipboard module", "general page", "clipboard handbook"]
        let ranked = SearchMatcher.rank(items, query: "clipboard",
                                        title: { $0 }, text: { _ in "" })
        #expect(ranked.first == "clipboard module")
        // ties keep incoming order
        let tied = SearchMatcher.rank(["a x", "b x"], query: "x", title: { $0 }, text: { _ in "" })
        #expect(tied == ["a x", "b x"])
    }
}
