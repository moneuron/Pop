import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class RqbitStatsDecodingTests {
    private func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")!
        return try Data(contentsOf: url)
    }

    @Test func testDecodesPopulatedStats() throws {
        let s = try RqbitDecoding.stats(from: fixture("rqbit-stats"))
        #expect(s.state == .live)
        #expect(s.totalBytes == 791674880)
        #expect(s.progressBytes == 144441344)
        #expect(s.fileProgressBytes == [144441344])
        #expect(s.uploadedBytes == 0)
        #expect(!(s.finished))
        #expect(s.peersLive == 104)
        #expect(s.peersSeen == 590)
        #expect(s.etaSeconds == 345)
        // 1.78485107421875 MiB/s * 1_048_576 ≈ 1.87 MB/s
        #expect((s.downloadBps) > (1_500_000))
        #expect(s.uploadBps == 0)
    }

    @Test func testDecodesPausedStatsWithNullLive() throws {
        let s = try RqbitDecoding.stats(from: fixture("rqbit-stats-paused"))
        #expect(s.state == .paused)
        #expect(s.downloadBps == 0)
        #expect(s.uploadBps == 0)
        #expect(s.peersLive == 0)
        #expect(s.peersSeen == 0)
        #expect((s.etaSeconds) == nil)
    }

    @Test func testRqbit9LiveStatsDecode() throws {
        let s = try RqbitDecoding.stats(from: fixture("rqbit9-stats"))
        #expect(s.state == .live)
        #expect(s.progressBytes == 156838388)
        #expect(s.totalBytes == 9128454644)
        #expect(s.peersLive == 2)
        #expect(s.peersSeen == 97)
        #expect(s.etaSeconds == 5762)
        #expect((s.downloadBps) > (1_500_000))
        #expect(s.checkedBytes == 0)
    }

    @Test func testRqbit9PausedStatsDecode() throws {
        let s = try RqbitDecoding.stats(from: fixture("rqbit9-stats-paused"))
        #expect(s.state == .paused)
        #expect(s.progressBytes == 156838388)
        #expect(s.peersLive == 0)
    }

    /// While a torrent is initializing rqbit reports how much of the payload it
    /// has hashed in `progress_bytes`, measured against the whole torrent. Read as
    /// downloaded bytes it once showed "27 GB" for a torrent 9% done.
    @Test func testInitializingProgressIsCheckingNotDownloaded() throws {
        let s = try RqbitDecoding.stats(from: fixture("rqbit9-stats-initializing"))
        #expect(s.state == .initializing)
        #expect(s.progressBytes == 0)
        #expect(s.fraction == 0)
        #expect(s.checkedBytes == 27_000_000_000)
        #expect(abs((s.checkingFraction) - (0.9)) <= 0.0001)
    }
}
