import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
final class PanelHeightLimitTests {
    @Test func testPanelIsMeasuredAgainstTheScreenOfItsIcon() {
        #expect(PanelHeightLimit.screenVisibleHeight(
            iconVisible: true, iconScreen: 847, primaryScreen: 1410) == 847)
    }

    @Test func testHiddenIconOpensThePanelOnThePrimaryScreen() {
        #expect(PanelHeightLimit.screenVisibleHeight(
            iconVisible: false, iconScreen: 847, primaryScreen: 1410) == 1410)
    }

    @Test func testIconWithoutAScreenFallsBackToThePrimaryOne() {
        #expect(PanelHeightLimit.screenVisibleHeight(
            iconVisible: true, iconScreen: nil, primaryScreen: 1410) == 1410)
    }

    @Test func testCeilingLeavesTheMarginBelowTheMenuBar() {
        #expect(PanelHeightLimit.ceiling(screenVisibleHeight: 1410) == 1378)
    }

    @Test func testCeilingWithoutAScreenFallsBackToASmallOne() {
        #expect(PanelHeightLimit.ceiling(screenVisibleHeight: nil) == 768)
    }

    @Test func testPanelTallerThanItsScreenIsCutToTheCeiling() {
        let asked = CGSize(width: 368, height: 2174)
        let clamped = PanelHeightLimit.clamp(asked, screenVisibleHeight: 1410)
        #expect(clamped == CGSize(width: 368, height: 1378))
    }

    @Test func testPanelThatFitsKeepsItsSize() {
        let asked = CGSize(width: 368, height: 540)
        #expect(PanelHeightLimit.clamp(asked, screenVisibleHeight: 1410) == asked)
    }

    @Test func testSizeIsUntouchedWhileNoScreenIsRecorded() {
        let asked = CGSize(width: 368, height: 2174)
        #expect(PanelHeightLimit.clamp(asked, screenVisibleHeight: nil) == asked)
    }

    @Test func testClipboardCeilingFollowsThePanelScreenNotTheTallerOne() {
        #expect(PanelHeightLimit.clipboardCeiling(screenVisibleHeight: 870) == 310)
        #expect(PanelHeightLimit.clipboardCeiling(screenVisibleHeight: 1410) == 430)
    }

    @Test func testClipboardCeilingNeverDropsBelowAFewRows() {
        #expect(PanelHeightLimit.clipboardCeiling(screenVisibleHeight: 600) == 208)
    }
}
