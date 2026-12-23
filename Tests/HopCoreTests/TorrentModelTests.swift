import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class TorrentModelTests {
    @Test func testFractionClampsAndComputes() {
        let s = TorrentStats(state: .live, progressBytes: 50, totalBytes: 100, uploadedBytes: 0,
                             downloadBps: 0, uploadBps: 0, peersLive: 0, peersSeen: 0,
                             etaSeconds: nil, finished: false, fileProgressBytes: [50])
        #expect(abs((s.fraction) - (0.5)) <= 0.0001)
    }
    @Test func testFractionZeroWhenTotalUnknown() {
        let s = TorrentStats(state: .initializing, progressBytes: 0, totalBytes: 0, uploadedBytes: 0,
                             downloadBps: 0, uploadBps: 0, peersLive: 0, peersSeen: 0,
                             etaSeconds: nil, finished: false, fileProgressBytes: [])
        #expect(s.fraction == 0)
    }
    @Test func testRatioUsesDownloadedAsDenominator() {
        let s = TorrentStats(state: .live, progressBytes: 200, totalBytes: 200, uploadedBytes: 100,
                             downloadBps: 0, uploadBps: 0, peersLive: 0, peersSeen: 0,
                             etaSeconds: nil, finished: true, fileProgressBytes: [200])
        #expect(abs((s.ratio) - (0.5)) <= 0.0001)
    }
}
