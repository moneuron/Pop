import Foundation
import Testing
@testable import HopCore

/// Which release card the panel owes the user, and when it stops owing it.
@Suite(.serialized)
final class ReleaseNewsTests {

    private let now = Date(timeIntervalSince1970: 1_000_000)
    private let card19 = ReleaseNews.Card(id: "1.9")

    // MARK: - Reading a version

    @Test func testAVersionIsAllThreeOfItsNumbers() {
        let version = ReleaseNews.Version("1.9.1")
        #expect(version?.major == 1)
        #expect(version?.minor == 9)
        #expect(version?.patch == 1)
    }

    /// A card written as "1.9" is the card of the whole release, so it still
    /// stands on the fixes rolled out on top of it.
    @Test func testACardWrittenWithoutAThirdNumberStartsAtZero() {
        #expect(ReleaseNews.Version("1.9") == ReleaseNews.Version("1.9.0"))
        #expect(ReleaseNews.Version("1.9")! < ReleaseNews.Version("1.9.1")!)
    }

    /// A release that changes something for everybody earns a card whatever its
    /// number — 1.9.1, where the signature changed, is the reason this is not
    /// decided by the second number alone.
    @Test func testAFixReleaseCanCarryACardOfItsOwn() {
        let cards = [card19, ReleaseNews.Card(id: "1.9.1")]
        #expect(ReleaseNews.visible(cards, installed: "1.9.1", now: now)?.id == "1.9.1")
        #expect(ReleaseNews.overtaken(cards, installed: "1.9.1").map(\.id) == ["1.9"])
    }

    /// Still on 1.9.0: the card for the fix is not owed yet, and the release's
    /// own card is what stands.
    @Test func testTheFixCardWaitsForTheFixToBeInstalled() {
        let cards = [card19, ReleaseNews.Card(id: "1.9.1")]
        #expect(ReleaseNews.visible(cards, installed: "1.9.0", now: now)?.id == "1.9")
    }

    @Test func testTenComesAfterNine() {
        #expect(ReleaseNews.Version("1.9")! < ReleaseNews.Version("1.10")!)
    }

    @Test func testANewMajorOutranksAnyMinor() {
        #expect(ReleaseNews.Version("1.99")! < ReleaseNews.Version("2.0")!)
    }

    @Test func testSomethingThatIsNotAVersionIsRefused() {
        #expect((ReleaseNews.Version("1")) == nil)
        #expect((ReleaseNews.Version("dev")) == nil)
        #expect((ReleaseNews.Version("")) == nil)
    }

    // MARK: - Which card

    @Test func testTheCardForTheRunningReleaseIsShown() {
        #expect(ReleaseNews.visible([card19], installed: "1.9.1", now: now)?.id == "1.9")
    }

    /// Somebody already on 1.9.0 never saw this card, because it did not exist.
    @Test func testSomebodyAlreadyOnTheReleaseStillGetsIt() {
        #expect((ReleaseNews.visible([card19], installed: "1.9.0", now: now)) != nil)
    }

    @Test func testACardForAReleaseNotInstalledYetStaysQuiet() {
        let future = ReleaseNews.Card(id: "1.10")
        #expect((ReleaseNews.visible([future], installed: "1.9.1", now: now)) == nil)
    }

    /// A user who skipped a release wants to know where the app stands now, not
    /// to dismiss its history one card at a time.
    @Test func testOnlyTheNewestCardIsShown() {
        let cards = [card19, ReleaseNews.Card(id: "1.10")]
        #expect(ReleaseNews.visible(cards, installed: "1.10.0", now: now)?.id == "1.10")
    }

    @Test func testTheCardsItPassedOverAreReportedSoTheyCannotComeBack() {
        let cards = [card19, ReleaseNews.Card(id: "1.10")]
        #expect(ReleaseNews.overtaken(cards, installed: "1.10.0").map(\.id) == ["1.9"])
    }

    @Test func testAnUnreachableCardIsNotCountedAsOvertaken() {
        let cards = [card19, ReleaseNews.Card(id: "1.10")]
        #expect(ReleaseNews.overtaken(cards, installed: "1.9.1").isEmpty)
    }

    @Test func testABuildWithoutAReadableVersionShowsNothing() {
        #expect((ReleaseNews.visible([card19], installed: "dev", now: now)) == nil)
    }

