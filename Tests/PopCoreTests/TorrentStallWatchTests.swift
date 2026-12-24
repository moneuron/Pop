import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class TorrentStallWatchTests {
    private let t0 = Date(timeIntervalSinceReferenceDate: 0)
    private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }

    private func stats(state: TorrentState = .live, finished: Bool = false,
                       peers: Int = 0, down: Int64 = 0, up: Int64 = 0) -> TorrentStats {
        TorrentStats(state: state, progressBytes: 10, totalBytes: 100, uploadedBytes: 0,
                     downloadBps: down, uploadBps: up, peersLive: peers, peersSeen: 0,
                     etaSeconds: nil, finished: finished, fileProgressBytes: [10])
    }

    // MARK: - assess

    @Test func testLiveUnfinishedWithoutPeersIsStalled() {
        let a = TorrentStallWatch.assess([(stats(), false)])
        #expect(a.stalled)
        #expect(!(a.flowing))
    }

    @Test func testPausedFinishedInitializingAndUnknownRowsAreNotStalled() {
        let a = TorrentStallWatch.assess([
            (stats(), true),
            (stats(finished: true), false),
            (stats(state: .initializing), true),
            (stats(state: .paused), false),
            (nil, false),
        ])
        #expect(!(a.stalled))
        #expect(!(a.flowing))
    }

    /// A seeding torrent with a live peer proves the engine can reach the network;
    /// the stuck download is then a swarm problem a restart would not fix.
    @Test func testAnyLivePeerOrTrafficCountsAsFlowing() {
        #expect(TorrentStallWatch.assess([(stats(peers: 1), false)]).flowing)
        #expect(TorrentStallWatch.assess([(stats(down: 5), false)]).flowing)
        #expect(TorrentStallWatch.assess([(stats(finished: true, up: 5), false)]).flowing)
        #expect(!(TorrentStallWatch.assess([(stats(peers: 3), true)]).flowing), "a paused row's leftover numbers say nothing about the engine")
    }

    private let stalled = TorrentStallWatch.Signal(stalled: true, flowing: false, checking: false)
    private let both = TorrentStallWatch.Signal(stalled: true, flowing: true, checking: false)
    private let flowing = TorrentStallWatch.Signal(stalled: false, flowing: true, checking: false)

    // MARK: - observe

    @Test func testRestartsOnlyAfterTheStallLastsLongEnough() {
        var w = TorrentStallWatch()
        do { let _v = !(w.observe(stalled, now: at(0))); #expect(_v) }
        do { let _v = !(w.observe(stalled, now: at(TorrentStallWatch.stallAfter - 1))); #expect(_v) }
        do { let _v = w.observe(stalled, now: at(TorrentStallWatch.stallAfter)); #expect(_v) }
    }

    @Test func testFlowResetsTheStallClock() {
        var w = TorrentStallWatch()
        _ = w.observe(stalled, now: at(0))
        _ = w.observe(both, now: at(100))
        do { let _v = !(w.observe(stalled, now: at(TorrentStallWatch.stallAfter + 1))); #expect(_v) }
    }

    @Test func testRestartsAreSpacedApart() {
        var w = TorrentStallWatch()
        let s = TorrentStallWatch.stallAfter
        _ = w.observe(stalled, now: at(0))
        do { let _v = w.observe(stalled, now: at(s)); #expect(_v) }
        _ = w.observe(stalled, now: at(s + 1))
        do { let _v = !(w.observe(stalled, now: at(2 * s + 2))); #expect(_v, "a second restart must wait out the spacing") }
        do { let _v = w.observe(stalled, now: at(s + TorrentStallWatch.spacing)); #expect(_v) }
    }

    /// Restarts that bring no traffic back mean the engine is not the problem.
    /// Each costs a full re-check of the payload, so the watch gives up.
    @Test func testGivesUpAfterFruitlessRestarts() {
        var w = TorrentStallWatch()
        var now: TimeInterval = 0
        var restarts = 0
        for _ in 0..<(TorrentStallWatch.maxFruitlessRestarts + 3) {
            _ = w.observe(stalled, now: at(now))
            now += TorrentStallWatch.spacing
            if w.observe(stalled, now: at(now)) { restarts += 1 }
        }
        #expect(restarts == TorrentStallWatch.maxFruitlessRestarts)
    }

    @Test func testFlowOrANewNetworkRearmsTheWatch() {
        for rearm in ["flow", "network"] {
            var w = TorrentStallWatch()
            var now: TimeInterval = 0
            for _ in 0..<TorrentStallWatch.maxFruitlessRestarts {
                _ = w.observe(stalled, now: at(now))
                now += TorrentStallWatch.spacing
                _ = w.observe(stalled, now: at(now))
            }
            if rearm == "flow" { _ = w.observe(flowing, now: at(now)) }
            else { w.pathUpdated(online: true, interfaces: ["en0"]); w.pathUpdated(online: true, interfaces: ["en1"]) }
            now += TorrentStallWatch.spacing
            _ = w.observe(stalled, now: at(now))
            now += TorrentStallWatch.stallAfter
            do { let _v = w.observe(stalled, now: at(now)); #expect(_v, Comment(rawValue: rearm)) }
        }
    }

    /// A re-check of a large payload can take longer than the stall threshold;
    /// restarting would throw its progress away and start hashing again.
    @Test func testARecheckInProgressHoldsOffTheRestart() {
        let a = TorrentStallWatch.assess([(stats(), false), (stats(state: .initializing), false)])
        #expect(a.checking)
        var w = TorrentStallWatch()
        _ = w.observe(stalled, now: at(0))
        do { let _v = !(w.observe(a, now: at(TorrentStallWatch.stallAfter))); #expect(_v) }
        do { let _v = !(w.observe(stalled, now: at(TorrentStallWatch.stallAfter + 1))); #expect(_v, "the stall clock starts over once the re-check is done") }
    }

    @Test func testNoRestartWhileOffline() {
        var w = TorrentStallWatch()
        w.pathUpdated(online: true, interfaces: ["en0"])
        _ = w.observe(stalled, now: at(0))
        w.pathUpdated(online: false, interfaces: [])
        do { let _v = !(w.observe(stalled, now: at(TorrentStallWatch.stallAfter))); #expect(_v) }
        w.pathUpdated(online: true, interfaces: ["en0"])
        _ = w.observe(stalled, now: at(TorrentStallWatch.stallAfter + 1))
        do { let _v = !(w.observe(stalled, now: at(TorrentStallWatch.stallAfter + 2))); #expect(_v, "the stall is measured from when the network came back") }
        do { let _v = w.observe(stalled, now: at(2 * TorrentStallWatch.stallAfter + 1)); #expect(_v) }
    }

    @Test func testARestartThatNeverHappenedDoesNotCountAsFruitless() {
        var w = TorrentStallWatch()
        var now: TimeInterval = 0
        var restarts = 0
        for _ in 0..<(TorrentStallWatch.maxFruitlessRestarts + 2) {
            _ = w.observe(stalled, now: at(now))
            now += TorrentStallWatch.spacing
            if w.observe(stalled, now: at(now)) { restarts += 1; w.restartFailed() }
        }
        #expect(restarts == TorrentStallWatch.maxFruitlessRestarts + 2)
    }

    /// Path updates also arrive for VPN tunnels and cost flags on the same
    /// network; only a different set of interfaces or coming back online counts.
    @Test func testOnlyARealNetworkChangeRearms() {
        func exhausted() -> (TorrentStallWatch, TimeInterval) {
            var w = TorrentStallWatch()
            w.pathUpdated(online: true, interfaces: ["en0"])
            var now: TimeInterval = 0
            for _ in 0..<TorrentStallWatch.maxFruitlessRestarts {
                _ = w.observe(stalled, now: at(now))
                now += TorrentStallWatch.spacing
                _ = w.observe(stalled, now: at(now))
            }
            return (w, now)
        }
        func restartsAfter(_ update: (inout TorrentStallWatch) -> Void) -> Bool {
            var (w, now) = exhausted()
            update(&w)
            now += TorrentStallWatch.spacing
            _ = w.observe(stalled, now: at(now))
            now += TorrentStallWatch.stallAfter
            return w.observe(stalled, now: at(now))
        }
        #expect(!(restartsAfter { $0.pathUpdated(online: true, interfaces: ["en0"]) }))
        #expect(restartsAfter { $0.pathUpdated(online: true, interfaces: ["en1"]) })
        #expect(restartsAfter {
            $0.pathUpdated(online: false, interfaces: [])
            $0.pathUpdated(online: true, interfaces: ["en0"])
        })
    }

    // MARK: - engine retry

    @Test func testRetryStartsAtFifteenSecondsAndDoubles() {
        #expect(EngineRetry.delay(afterFailures: 0) == 15)
        #expect(EngineRetry.delay(afterFailures: 1) == 15)
        #expect(EngineRetry.delay(afterFailures: 2) == 30)
        #expect(EngineRetry.delay(afterFailures: 3) == 60)
        #expect(EngineRetry.delay(afterFailures: 6) == 480)
    }

    @Test func testRetryStopsGrowingAtTenMinutes() {
        #expect(EngineRetry.delay(afterFailures: 7) == 600)
        #expect(EngineRetry.delay(afterFailures: 1_000) == 600)
    }
}
