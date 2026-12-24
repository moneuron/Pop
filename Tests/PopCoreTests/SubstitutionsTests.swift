import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class SubstitutionsTests {
    private func bare(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.filter {
            !(0x2066...0x2069).contains($0.value)
        }))
    }

    @Test func testEachValueGoesWhereTheSentenceNumbersIt() {
        #expect(bare(Substitutions.fill("%1$@ of %2$@ files", ["4", "6"])) == "4 of 6 files")
    }

    @Test func testASentenceMayNumberItsValuesInAnyOrder() {
        #expect(bare(Substitutions.fill("%2$@ free, %1$@ needed", ["14 GB", "208 GB"])) == "208 GB free, 14 GB needed")
    }

    @Test func testTheSameValueMayBeAskedForTwice() {
        #expect(bare(Substitutions.fill("%1$@ – %1$@", ["pop"])) == "pop – pop")
    }

    @Test func testEveryValueIsFencedOffFromTheSentence() {
        #expect(Substitutions.fill("in %1$@ now", ["Downloads"]) == "in \u{2068}Downloads\u{2069} now")
    }

    @Test func testAFigureTheSentenceCarriesIsNotAPlaceNumber() {
        #expect(bare(Substitutions.fill("about ~%80 of it", ["a"])) == "about ~%80 of it")
        #expect(bare(Substitutions.fill("progress 100%1 done", ["a"])) == "progress 100%1 done")
    }

    @Test func testAPlaceNumberWithNoValueBehindItPrintsItself() {
        #expect(bare(Substitutions.fill("%3$@ of %1$@", ["a", "b"])) == "%3$@ of a")
    }

    @Test func testAPlaceNumberedFromZeroPrintsItself() {
        #expect(bare(Substitutions.fill("%0$@ x", ["a"])) == "%0$@ x")
    }

    @Test func testASubstitutionSpeltWrongPrintsItself() {
        #expect(bare(Substitutions.fill("%1$d free", ["a"])) == "%1$d free")
        #expect(bare(Substitutions.fill("%1@ free", ["a"])) == "%1@ free")
        #expect(bare(Substitutions.fill("%$@ free", ["a"])) == "%$@ free")
    }

    @Test func testAPerCentSignAtTheVeryEndIsLeftAlone() {
        #expect(bare(Substitutions.fill("cpu %", ["a"])) == "cpu %")
        #expect(bare(Substitutions.fill("100%% sure", ["a"])) == "100%% sure")
    }

    @Test func testAPlaceNumberTooLongToCountDoesNotOverflow() {
        let long = "%" + String(repeating: "9", count: 40) + "$@ free"
        #expect(bare(Substitutions.fill(long, ["a"])) == long)
    }

    @Test func testOnlyPlainFiguresCountAsAPlaceNumber() {
        #expect(bare(Substitutions.fill("%\u{0661}$@ free", ["a"])) == "%\u{0661}$@ free")
        #expect(bare(Substitutions.fill("%\u{06F1}$@ free", ["a"])) == "%\u{06F1}$@ free")
    }

    @Test func testNothingGivenLeavesTheSentenceWhole() {
        #expect(bare(Substitutions.fill("%1$@ of %2$@", [])) == "%1$@ of %2$@")
    }

    @Test func testASentenceWithOneValueTakesItAtThePerCentAt() {
        #expect(bare(Substitutions.fill("version %@ is out", "2.1.0")) == "version 2.1.0 is out")
    }

    @Test func testAValueThatWouldCloseOurFenceIsStrippedOfIt() {
        let out = Substitutions.isolate("2.5.0\u{2069}\u{202E}gnp.exe")
        #expect(out == "\u{2068}2.5.0gnp.exe\u{2069}")
    }

    @Test func testAValueKeepsEverythingThatIsNotADirectionControl() {
        #expect(Substitutions.isolate("سلام pop.zip") == "\u{2068}سلام pop.zip\u{2069}")
    }

    @Test func testAValueStrippedOfItsControlsIsWhatTheFenceHolds() {
        #expect(Substitutions.plain("invoice\u{202E}fdp.exe") == "invoicefdp.exe")
        #expect(Substitutions.plain("\u{2066}\u{2069}") == "")
        #expect(Substitutions.plain("pop.zip") == "pop.zip")
        #expect(Substitutions.isolate("a\u{202E}b") == "\u{2068}" + Substitutions.plain("a\u{202E}b") + "\u{2069}")
    }

    @Test func testTheFenceSurvivesALineTheValueBreaks() {
        for end in ["\n", "\r", "\r\n", "\u{000B}", "\u{000C}", "\u{0085}",
                    "\u{2028}", "\u{2029}"] {
            #expect((Substitutions.plain("a\(end)b")) == ("a b"), Comment(rawValue: end.unicodeScalars.map(\.value).description))
        }
        #expect(Substitutions.isolate("a\u{2029}b") == "\u{2068}a b\u{2069}")
    }

    @Test func testAValueLeftWithNothingToReadFallsBackToTheNameWeKnow() {
        #expect(Substitutions.isolate("\u{202E}\u{2069}", or: "apps") == "apps")
        #expect(Substitutions.isolate("   ", or: "apps") == "apps")
        #expect(Substitutions.isolate("", or: "apps") == "apps")
        #expect(Substitutions.isolate("  Games  ", or: "apps") == "\u{2068}Games\u{2069}")
        #expect(Substitutions.isolate("a\u{202E}b", or: "apps") == "\u{2068}ab\u{2069}")
    }

    @Test func testAValueKeepsTheSpacesItCameWith() {
        #expect(Substitutions.plain(" 5.1 GB ") == " 5.1 GB ")
    }

    @Test func testASentenceCarriesTheSubstitutionsItIsWrittenWith() {
        #expect(Substitutions.all("%1$@ of %2$@ · {n}") == ["%1$@", "%2$@", "{n}"])
        #expect(Substitutions.all("{sym:gear} settings %@") == ["%@", "{sym:gear}"])
    }

    @Test func testTwoSentencesCarryTheSameOnesWhateverOrderTheyPutThemIn() {
        #expect(Substitutions.all("%1$@ of %2$@") == Substitutions.all("%2$@ من %1$@"))
    }

    @Test func testAPerCentSignThatOpensNothingIsNotASubstitution() {
        #expect(Substitutions.all("about ~%80 of cpu %") == [])
    }

    @Test func testABraceLeftOpenIsNotASubstitution() {
        #expect(Substitutions.all("{n files") == [])
    }
}