    // MARK: - How long it stands

    @Test func testPressingAButtonEndsIt() {
        let seen = ReleaseNews.Card(id: "1.9", seen: true)
        #expect((ReleaseNews.visible([seen], installed: "1.9.1", now: now)) == nil)
    }

    @Test func testItSurvivesItsFirstShowing() {
        let shown = ReleaseNews.Card(id: "1.9", shownCount: 1,
                                     firstShownAt: now.addingTimeInterval(-60))
        #expect((ReleaseNews.visible([shown], installed: "1.9.1", now: now)) != nil)
    }

    @Test func testItLeavesAfterTwoOpenings() {
        let spent = ReleaseNews.Card(id: "1.9", shownCount: ReleaseNews.openings,
                                     firstShownAt: now.addingTimeInterval(-60))
        #expect((ReleaseNews.visible([spent], installed: "1.9.1", now: now)) == nil)
    }

    /// Somebody who neither reads nor dismisses it should not carry it at the top
    /// of the panel for the rest of the release.
    @Test func testItLeavesAfterTwoDaysEvenUntouched() {
        let stale = ReleaseNews.Card(id: "1.9", shownCount: 1,
                                     firstShownAt: now.addingTimeInterval(-ReleaseNews.life))
        #expect((ReleaseNews.visible([stale], installed: "1.9.1", now: now)) == nil)
    }

    @Test func testTwoDaysIsMeasuredFromTheFirstShowingNotFromInstalling() {
        let fresh = ReleaseNews.Card(id: "1.9", shownCount: 1,
                                     firstShownAt: now.addingTimeInterval(-ReleaseNews.life + 60))
        #expect((ReleaseNews.visible([fresh], installed: "1.9.1", now: now)) != nil)
    }

    @Test func testACardNeverDrawnHasNotStartedItsClock() {
        #expect((ReleaseNews.visible([card19], installed: "1.9.1", now: now)) != nil)
    }

    // MARK: - The release a build is preparing

    private let notes21 = "2.1.0 – 2026-09-09\n\n• screenshots with an editor."

    @Test func testTheNotesNameTheReleaseBeingPrepared() {
        #expect(ReleaseNews.preparing(notes: notes21, cards: ["2.0", "2.1"]) == "2.1.0")
    }

    /// The build carrying both would never show a card newer than itself.
    @Test func testACardNewerThanTheNotesIsRefused() {
        #expect((ReleaseNews.preparing(notes: notes21, cards: ["2.1", "2.2"])) == nil)
    }

    @Test func testAMinorReleaseWithoutItsCardIsRefused() {
        #expect((ReleaseNews.preparing(notes: "2.2.0 – 2026-09-20\n\n• more", cards: ["2.1"])) == nil)
    }

    @Test func testAFixWithoutACardOfItsOwnIsAllowed() {
        #expect(ReleaseNews.preparing(notes: "2.1.1 – 2026-09-12\n\n• a fix", cards: ["2.1"]) == "2.1.1")
    }

    @Test func testNotesThatDoNotOpenWithThreeNumbersAreRefused() {
        #expect((ReleaseNews.preparing(notes: "• screenshots with an editor.", cards: ["2.1"])) == nil)
        #expect((ReleaseNews.preparing(notes: "2.1 – 2026-09-09", cards: ["2.1"])) == nil)
        #expect((ReleaseNews.preparing(notes: "2.1.x – 2026-09-09", cards: ["2.1"])) == nil)
    }

    @Test func testSomebodyWhoNeverSawThePreviousCardIsCaughtUp() {
        let previous = ReleaseNews.Card(id: "2.1")
        #expect(ReleaseNews.needsCatchUp(previous: previous))
    }

    @Test func testSomebodyWhoWasShownThePreviousCardIsNotCaughtUp() {
        #expect(!(ReleaseNews.needsCatchUp(previous: ReleaseNews.Card(id: "2.1", seen: true))))
        #expect(!(ReleaseNews.needsCatchUp(previous: ReleaseNews.Card(id: "2.1", shownCount: 1))))
        #expect(!(ReleaseNews.needsCatchUp(previous: ReleaseNews.Card(id: "2.1", firstShownAt: Date()))))
    }
}
