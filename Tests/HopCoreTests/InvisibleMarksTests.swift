import Foundation
import Testing
@testable import HopCore

/// A left-to-right table carries no invisible character at all. A right-to-left
/// one may carry four: the non-joiner Persian spelling needs, and the three
/// marks that steer a Latin fragment, a number or a key chord inside a line
/// that runs the other way.
@Suite(.serialized)
final class InvisibleMarksTests {
    private let zwnj = "\u{200C}"
    private let lrm = "\u{200E}"
    private let rlm = "\u{200F}"
    private let alm = "\u{061C}"
    private let nb = "\u{00A0}"

    private func stray(_ text: String, rightToLeft: Bool = true) -> Bool {
        InvisibleMarks.stray(text, rightToLeft: rightToLeft)
    }

    @Test func testANonJoinerBetweenTwoLettersHoldsThemApart() {
        #expect(!(stray("می\(zwnj)شود")))
    }

    @Test func testANonJoinerInFrontOfAPlaceholderHoldsItApart() {
        #expect(!(stray("ه\(zwnj)%@ باز")))
    }

    @Test func testANonJoinerInFrontOfANumberHoldsItApart() {
        #expect(!(stray("می\(zwnj)۲")))
    }

    @Test func testANonJoinerAtTheStartHoldsNothingApart() {
        #expect(stray("\(zwnj)شود"))
    }

    @Test func testANonJoinerBesideAnyKindOfSpaceHoldsNothingApart() {
        #expect(stray("می \(zwnj)شود"))
        #expect(stray("می\(zwnj) شود"))
        #expect(stray("می\(nb)\(zwnj)شود"))
        #expect(stray("می\n\(zwnj)شود"))
        #expect(stray("می\t\(zwnj)شود"))
    }

    @Test func testASecondNonJoinerAgainstTheFirstHoldsNothingApart() {
        #expect(stray("می\(zwnj)\(zwnj)شود"))
    }

    @Test func testANonJoinerAtTheEndHoldsNothingApart() {
        #expect(stray("می\(zwnj)"))
    }

    @Test func testADirectionMarkSteersALatinFragment() {
        #expect(!(stray("پرونده \(lrm)Hop باز")))
    }

    @Test func testADirectionMarkSteersAFragmentOpeningOnPunctuation() {
        #expect(!(stray("فایل \(lrm).torrent")))
    }

    @Test func testADirectionMarkSteersANonAsciiLatinFragment() {
        #expect(!(stray("فایل \(lrm)Ćao")))
    }

    @Test func testAPairOfMarksAroundALatinFragmentBothSteer() {
        #expect(!(stray("فایل \(lrm)Hop\(lrm) باز")))
        #expect(!(stray("برنامه Hop\(rlm) باز")))
    }

    @Test func testADirectionMarkSteersAChord() {
        #expect(!(stray("\(rlm)⌘\(nb)V")))
    }

    @Test func testADirectionMarkSteersAChordAcrossANoBreakSpace() {
        #expect(!(stray("\(rlm)\(nb)⌘\(nb)V")))
    }

    @Test func testAnArabicLetterMarkSteersANumber() {
        #expect(!(stray("صفحه \(alm)12")))
    }

    @Test func testADirectionMarkInFrontOfARightToLeftLetterSteersNothing() {
        #expect(stray("\(rlm)מנוע"))
        #expect(stray("\(lrm)مرورگر"))
    }

    @Test func testADirectionMarkBetweenTwoSpacesSteersNothing() {
        #expect(stray("باز \(lrm) Hop"))
    }

    @Test func testADirectionMarkBetweenARightToLeftWordAndPunctuationSteersNothing() {
        #expect(stray("باز\(lrm)."))
    }

    @Test func testADirectionMarkAtTheEndOfARightToLeftWordSteersNothing() {
        #expect(stray("Hop باز\(rlm)"))
    }

    @Test func testTheSecondMarkIsWeighedAsWellAsTheFirst() {
        #expect(stray("\(lrm)Hop باز\(lrm)"))
    }

    @Test func testALineRunningLeftToRightCarriesNoInvisibleCharacterAtAll() {
        #expect(stray("co\(zwnj)py", rightToLeft: false))
        #expect(stray("\(rlm)5 + 9 = 14", rightToLeft: false))
        #expect(stray("\(alm)12 34", rightToLeft: false))
        #expect(stray("press \(lrm)⌘\(nb)V", rightToLeft: false))
    }

    @Test func testAnInvisibleCharacterTheTablesNeverUseIsRefused() {
        for scalar in ["\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}", "\u{202E}",
                       "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}",
                       "\u{200B}", "\u{FEFF}", "\u{2060}", "\u{00AD}",
                       "\u{3164}", "\u{FE0F}", "\u{2028}"] {
            #expect(stray("باز\(scalar)Hop"), Comment(rawValue: scalar.unicodeScalars.map(\.value).description))
        }
    }

    @Test func testTheMarkIsReportedWithWhereItStands() {
        let found = InvisibleMarks.strayMark("باز \u{202E}Hop", rightToLeft: true)
        #expect(found?.offset == 4)
        #expect(found?.scalar.value == 0x202E)
        #expect((InvisibleMarks.strayMark("باز Hop", rightToLeft: true)) == nil)
    }

    @Test func testAMarkAtTheHeadOfALineTurnsTheWholeLineRound() {
        #expect(!(stray("\(rlm)vpn מופעל")))
        #expect(!(stray("\(rlm)zip · rar بایگانی")))
    }

