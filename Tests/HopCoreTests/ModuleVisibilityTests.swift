import Foundation
import Testing
@testable import HopCore

/// The torrent row came back on a panel where it had been switched off, right
/// after an update. The rule had a second, invisible condition — the engine's
/// installer state — so the user's answer only held while that state happened to
/// be exactly "installed".
@Suite(.serialized)
final class ModuleVisibilityTests {

    private func visible(
        _ module: String,
        hidden: Set<String> = [],
        torrents: Int = 0,
        showWhenEmpty: Bool = true
    ) -> Bool {
        ModuleVisibility.isVisible(
            module: module, hidden: hidden,
            torrentCount: torrents, showTorrentWhenEmpty: showWhenEmpty)
    }

    @Test func testHiddenModulesNeverShow() {
        #expect(!(visible("timer", hidden: ["timer", "color"])))
        #expect(!(visible("torrent", hidden: ["torrent"], torrents: 3)))
    }

    @Test func testShownModulesShow() {
        #expect(visible("timer", hidden: ["color"]))
    }

    @Test func testEmptyTorrentRowHidesWhenAsked() {
        #expect(!(visible("torrent", torrents: 0, showWhenEmpty: false)))
    }

    @Test func testEmptyTorrentRowStaysWhenWanted() {
        #expect(visible("torrent", torrents: 0, showWhenEmpty: true))
    }

    /// A download in progress outranks the preference: the row is where its
    /// progress lives.
    @Test func testTorrentsPresentAlwaysShow() {
        #expect(visible("torrent", torrents: 1, showWhenEmpty: false))
    }

    /// The regression itself: the answer must not depend on anything but the
    /// three inputs. There is no engine state to pass in any more, so a fresh
    /// launch, a download in flight and a failed fetch all give one answer.
    @Test func testTheAnswerDependsOnNothingElse() {
        for _ in 0..<3 {
            #expect(!(visible("torrent", torrents: 0, showWhenEmpty: false)))
        }
    }

    @Test func testOtherModulesIgnoreTheTorrentPreference() {
        #expect(visible("archive", torrents: 0, showWhenEmpty: false))
    }
}
