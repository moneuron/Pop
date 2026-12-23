import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class SeedPolicyTests {
    private func stats(finished: Bool, prog: Int64, up: Int64) -> TorrentStats {
        TorrentStats(state: .live, progressBytes: prog, totalBytes: prog, uploadedBytes: up,
                     downloadBps: 0, uploadBps: 0, peersLive: 1, peersSeen: 1,
                     etaSeconds: nil, finished: finished, fileProgressBytes: [prog])
    }
    @Test func testPausesAtRatioOneWhenEnabled() {
        #expect(SeedPolicy.shouldPause(stats: stats(finished: true, prog: 100, up: 100), stopAtRatio1: true))
        #expect(SeedPolicy.shouldPause(stats: stats(finished: true, prog: 100, up: 101), stopAtRatio1: true))
    }
    @Test func testKeepsSeedingBelowRatioOne() {
        #expect(!(SeedPolicy.shouldPause(stats: stats(finished: true, prog: 100, up: 99), stopAtRatio1: true)))
    }
    @Test func testNeverPausesWhenDisabled() {
        #expect(!(SeedPolicy.shouldPause(stats: stats(finished: true, prog: 100, up: 500), stopAtRatio1: false)))
    }
    @Test func testNeverPausesBeforeFinished() {
        #expect(!(SeedPolicy.shouldPause(stats: stats(finished: false, prog: 50, up: 100), stopAtRatio1: true)))
    }
}
