import Foundation
import Testing
@testable import PopCore

/// Telling a live tunnel from one the system still calls connected. The readings
/// are what an interface's packet counters look like from `getifaddrs`, two
/// seconds apart — the cadence the module actually samples at.
@Suite(.serialized)
final class TunnelLivenessTests {

    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func testTheFirstReadingIsABaselineAndNeverAVerdict() {
        var watch = TunnelLiveness()
        // a huge count, but nothing to compare it against yet
        do { let _v = !(watch.observe(.init(inPackets: 0, outPackets: 90_000, at: at(0)))); #expect(_v) }
        #expect(!(watch.isStalled))
    }

    @Test func testTrafficBothWaysIsNeverCalledStalled() {
        var watch = TunnelLiveness()
        var inPackets: UInt64 = 0
        var outPackets: UInt64 = 0
        for step in 0...20 {
            watch.observe(.init(inPackets: inPackets, outPackets: outPackets,
                                at: at(Double(step) * 2)))
            inPackets += 300
            outPackets += 120
        }
        #expect(!(watch.isStalled))
    }

    @Test func testOneSidedTrafficIsCalledStalledOnceTheSilenceIsLongEnough() {
        var watch = TunnelLiveness()
        watch.observe(.init(inPackets: 500, outPackets: 500, at: at(0)))
        // something is asking and nothing is coming back
        do { let _v = !(watch.observe(.init(inPackets: 500, outPackets: 508, at: at(2)))); #expect(_v) }
        do { let _v = !(watch.observe(.init(inPackets: 500, outPackets: 516, at: at(4)))); #expect(_v) }
        do { let _v = watch.observe(.init(inPackets: 500, outPackets: 524, at: at(6))); #expect(_v) }
        #expect(watch.isStalled)
    }

    @Test func testAnIdleMacIsNotAccusedOfAnything() {
        var watch = TunnelLiveness()
        // nobody is asking for anything: a lone packet every half-minute is the
        // tunnel breathing, not the tunnel dying
        var outPackets: UInt64 = 500
        for step in 0...30 {
            watch.observe(.init(inPackets: 500, outPackets: outPackets, at: at(Double(step) * 2)))
            if step % 15 == 14 { outPackets += 1 }
        }
        #expect(!(watch.isStalled))
    }

    @Test func testOneReturningPacketForgivesTheTunnelOnTheSpot() {
        var watch = TunnelLiveness()
        watch.observe(.init(inPackets: 500, outPackets: 500, at: at(0)))
        watch.observe(.init(inPackets: 500, outPackets: 540, at: at(6)))
        #expect(watch.isStalled)
        // the very sample that carries the packet clears the verdict
        do { let _v = !(watch.observe(.init(inPackets: 501, outPackets: 544, at: at(8)))); #expect(_v) }
        #expect(!(watch.isStalled))
    }

    @Test func testAConnectionThatKeepsDroppingAndReturningNeverGoesOrange() {
        var watch = TunnelLiveness()
        var inPackets: UInt64 = 0
        var outPackets: UInt64 = 0
        // four seconds of silence, then an answer, over and over: the light must
        // sit still through it rather than blink
        for step in 0...30 {
            watch.observe(.init(inPackets: inPackets, outPackets: outPackets,
                                at: at(Double(step) * 2)))
            #expect(!(watch.isStalled))
            outPackets += 30
            if step % 3 == 2 { inPackets += 12 }
        }
    }

    @Test func testSilenceAloneIsNotEnoughWithoutSomethingAsking() {
        var watch = TunnelLiveness()
        watch.observe(.init(inPackets: 500, outPackets: 500, at: at(0)))
        // a full minute of nothing in either direction
        do { let _v = !(watch.observe(.init(inPackets: 500, outPackets: 500, at: at(60)))); #expect(_v) }
        #expect(!(watch.isStalled))
    }

    @Test func testTwoPacketsOutAreNotEnoughToAccuse() {
        var watch = TunnelLiveness()
        watch.observe(.init(inPackets: 500, outPackets: 500, at: at(0)))
        do { let _v = !(watch.observe(.init(inPackets: 500, outPackets: 502, at: at(30)))); #expect(_v) }
        // the third one crosses the floor
        do { let _v = watch.observe(.init(inPackets: 500, outPackets: 503, at: at(32))); #expect(_v) }
    }

    @Test func testACounterThatGoesBackwardsIsNotEvidenceAgainstTheTunnel() {
        var watch = TunnelLiveness()
        watch.observe(.init(inPackets: 4_294_000_000, outPackets: 4_294_000_000, at: at(0)))
        watch.observe(.init(inPackets: 4_294_000_000, outPackets: 4_294_000_050, at: at(6)))
        #expect(watch.isStalled)
        // the 32-bit value rolls over, or the interface was replaced under the
        // same name: a smaller number is not a verdict
        do { let _v = !(watch.observe(.init(inPackets: 10, outPackets: 20, at: at(8)))); #expect(_v) }
        #expect(!(watch.isStalled))
    }

    @Test func testTheVerdictSurvivesUntilSomethingComesBack() {
        var watch = TunnelLiveness()
        watch.observe(.init(inPackets: 500, outPackets: 500, at: at(0)))
        do { let _v = watch.observe(.init(inPackets: 500, outPackets: 540, at: at(6))); #expect(_v) }
        for step in 4...10 {
            let stalled = watch.observe(.init(inPackets: 500,
                                              outPackets: UInt64(540 + step * 5),
                                              at: at(Double(step) * 2)))
            #expect(stalled)
        }
    }
}
