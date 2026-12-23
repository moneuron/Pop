import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class UpdateFeedTests {
    private let feed = "https://www.antonshakirov.com/downloads/hop/latest.json"

    @Test func testCarriesTheRunningVersion() {
        let url = UpdateFeed.checkURL(feed: feed, version: "1.4.0")
        #expect(url?.absoluteString == feed + "?v=1.4.0")
    }

    /// The path has to survive untouched — the manifest is a static file and a
    /// mangled path is a silent 404, i.e. an app that stops updating.
    @Test func testKeepsThePathIntact() {
        let url = UpdateFeed.checkURL(feed: feed, version: "1.4.0")
        #expect(url?.path == "/downloads/hop/latest.json")
    }

    /// A bundle-less run (swift run, snapshots) can hand over an empty string.
    /// Better a plain request than "?v=" polluting the log.
    @Test func testSkipsTheParameterWhenTheVersionIsBlank() {
        #expect(UpdateFeed.checkURL(feed: feed, version: "")?.absoluteString == feed)
        #expect(UpdateFeed.checkURL(feed: feed, version: "   ")?.absoluteString == feed)
    }

    @Test func testEscapesAVersionThatIsNotURLSafe() {
        let url = UpdateFeed.checkURL(feed: feed, version: "1.5.0 beta+1")
        #expect(url?.query == "v=1.5.0%20beta+1")
        #expect(URLComponents(url: url!, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "v" })?.value == "1.5.0 beta+1")
    }

    /// Anything short of an absolute address is refused outright: a relative
    /// leftover would be requested, fail, and look like the site being down.
    @Test func testReturnsNilForAFeedThatIsNotAnAbsoluteURL() {
        #expect((UpdateFeed.checkURL(feed: "", version: "1.4.0")) == nil)
        #expect((UpdateFeed.checkURL(feed: "downloads/hop/latest.json", version: "1.4.0")) == nil)
        #expect((UpdateFeed.checkURL(feed: "/downloads/hop/latest.json", version: "1.4.0")) == nil)
    }

    // MARK: - Which of two versions is later

    /// The release that made this worth a test of its own: every Mac on 1.9.1
    /// updates to 1.10.0, and as text "1.10.0" sorts BELOW "1.9.1".
    @Test func testATwoDigitMinorIsNewerThanASingleDigitOne() {
        #expect(UpdateFeed.isNewer("1.10.0", than: "1.9.1"))
        #expect(!(UpdateFeed.isNewer("1.9.1", than: "1.10.0")))
        #expect(UpdateFeed.isNewer("1.10.1", than: "1.10.0"))
        #expect(UpdateFeed.isNewer("2.0.0", than: "1.10.0"))
    }

    @Test func testTheSameVersionIsNotNewer() {
        #expect(!(UpdateFeed.isNewer("1.10.0", than: "1.10.0")))
        #expect(!(UpdateFeed.isNewer("1.10", than: "1.10.0")))
    }

    /// A build is never replaced on a version string that cannot be read.
    @Test func testAnythingThatIsNotAVersionIsNotNewer() {
        #expect(!(UpdateFeed.isNewer("dev", than: "1.9.1")))
        #expect(!(UpdateFeed.isNewer("", than: "1.9.1")))
        #expect(!(UpdateFeed.isNewer("1.10.0", than: "nightly")))
    }
}