    @Test func testAMarkTurnsTheLineItStandsOnAndNoOther() {
        #expect(!(stray("מנוע\n\(rlm)vpn פתוח")))
        #expect(stray("vpn פתוח\n\(rlm)מנוע"))
    }

    @Test func testAMarkStandingAfterTheFirstLetterTurnsNothing() {
        #expect(stray("מנוע \(rlm) vpn"))
    }

    @Test func testALineOpeningOnALatinWordIsFound() {
        #expect(InvisibleMarks.openingLeftToRight("vpn מופעל") == "vpn מופעל")
        #expect(InvisibleMarks.openingLeftToRight("מופעל\nmd ← pdf המרה") == "md ← pdf המרה")
    }

    @Test func testALineTurnedRoundByAMarkOpensTheRightWay() {
        #expect((InvisibleMarks.openingLeftToRight("\(rlm)vpn מופעל")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("מופעל vpn")) == nil)
    }

    @Test func testALineWithNoRightToLeftLetterHasNothingToTurn() {
        #expect((InvisibleMarks.openingLeftToRight("Kbps")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("cpu %")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("wi-fi: guest-4821")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("5.1 GB")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("")) == nil)
    }

    @Test func testAMarkOnALineWithNothingToTurnIsStray() {
        #expect(stray("\(rlm)cpu %"))
        #expect(stray("\(rlm)Downloads"))
        #expect(stray("\(rlm)hop.tools 1.2.3"))
        #expect((InvisibleMarks.openingLeftToRight("\(rlm)cpu %")) == nil)
    }

    @Test func testEveryFormatLetterIsSteppedOver() {
        for letter in ["@", "d", "s", "c", "f", "g", "x", "p", "e", "o"] {
            #expect((InvisibleMarks.openingLeftToRight("%\(letter) עברית")) == nil, Comment(rawValue: letter))
        }
        #expect((InvisibleMarks.openingLeftToRight("%% עברית")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("cpu עברית")) != nil)
    }

    @Test func testAWidthAPrecisionAndAPlaceNumberAreStillOneSubstitution() {
        #expect((InvisibleMarks.openingLeftToRight("%.1f עברית")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("%-5d עברית")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("%1$@ עברית")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("%2$04X עברית")) == nil)
    }

    @Test func testWhatOpensNoSubstitutionIsReadAsItStands() {
        #expect((InvisibleMarks.openingLeftToRight("50% of עברית")) != nil)
        #expect((InvisibleMarks.openingLeftToRight("{beta עברית")) != nil)
        #expect((InvisibleMarks.openingLeftToRight("עברית %")) == nil)
    }

    @Test func testALineEndsAtEveryLineBreakTheSame() {
        for end in ["\n", "\r", "\r\n", "\u{000B}", "\u{000C}", "\u{0085}", "\u{2028}", "\u{2029}"] {
            #expect((InvisibleMarks.openingLeftToRight("עברית\(end)vpn עברית")) == ("vpn עברית"), "a line ending in \(end.unicodeScalars.map { $0.escaped(asASCII: true) })")
        }
    }

    @Test func testAMarkThatWouldTurnALineTheWrongWayIsNoWork() {
        #expect((InvisibleMarks.openingLeftToRight("\(lrm)vpn עברית")) != nil)
    }

    @Test func testAMarkBesideSomethingThatOnlyLooksLikeASubstitutionIsStray() {
        #expect(stray("מונה \(lrm)% הושלם"))
        #expect(stray("משהו \(lrm){לא סגור"))
        #expect(!(stray("מונה \(lrm)%@ הושלם")))
        #expect(!(stray("מונה \(lrm){n} הושלם")))
        #expect(!(stray("מונה %@\(lrm) הושלם")))
    }

    /// A brace another opens before it closes is not a substitution, so it
    /// cannot reach past the real one standing after it and take the line's
    /// first strong letter with it.
    @Test func testABraceInsideABraceReachesNoFurtherThanItsOwn() {
        #expect(InvisibleMarks.openingLeftToRight("{a{n} עברית") == "{a{n} עברית")
        #expect((InvisibleMarks.openingLeftToRight("{n} עברית")) == nil)
    }

    @Test func testAnIsolateLeftOpenIsCaughtAsAStrayMark() {
        #expect(stray("\u{2067}vpn עברית"))
    }

    @Test func testASubstitutionCarriesItsOwnDirectionAndCountsForNothing() {
        #expect((InvisibleMarks.openingLeftToRight("%@ מופעל")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("%1$ld מתוך %2$ld")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("{sym:gear} הגדרות")) == nil)
        #expect((InvisibleMarks.openingLeftToRight("{n} דקות")) == nil)
        #expect(InvisibleMarks.openingLeftToRight("%@ vpn מופעל") == "%@ vpn מופעל")
    }

    @Test func testWhatAnIsolateHoldsIsSteppedOverWhole() {
        #expect((InvisibleMarks.openingLeftToRight("\u{2068}Hop\u{2069} מופעל")) == nil)
    }

    @Test func testTextWithoutInvisibleCharactersIsLeftAlone() {
        #expect(!(stray("save it to the desktop", rightToLeft: false)))
        #expect(!(stray("שמירה במחשב")))
        #expect(!(stray("", rightToLeft: false)))
    }
}
