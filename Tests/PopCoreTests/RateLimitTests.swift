import Foundation
import Testing
@testable import PopCore

/// Torrent speed-limit unit conversion: the canonical stored value is always
/// KB/s; the UI can display/enter it as KB/s or MB/s (1 MB = 1000 KB, the same
/// decimal convention the torrent card uses). 0 = unlimited.
@Suite(.serialized)
final class RateLimitTests {

    @Test func testDisplayKB() {
        #expect(RateLimit.display(kb: 0, unit: .kb) == "0")
        #expect(RateLimit.display(kb: 500, unit: .kb) == "500")
        #expect(RateLimit.display(kb: 12500, unit: .kb) == "12500")
    }

    @Test func testDisplayMBTrimsTrailingZeros() {
        #expect(RateLimit.display(kb: 0, unit: .mb) == "0")
        #expect(RateLimit.display(kb: 2000, unit: .mb) == "2")
        #expect(RateLimit.display(kb: 1500, unit: .mb) == "1.5")
        #expect(RateLimit.display(kb: 1200, unit: .mb) == "1.2")
        #expect(RateLimit.display(kb: 500, unit: .mb) == "0.5")
    }

    @Test func testParseKB() {
        #expect(RateLimit.parse("500", unit: .kb) == 500)
        #expect(RateLimit.parse("12500", unit: .kb) == 12500)
    }

    @Test func testParseMBDecimal() {
        #expect(RateLimit.parse("2", unit: .mb) == 2000)
        #expect(RateLimit.parse("12.5", unit: .mb) == 12500)
        #expect(RateLimit.parse("0.5", unit: .mb) == 500)
        #expect(RateLimit.parse(".5", unit: .mb) == 500)
    }

    @Test func testEmptyOrZeroIsUnlimited() {
        #expect(RateLimit.parse("", unit: .kb) == 0)
        #expect(RateLimit.parse("", unit: .mb) == 0)
        #expect(RateLimit.parse("0", unit: .kb) == 0)
        #expect(RateLimit.parse("0", unit: .mb) == 0)
    }

    @Test func testInvalidReturnsNil() {
        #expect((RateLimit.parse("abc", unit: .kb)) == nil)
        #expect((RateLimit.parse("1.2.3", unit: .mb)) == nil)
    }

    @Test func testParseClampsToMax() {
        #expect(RateLimit.parse("99999999", unit: .kb) == RateLimit.maxKB)
        #expect(RateLimit.parse("999999", unit: .mb) == RateLimit.maxKB)
    }

    @Test func testRoundTripKBtoMBtoKB() {
        for kb in [0, 500, 1000, 1200, 1500, 2000, 12500] {
            let shown = RateLimit.display(kb: kb, unit: .mb)
            #expect((RateLimit.parse(shown, unit: .mb)) == (kb), "round-trip failed for \(kb)")
        }
    }

    @Test func testClampKB() {
        #expect(RateLimit.clampKB(-5) == 0)
        #expect(RateLimit.clampKB(500) == 500)
        #expect(RateLimit.clampKB(RateLimit.maxKB + 10) == RateLimit.maxKB)
    }
}
