import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class NumericInputTests {
    @Test func testAnOrdinaryValueInRangePassesThrough() {
        #expect(NumericInput.commit("60", range: 1...100, fallback: 55) == 60)
    }

    @Test func testAboveTheUpperBoundClampsDown() {
        #expect(NumericInput.commit("500", range: 1...100, fallback: 55) == 100)
    }

    @Test func testBelowTheLowerBoundClampsUp() {
        #expect(NumericInput.commit("0", range: 1...100, fallback: 55) == 1)
        #expect(NumericInput.commit("-20", range: 1...100, fallback: 55) == 1)
    }

    @Test func testNonNumericTextFallsBackRatherThanZeroing() {
        #expect(NumericInput.commit("abc", range: 1...100, fallback: 55) == 55)
    }

    @Test func testEmptyTextFallsBack() {
        #expect(NumericInput.commit("", range: 1...100, fallback: 55) == 55)
    }

    @Test func testADecimalFallsBackRatherThanTruncating() {
        #expect(NumericInput.commit("60.5", range: 1...100, fallback: 55) == 55)
    }

    @Test func testSurroundingWhitespaceIsTrimmed() {
        #expect(NumericInput.commit("  60  ", range: 1...100, fallback: 55) == 60)
    }

    @Test func testExactlyOnEitherBoundIsAccepted() {
        #expect(NumericInput.commit("1", range: 1...100, fallback: 55) == 1)
        #expect(NumericInput.commit("100", range: 1...100, fallback: 55) == 100)
    }

    @Test func testAnUnparseablyLongRunFallsBack() {
        #expect(NumericInput.commit(String(repeating: "9", count: 30),
                                           range: 1...100, fallback: 55) == 55)
    }

    @Test func testLettersAreStrippedAsTheyreTyped() {
        #expect(NumericInput.filterDigits("1sdcv", range: 1...100) == "1")
        #expect(NumericInput.filterDigits("sdcv", range: 1...100) == "")
    }

    @Test func testDigitsAlonePassThroughUnchanged() {
        #expect(NumericInput.filterDigits("60", range: 1...100) == "60")
    }

    @Test func testMoreDigitsThanTheRangeNeedsAreTruncated() {
        #expect(NumericInput.filterDigits("12345", range: 1...100) == "123")
        #expect(NumericInput.filterDigits("1000", range: 1...100) == "100")
    }

    @Test func testTheDigitCapFollowsTheRangesOwnWidth() {
        #expect(NumericInput.filterDigits("12345", range: 1...9) == "1")
        #expect(NumericInput.filterDigits("12345", range: 1...9999) == "1234")
    }

    @Test func testAMinusSignIsNotADigit() {
        #expect(NumericInput.filterDigits("-20", range: 1...100) == "20")
    }

    // Character.isNumber is true for ٠-٩; Int(_:) reads none of them.
    @Test func testDigitsOfOtherScriptsAreDroppedRatherThanShown() {
        #expect(NumericInput.filterDigits("٦٠", range: 1...100) == "")
        #expect(NumericInput.filterDigits("6٠0", range: 1...100) == "60")
        #expect(NumericInput.filterDigits("½", range: 1...100) == "")
        #expect(NumericInput.filterDigits("²", range: 1...100) == "")
    }

    // "1" on its way to "15" in 10...20 must survive typing; commit clamps it.
    @Test func testATooSmallDigitSurvivesTypingAndClampsOnCommit() {
        #expect(NumericInput.filterDigits("5", range: 10...20) == "5")
        #expect(NumericInput.commit("5", range: 10...20, fallback: 15) == 10)
    }

    @Test func testTheDigitCapIsNeverZero() {
        #expect(NumericInput.filterDigits("7", maxDigits: 0) == "7")
    }

    @Test func testClampBringsAValueInsideTheRange() {
        #expect(NumericInput.clamp(120, into: 1...100) == 100)
        #expect(NumericInput.clamp(-5, into: 1...100) == 1)
        #expect(NumericInput.clamp(42, into: 1...100) == 42)
    }
}
