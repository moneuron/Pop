import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
final class TorrentSourceFileTests {
    @Test func testPersistedSourceMovesOnlyTheOriginalAndKeepsDownloads() throws {
        try withFiles { source, payload, data in
            let reference = TorrentSourceFile(url: source, data: data)
            let restored = try JSONDecoder().decode(TorrentSourceFile.self, from: JSONEncoder().encode(reference))
            let trash = source.deletingLastPathComponent().appendingPathComponent("discarded.torrent")
            try restored.trash { try FileManager.default.moveItem(at: $0, to: trash) }
            #expect(!(FileManager.default.fileExists(atPath: source.path)))
            let trashData = try Data(contentsOf: trash)
            let payloadData = try Data(contentsOf: payload)
            #expect(trashData == data)
            #expect(payloadData == Data("download".utf8))
        }
    }

    @Test func testReplacedSourceIsNotDeleted() throws {
        try withFiles { source, payload, data in
            let reference = TorrentSourceFile(url: source, data: data)
            try Data("replacement".utf8).write(to: source)
            #expect(throws: (any Error).self) { _ = try reference.trash { _ in Issue.record("must not trash a changed source") } }
            let sourceData = try Data(contentsOf: source)
            #expect(sourceData == Data("replacement".utf8))
            #expect(FileManager.default.fileExists(atPath: payload.path))
        }
    }

    @Test func testMissingSourceDoesNotBlockRemoval() throws {
        try withFiles { source, _, data in
            let reference = TorrentSourceFile(url: source, data: data)
            try FileManager.default.removeItem(at: source)
            #expect(throws: Never.self) { _ = try reference.trash { _ in Issue.record("missing source must not be trashed") } }
        }
    }

    @Test func testSymlinkCannotDeleteItsTarget() throws {
        try withFiles { source, payload, data in
            let reference = TorrentSourceFile(url: source, data: data)
            try FileManager.default.removeItem(at: source)
            try FileManager.default.createSymbolicLink(at: source, withDestinationURL: payload)
            #expect(throws: (any Error).self) { _ = try reference.trash { _ in Issue.record("must reject symlink") } }
            let payloadData = try Data(contentsOf: payload)
            #expect(payloadData == Data("download".utf8))
        }
    }

    @Test func testFailedMoveLeavesSourceAndDownloadOnDisk() throws {
        try withFiles { source, payload, data in
            let reference = TorrentSourceFile(url: source, data: data)
            #expect(throws: (any Error).self) { _ = try reference.trash { _ in throw CocoaError(.fileWriteNoPermission) } }
            let sourceData = try Data(contentsOf: source)
            #expect(sourceData == data)
            #expect(FileManager.default.fileExists(atPath: payload.path))
        }
    }

    private func withFiles(_ body: (URL, URL, Data) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let source = folder.appendingPathComponent("source.torrent")
        let payload = folder.appendingPathComponent("download.bin")
        let data = Data("d4:infod4:name8:downloadee".utf8)
        try data.write(to: source)
        try Data("download".utf8).write(to: payload)
        try body(source, payload, data)
    }
}
