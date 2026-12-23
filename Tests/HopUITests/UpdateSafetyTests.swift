import AppKit
import Foundation
import Testing
import HopCore
@testable import Hop

@Suite(.serialized)
@MainActor
final class UpdateSafetyTests {
    @Test func testDeferredStatusRenderedLinesInEveryLanguage() {
        for lang in AppLanguage.allCases {
            let copy = L10n.t(.updDeferred, lang)
            let font = lang.isRTL ? NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium)
                                  : NSFont.monospacedSystemFont(ofSize: 9, weight: .medium)
            for width: CGFloat in [180, 240, 320] {
                let text = NSTextStorage(string: copy, attributes: [.font: font])
                let layout = NSLayoutManager(), container = NSTextContainer(size: NSSize(width: width, height: 1000))
                container.lineFragmentPadding = 0; layout.addTextContainer(container); text.addLayoutManager(layout)
                layout.ensureLayout(for: container)
                layout.enumerateLineFragments(forGlyphRange: layout.glyphRange(for: container)) { _, _, _, range, _ in
                    let line = (copy as NSString).substring(with: layout.characterRange(forGlyphRange: range, actualGlyphRange: nil)).trimmingCharacters(in: .whitespacesAndNewlines)
                    let words = line.lowercased().components(separatedBy: .whitespaces).filter { !$0.isEmpty }
                    #expect(!(L10n.shortWords(lang).contains(words.last ?? "")), "\(lang.rawValue): \(line)")
                    #expect(!(L10n.trailingWords(lang).contains(words.first ?? "")), "\(lang.rawValue): \(line)")
                }
            }
        }
    }
    private var release: UpdateChecker.ReleaseInfo {
        .init(version: "99.0", zipURL: URL(string: "invalid:no-network")!,
              signatureURL: URL(string: "invalid:no-network")!, critical: true)
    }
    @Test func testManualCheckDefersKnownCriticalReleaseWhileBusy() async {
        let info = release
        let updater = UpdateChecker(findRelease: { info })
        updater.installationAllowed = { false }
        await updater.check(manual: true)
        #expect(updater.status == .deferred)
    }
    @Test func testDirectOnboardingInstallCannotBypassBusyCheck() async {
        let updater = UpdateChecker()
        updater.installationAllowed = { false }
        await updater.install(release)
        #expect(updater.status == .deferred)
    }
    @Test func testWorkStartedDuringManifestFetchIsCheckedAgain() async {
        let info = release
        var busy = false
        let updater = UpdateChecker(findRelease: { busy = true; await Task.yield(); return info })
        updater.installationAllowed = { !busy }
        await updater.check(manual: true)
        #expect(busy)
        #expect(updater.status == .deferred)
    }
    @Test func testManualDeferredRequestSurvivesAutomaticUpdatesDisabled() async {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: UpdateChecker.autoUpdateKey)
        defer {
            if let previous { defaults.set(previous, forKey: UpdateChecker.autoUpdateKey) }
            else { defaults.removeObject(forKey: UpdateChecker.autoUpdateKey) }
        }
        defaults.set(false, forKey: UpdateChecker.autoUpdateKey)
        let updater = UpdateChecker()
        updater.installationAllowed = { false }
        await updater.install(release)
        await updater.installPendingIfPossible(canInstall: { _ in false })
        #expect(updater.pendingRelease?.info.version == "99.0")
        #expect(updater.pendingRelease?.manual == true)
        #expect(updater.status == .deferred)
    }
    @Test func testTorrentRemovalAndSeedingPreventRelaunch() {
        #expect(TorrentController.blocksUpdate(adds: 0, removalsPending: true, torrents: []))
        #expect(TorrentController.blocksUpdate(adds: 1, removalsPending: false, torrents: []))
        func item(_ state: TorrentState, finished: Bool, uploading: Int64) -> TorrentController.TorrentItem {
            .init(id: "test", infoHash: "test", name: "test", files: [], outputFolder: "/unused",
                  stats: TorrentStats(state: state, progressBytes: 1, totalBytes: 1, uploadedBytes: 0,
                                      downloadBps: 0, uploadBps: uploading, peersLive: 0, peersSeen: 0,
                                      etaSeconds: nil, finished: finished, fileProgressBytes: []))
        }
        #expect(TorrentController.blocksUpdate(adds: 0, removalsPending: false,
            torrents: [item(.live, finished: true, uploading: 100)]))
        #expect(TorrentController.blocksUpdate(adds: 0, removalsPending: false,
            torrents: [item(.live, finished: false, uploading: 0)]))
        #expect(!(TorrentController.blocksUpdate(adds: 0, removalsPending: false,
            torrents: [item(.paused, finished: false, uploading: 0)])))
        #expect(!(TorrentController.blocksUpdate(adds: 0, removalsPending: false,
            torrents: [item(.live, finished: true, uploading: 0)])))
    }

    @Test func testAutomaticInstallRechecksLiveIdlePolicy() async {
        let updater = UpdateChecker()
        updater.installationAllowed = { true }
        updater.automaticInstallationAllowed = { _ in false }
        await updater.install(release, manual: false)
        #expect(updater.status == .deferred)
        #expect(updater.pendingRelease?.manual == false)
    }

    @Test func testNewManualCheckDropsWithdrawnPendingRelease() async {
        let info = release
        var found = true
        let updater = UpdateChecker(findRelease: { found ? info : nil })
        updater.installationAllowed = { false }
        await updater.check(manual: true)
        #expect((updater.pendingRelease) != nil)
        found = false
        await updater.check(manual: true)
        #expect((updater.pendingRelease) == nil)
        #expect(updater.status == .upToDate)
    }

    @Test func testFailedRecheckKeepsKnownDeferredRelease() async {
        let info = release
        var fail = false
        let updater = UpdateChecker(findRelease: {
            if fail { throw URLError(.notConnectedToInternet) }
            return info
        })
        updater.installationAllowed = { false }
        await updater.check(manual: true)
        fail = true
        await updater.check(manual: true)
        #expect(updater.pendingRelease?.info.version == "99.0")
        #expect(updater.status == .deferred)
    }

}
