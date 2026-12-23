import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class BurstGuardTests {
    private func guardUnderTest() -> BurstGuard {
        BurstGuard(limit: 3, window: 1, cooldown: 10)
    }

    @Test func testAnOrdinaryRateIsAnswered() {
        var subject = guardUnderTest()
        for step in 0..<20 {
            do { let _v = subject.allows(at: Double(step)); #expect(_v) }
        }
    }

    @Test func testABurstIsRefusedAndStaysRefusedForTheCooldown() {
        var subject = guardUnderTest()
        do { let _v = subject.allows(at: 100.0); #expect(_v) }
        do { let _v = subject.allows(at: 100.1); #expect(_v) }
        do { let _v = subject.allows(at: 100.2); #expect(_v) }
        do { let _v = !(subject.allows(at: 100.3)); #expect(_v) } // fourth inside one second
        do { let _v = !(subject.allows(at: 105.0)); #expect(_v) }
        #expect(subject.isMuted(at: 109.9))
        #expect(!(subject.isMuted(at: 110.3)))
        do { let _v = subject.allows(at: 110.3); #expect(_v) }
    }

    @Test func testFiringsOlderThanTheWindowDoNotCount() {
        var subject = guardUnderTest()
        do { let _v = subject.allows(at: 0); #expect(_v) }
        do { let _v = subject.allows(at: 1.5); #expect(_v) }
        do { let _v = subject.allows(at: 3.0); #expect(_v) }
        do { let _v = subject.allows(at: 4.5); #expect(_v) }
    }

    @Test func testTheReasonIsReportedOnceRatherThanEveryTime() {
        var subject = guardUnderTest()
        for stamp in [50.0, 50.1, 50.2] { _ = subject.allows(at: stamp) }
        #expect(subject.allowsAndReportsMuting(at: 50.3).muted == true)
        #expect(subject.allowsAndReportsMuting(at: 50.4).muted == false)
        #expect(subject.allowsAndReportsMuting(at: 55.0).muted == false)
    }

    @Test func testTheCooldownStartsCleanRatherThanMutingAgainAtOnce() {
        var subject = guardUnderTest()
        for stamp in [0, 0.1, 0.2, 0.3] { _ = subject.allows(at: stamp) }
        do { let _v = subject.allows(at: 10.3); #expect(_v) }
        do { let _v = subject.allows(at: 10.4); #expect(_v) }
        do { let _v = subject.allows(at: 10.5); #expect(_v) }
    }
}
