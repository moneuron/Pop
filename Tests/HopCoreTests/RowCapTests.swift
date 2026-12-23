import Foundation
import Testing
import CoreGraphics
@testable import HopCore

/// Per-module "visible rows" cap (to-dos + tracker): always active, 3…15, with a
/// default of 10; a stored 0 (the previous "all" sentinel) reads as the default.
@Suite(.serialized)
final class RowCapTests {

    @Test func testDefaultIsTen() {
        #expect(RowCap.defaultRows == 10)
    }

    @Test func testZeroOrNegativeReadsAsDefault() {
        // 0 was the old "all" sentinel — it now reads as the default cap, not "no cap"
        #expect(RowCap.cap(0) == RowCap.defaultRows)
        #expect(RowCap.cap(-3) == RowCap.defaultRows)
    }

    @Test func testInRangeIsKept() {
        #expect(RowCap.cap(3) == 3)
        #expect(RowCap.cap(10) == 10)
        #expect(RowCap.cap(15) == 15)
    }

    @Test func testBelowMinClampsUpAndAboveMaxClampsDown() {
        // a legacy/edge value of 1 or 2 is > 0 — clamp up to 3
        #expect(RowCap.cap(1) == 3)
        #expect(RowCap.cap(2) == 3)
        #expect(RowCap.cap(99) == 15)
    }

    @Test func testStoredZeroCapsAtTheDefault() {
        // 100 rows with the "all" sentinel now scroll at 10 (287pt), not uncapped
        #expect(RowCap.listHeight(stored: 0, count: 100) == 287)
        #expect(RowCap.scrolls(stored: 0, count: 100))
    }

    @Test func testListHeightNilWhenListFitsUnderCap() {
        #expect((RowCap.listHeight(stored: 10, count: 5)) == nil)
        #expect((RowCap.listHeight(stored: 10, count: 10)) == nil, "exactly at the cap still fits")
    }

    @Test func testListHeightIsCapRowsPlusInterRowGapsWhenOverflowing() {
        // The list VStack uses spacing:3, so exactly `cap` rows also need their
        // (cap − 1) gaps — height is 29·cap − 3, not 26·cap.
        #expect(RowCap.listHeight(stored: 8, count: 9) == 8 * (RowCap.rowHeight + RowCap.rowSpacing) - RowCap.rowSpacing)
        #expect(RowCap.listHeight(stored: 8, count: 9) == 229)
        #expect(RowCap.listHeight(stored: 3, count: 50) == 84)
        #expect(RowCap.listHeight(stored: 10, count: 11) == 287)
    }

    @Test func testRowHeightAndSpacingAreIntegral() {
        // fractional heights caused the header-jump bug — the cap height must be whole
        #expect(RowCap.rowHeight == RowCap.rowHeight.rounded())
        #expect(RowCap.rowSpacing == RowCap.rowSpacing.rounded())
    }

    @Test func testListHeightIsIntegralForEveryCap() {
        for cap in RowCap.minRows...RowCap.maxRows {
            let h = RowCap.listHeight(stored: cap, count: cap + 1)
            #expect((h) != nil)
            #expect((h) == (h?.rounded()), "cap \(cap) height must be whole")
        }
    }

    @Test func testScrollsMirrorsListHeight() {
        #expect(!(RowCap.scrolls(stored: 10, count: 10)))
        #expect(RowCap.scrolls(stored: 8, count: 9))
    }
}
