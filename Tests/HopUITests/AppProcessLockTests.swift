import Foundation
import Darwin
import Testing
@testable import Hop

@Suite(.serialized)
final class AppProcessLockTests {
    @Test func testIndependentCopiesCannotOwnTheSameUpdateAndReleasePermitsRecovery() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("process-lock-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = try AppProcessLock(directory: directory, name: "hardware")
        #expect(throws: (any Error).self) { _ = try AppProcessLock(directory: directory, name: "hardware") }
        first.release()
        let next = try AppProcessLock(directory: directory, name: "hardware")
        next.release()
    }
    @Test func testReadOnlyPreflightNeverCreatesMissingLockStateAndCapturesContention() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("preflight-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(throws: (any Error).self) { _ = try AppProcessLock(directory: directory, name: "hardware", createIfMissing: false) }
        #expect(!(FileManager.default.fileExists(atPath: directory.path)))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        #expect(throws: (any Error).self) { _ = try AppProcessLock(directory: directory, name: "hardware", createIfMissing: false) }
        #expect(!(FileManager.default.fileExists(atPath: directory.appendingPathComponent("hardware.lock").path)))
        let first = try AppProcessLock(directory: directory, name: "hardware")
        defer { first.release() }
        var reported: Int32?
        #expect(throws: (any Error).self) { _ = try AppProcessLock(directory: directory, name: "hardware", createIfMissing: false, onFlock: { reported = $0 }) }
        #expect(reported == EWOULDBLOCK)
        first.release()
        let next = try AppProcessLock(directory: directory, name: "hardware", createIfMissing: false, onFlock: { reported = $0 })
        next.release()
        #expect(reported == 0)
    }

}
