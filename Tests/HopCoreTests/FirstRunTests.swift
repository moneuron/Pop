import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class FirstRunTests {
    @Test func testAnEmptyDomainIsAFreshInstall() {
        #expect(FirstRun.isFresh(domain: [:]))
    }

    @Test func testKeysThatAreNotOursDoNotCount() {
        #expect(FirstRun.isFresh(domain: [
            "NSWindow Frame SUStatusFrame": "0 0 400 200",
            "AppleLanguages": ["en"],
            "NSNavLastRootDirectory": "~/Downloads",
        ]))
    }

    @Test func testAStoredArrangementMeansHopHasRunBefore() {
        #expect(!(FirstRun.isFresh(domain: ["panelTabs": "{}"])))
    }

    @Test func testAReleaseFlagMeansHopHasRunBefore() {
        #expect(!(FirstRun.isFresh(domain: ["newsSeen.1.9": true])))
        #expect(!(FirstRun.isFresh(domain: ["featureSeen.torrent": true])))
        #expect(!(FirstRun.isFresh(domain: ["permissionsReset.1.10.0": true])))
    }

    @Test func testAHalfFinishedWizardIsNotFresh() {
        #expect(!(FirstRun.isFresh(domain: ["onboardingStep": 3])))
    }

    @Test func testEveryMarkIsRecognised() {
        for mark in FirstRun.marks {
            #expect(!(FirstRun.isFresh(domain: [mark: true])), Comment(rawValue: mark))
        }
    }

    @Test func testANewMacGetsTheWizard() {
        #expect(FirstRun.needsWizard(domain: [:]))
    }

    @Test func testAnUpdateSkipsTheWizard() {
        #expect(!(FirstRun.needsWizard(domain: ["panelTabs": "{}", "newsSeen.1.9": true])))
    }

    @Test func testAWizardLeftHalfwayReopens() {
        #expect(FirstRun.needsWizard(domain: [
            "panelTabs": "{}", "onboardingSeededAllOn": true, "onboardingStep": 6,
        ]))
    }

    @Test func testAWizardQuitOnItsFirstScreenReopens() {
        #expect(FirstRun.needsWizard(domain: [
            "panelTabs": "{}", "onboardingSeededAllOn": true,
        ]))
    }

    @Test func testAFinishedWizardStaysFinished() {
        #expect(!(FirstRun.needsWizard(domain: [
            "onboardingDone": true, "onboardingSeededAllOn": true, "onboardingStep": 6,
        ])))
    }

    @Test func testAReplayKeepsModulesDonationDateAndGrids() {
        let replay = FirstRun.wizardEffects(isReplay: true, wantsApps: true, hasAppsGrid: true)
        #expect(!(replay.seedsEveryModule))
        #expect(!(replay.stampsDonationDate))
        #expect(!(replay.addsAppsGrid))
        #expect(FirstRun.wizardEffects(isReplay: true, wantsApps: true, hasAppsGrid: false).addsAppsGrid)
    }

    @Test func testAFirstRunSeedsStampsAndMakesTheGrid() {
        #expect(FirstRun.wizardEffects(isReplay: false, wantsApps: true, hasAppsGrid: false) == .init(seedsEveryModule: true, stampsDonationDate: true, addsAppsGrid: true))
        #expect(!(FirstRun.wizardEffects(isReplay: false, wantsApps: false, hasAppsGrid: false).addsAppsGrid))
    }
}
