import Foundation
import Testing
@testable import HopCore

/// When the one-time donation banner is owed, and when it never is.
@Suite(.serialized)
final class DonationBannerTests {

    private let now = Date(timeIntervalSince1970: 2_000_000_000)

    @Test func testAnUpdaterSeesItAtOnce() {
        let suite = "donate-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        DonationBanner.stampForUpdater(defaults, onboardingDone: true, now: now)
        let dueAt = defaults.object(forKey: DonationBanner.dueAtKey) as? Date
        #expect(dueAt == now)
        #expect(DonationBanner.isDue(done: false, dueAt: dueAt, onboardingDone: true, now: now))
    }

    @Test func testAFreshInstallSeesItFourteenDaysAfterTheWizard() {
        let dueAt = DonationBanner.dueDateAfterWizard(now: now)
        #expect(dueAt.timeIntervalSince(now) == 14 * 86_400)
        #expect(!(DonationBanner.isDue(done: false, dueAt: dueAt, onboardingDone: true, now: now)))
        #expect(!(DonationBanner.isDue(done: false, dueAt: dueAt, onboardingDone: true,
                                            now: now.addingTimeInterval(14 * 86_400 - 1))))
        #expect(DonationBanner.isDue(done: false, dueAt: dueAt, onboardingDone: true,
                                           now: now.addingTimeInterval(14 * 86_400)))
    }

    @Test func testItStaysUntilDismissedHoweverLateItIs() {
        let dueAt = DonationBanner.dueDateAfterWizard(now: now)
        #expect(DonationBanner.isDue(done: false, dueAt: dueAt, onboardingDone: true,
                                           now: now.addingTimeInterval(400 * 86_400)))
    }

    @Test func testDismissedMeansNeverAgain() {
        #expect(!(DonationBanner.isDue(done: true, dueAt: now, onboardingDone: true,
                                            now: now.addingTimeInterval(1000 * 86_400))))
    }

    @Test func testNotWhileTheWizardIsNotDone() {
        #expect(!(DonationBanner.isDue(done: false, dueAt: now, onboardingDone: false, now: now)))
    }

    @Test func testLaunchStampsNothingBeforeTheWizardAndNeverOverwrites() {
        let suite = "donate-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        DonationBanner.stampForUpdater(defaults, onboardingDone: false, now: now)
        #expect((defaults.object(forKey: DonationBanner.dueAtKey)) == nil)
        let later = DonationBanner.dueDateAfterWizard(now: now)
        defaults.set(later, forKey: DonationBanner.dueAtKey)
        DonationBanner.stampForUpdater(defaults, onboardingDone: true, now: now)
        #expect(defaults.object(forKey: DonationBanner.dueAtKey) as? Date == later)
    }

    @Test func testRussianGoesToItsOwnPage() {
        #expect(DonationBanner.pageURL(russian: true) == "https://web.tribute.tg/d/Nvp")
        #expect(DonationBanner.pageURL(russian: false) == "https://web.tribute.tg/d/Nvk")
    }
}
