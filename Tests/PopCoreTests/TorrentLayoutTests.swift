import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class TorrentLayoutTests {
    @Test func testSingleFileWritesDirectly() {
        // One file IS the payload — no wrapper folder.
        #expect((TorrentLayout.subfolder(torrentName: "Ubuntu.iso", fileCount: 1)) == nil)
    }

    @Test func testMultiFileNestsUnderTorrentName() {
        #expect(TorrentLayout.subfolder(torrentName: "Game of Thrones S08 400p Amedia", fileCount: 24) == "Game of Thrones S08 400p Amedia")
    }

    @Test func testNameSanitizedToOneComponent() {
        // Path separators would break out of the chosen folder — collapse them.
        #expect(TorrentLayout.subfolder(torrentName: "season/1: extras", fileCount: 3) == "season-1- extras")
    }

    @Test func testUnusableNameFallsBackToNoWrapper() {
        #expect((TorrentLayout.subfolder(torrentName: "   ", fileCount: 5)) == nil)
        #expect((TorrentLayout.subfolder(torrentName: "..", fileCount: 5)) == nil)
        #expect((TorrentLayout.subfolder(torrentName: "/", fileCount: 5)) == nil)
        #expect((TorrentLayout.subfolder(torrentName: "...", fileCount: 5)) == nil)   // only dots
        #expect((TorrentLayout.subfolder(torrentName: "---", fileCount: 5)) == nil)   // only dashes after sanitize
        #expect((TorrentLayout.subfolder(torrentName: ":", fileCount: 5)) == nil)
    }

    @Test func testNameCollapsesEverySeparatorKind() {
        // Every separator/NUL becomes '-' so the result is ONE path component.
        #expect(TorrentLayout.subfolder(torrentName: "a/b:c\u{0}d", fileCount: 2) == "a-b-c-d")
    }

    // MARK: - Member-path safety (traversal guard)

    @Test func testUnsafePathsRejected() {
        #expect(TorrentLayout.hasUnsafePath(["../etc/passwd"]))
        #expect(TorrentLayout.hasUnsafePath(["a/../../b"]))
        #expect(TorrentLayout.hasUnsafePath(["/absolute/path"]))
        #expect(TorrentLayout.hasUnsafePath(["dir/../x"]))
        #expect(TorrentLayout.hasUnsafePath(["nul\u{0}byte"]))
        #expect(TorrentLayout.hasUnsafePath([".."]))
        #expect(TorrentLayout.hasUnsafePath(["ok.txt", "../evil"]))  // any bad member taints the set
    }

    @Test func testSafePathsAccepted() {
        #expect(!(TorrentLayout.hasUnsafePath(["Eng/ep1.srt", "movie.avi"])))
        #expect(!(TorrentLayout.hasUnsafePath(["a/b/c.iso"])))
        #expect(!(TorrentLayout.hasUnsafePath([])))
        #expect(!(TorrentLayout.hasUnsafePath(["..dots..in..name.txt"])))  // dots not a whole component
        #expect(!(TorrentLayout.hasUnsafePath(["a.b/c..d/e"])))            // '..' inside a name, not alone
        #expect(!(TorrentLayout.hasUnsafePath(["trailing/"])))            // trailing slash ⇒ empty comp, safe
    }

    // MARK: - Payload deletion probe (files removed from disk under the engine)

    @Test func testSingleFileProbeIsTheFileItself() {
        // Single-file torrent writes straight into the chosen folder.
        #expect(TorrentLayout.payloadProbePaths(outputFolder: "/Users/x/Downloads", fileNames: ["Ubuntu.iso"]) == ["/Users/x/Downloads/Ubuntu.iso"])
    }

    @Test func testMultiFileProbeIsTheWrapperFolder() {
        // Multi-file torrent is nested; the wrapper folder is the probe.
        #expect(TorrentLayout.payloadProbePaths(outputFolder: "/Users/x/Downloads/GoT S08", fileNames: ["ep1.mkv", "ep2.mkv"]) == ["/Users/x/Downloads/GoT S08"])
    }

    @Test func testNoFileDetailYieldsNoProbe() {
        // Nothing to key off ⇒ never flag as missing.
        #expect(TorrentLayout.payloadProbePaths(outputFolder: "/Users/x/Downloads", fileNames: []).isEmpty)
    }

    @Test func testMissingWhenSingleFileGone() {
        let missing = TorrentLayout.payloadMissing(
            outputFolder: "/dl", fileNames: ["movie.mkv"], exists: { _ in false })
        #expect(missing)
    }

    @Test func testPresentWhenSingleFileExists() {
        let missing = TorrentLayout.payloadMissing(
            outputFolder: "/dl", fileNames: ["movie.mkv"], exists: { $0 == "/dl/movie.mkv" })
        #expect(!(missing))
    }

    @Test func testMissingWhenWrapperFolderGone() {
        let missing = TorrentLayout.payloadMissing(
            outputFolder: "/dl/show", fileNames: ["a.mkv", "b.mkv"], exists: { _ in false })
        #expect(missing)
    }

    @Test func testPresentWhenWrapperFolderExists() {
        let missing = TorrentLayout.payloadMissing(
            outputFolder: "/dl/show", fileNames: ["a.mkv", "b.mkv"], exists: { $0 == "/dl/show" })
        #expect(!(missing))
    }

    @Test func testNoFileDetailNeverMissing() {
        // Empty file list ⇒ no probe ⇒ never reported missing, even if nothing exists.
        let missing = TorrentLayout.payloadMissing(
            outputFolder: "/dl", fileNames: [], exists: { _ in false })
        #expect(!(missing))
    }
    // MARK: - Which rows the probe watches

    @Test func testProbeWatchesALiveDownloadWithBytesOnDisk() {
        #expect(TorrentLayout.watchesPayload(state: .live, progressBytes: 10, flagged: false, paused: false))
    }

    @Test func testProbeWatchesAFinishedSeedingTorrent() {
        #expect(TorrentLayout.watchesPayload(state: .live, progressBytes: 9_128_454_644, flagged: false, paused: false))
    }

    @Test func testProbeSkipsRowsItCannotJudge() {
        #expect(!(TorrentLayout.watchesPayload(state: .live, progressBytes: 0, flagged: false, paused: false)))
        #expect(!(TorrentLayout.watchesPayload(state: .paused, progressBytes: 10, flagged: false, paused: false)))
        #expect(!(TorrentLayout.watchesPayload(state: .initializing, progressBytes: 10, flagged: false, paused: false)))
        #expect(!(TorrentLayout.watchesPayload(state: .live, progressBytes: 10, flagged: true, paused: false)))
        #expect(!(TorrentLayout.watchesPayload(state: .live, progressBytes: 10, flagged: false, paused: true)))
    }

    // MARK: - Placeholders the engine re-creates for a vanished payload

    @Test func testOnlyFullLengthFilesWithoutBlocksArePlaceholders() {
        let disk: [String: (size: Int64, blocks: Int64, dataless: Bool)] = [
            "/dl/show/a.mkv": (size: 100, blocks: 0, dataless: false),
            "/dl/show/b.mkv": (size: 100, blocks: 8, dataless: false),
        ]
        #expect(TorrentLayout.emptyPlaceholders(outputFolder: "/dl/show",
                                            files: [("a.mkv", 100), ("b.mkv", 100), ("c.mkv", 100)],
                                            stat: { disk[$0] }) == ["/dl/show/a.mkv"])
    }

    @Test func testABlocklessFileOfAnotherLengthIsNotAPlaceholder() {
        #expect(TorrentLayout.emptyPlaceholders(outputFolder: "/dl", files: [("movie.mkv", 100)],
                                            stat: { _ in (size: 99, blocks: 0, dataless: false) }) == [])
    }

    @Test func testAFileICloudEvictedIsNotAPlaceholder() {
        #expect(TorrentLayout.emptyPlaceholders(outputFolder: "/dl", files: [("movie.mkv", 100)],
                                            stat: { _ in (size: 100, blocks: 0, dataless: true) }) == [])
    }

    @Test func testEmptiedFoldersStopAtTheOutputFolderDeepestFirst() {
        #expect(TorrentLayout.emptiedFolders(outputFolder: "/dl/show",
                                         removed: ["/dl/show/Eng/s1/a.srt", "/dl/show/b.mkv", "/elsewhere/c"]) == ["/dl/show/Eng/s1", "/dl/show/Eng", "/dl/show"])
        #expect(TorrentLayout.emptiedFolders(outputFolder: "/dl/show", removed: ["/dl/showcase/x"]) == [])
    }

    @Test func testAnEmptyFileIsNotAPlaceholder() {
        #expect(TorrentLayout.emptyPlaceholders(outputFolder: "/dl", files: [("movie.mkv", 0)],
                                            stat: { _ in (size: 0, blocks: 0, dataless: false) }) == [])
    }

    @Test func testPlaceholderNamesThatEscapeTheFolderAreIgnored() {
        #expect(TorrentLayout.emptyPlaceholders(outputFolder: "/dl", files: [("../etc/x", 10)],
                                            stat: { _ in (size: 10, blocks: 0, dataless: false) }) == [])
    }
}
