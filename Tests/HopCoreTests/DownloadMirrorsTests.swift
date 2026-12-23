import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class DownloadMirrorsTests {
    private let manifest = URL(string: "https://hop.tools/downloads/hop/latest.json?v=2.0.0")!

    @Test func testTheURLSOwnHostIsTriedFirst() {
        let urls = DownloadMirrors.alternatives(for: manifest)
        #expect(urls.first?.host == "hop.tools")
        #expect(urls.map(\.host) == ["hop.tools", "ru.hop.tools"])
    }

    @Test func testAMirrorURLKeepsItsOwnHostFirst() {
        let url = URL(string: "https://ru.hop.tools/downloads/hop/Hop.zip")!
        #expect(DownloadMirrors.alternatives(for: url).map(\.host) == ["ru.hop.tools", "hop.tools"])
    }

    @Test func testOnlyTheHostChanges() {
        let mirrored = DownloadMirrors.alternatives(for: manifest).last
        #expect(mirrored?.absoluteString == "https://ru.hop.tools/downloads/hop/latest.json?v=2.0.0")
    }

    @Test func testAForeignHostIsLeftAlone() {
        let url = URL(string: "https://github.com/antonyshakirov/hop/releases/latest")!
        #expect(DownloadMirrors.alternatives(for: url) == [url])
    }

    @Test func testAManifestCanAddAHost() {
        #expect(DownloadMirrors.hosts(declared: ["dl.hop.tools"]) == ["hop.tools", "ru.hop.tools", "dl.hop.tools"])
    }

    @Test func testAHostAlreadyShippedIsNotAddedTwice() {
        #expect(DownloadMirrors.hosts(declared: ["ru.hop.tools", "RU.HOP.TOOLS"]) == ["hop.tools", "ru.hop.tools"])
    }

    @Test func testAnythingThatIsNotAPlainHostIsIgnored() {
        #expect(DownloadMirrors.hosts(declared: [
                "https://evil.example/x", "hop.tools:8443", "localhost", "", " ",
                "../hop.tools", "1.2.3.4/downloads",
            ]) == ["hop.tools", "ru.hop.tools"])
    }
}
