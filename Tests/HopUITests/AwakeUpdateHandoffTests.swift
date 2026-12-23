import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
final class AwakeUpdateHandoffTests {
    @Test func testGuardAcknowledgesOnlyAfterAssertionAndReleasesOnAdoption() throws {
        let id = UUID()
        let directory = try AwakeUpdateHandoff.makeDirectory(id: id)
        defer { try? FileManager.default.removeItem(at: directory) }
        var acquired = false, released = false, sleeps = 0
        AwakeUpdateHandoff.serve(id: id, keepDisplay: true, acquire: { display in
            #expect(display)
            #expect(!(FileManager.default.fileExists(atPath: directory.appendingPathComponent("ready").path)))
            acquired = true
            return { released = true }
        }, sleep: { _ in
            #expect(acquired)
            #expect(AwakeUpdateHandoff.processID(id: id) == ProcessInfo.processInfo.processIdentifier)
            #expect(!(released))
            #expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent("ready").path))
            sleeps += 1
            AwakeUpdateHandoff.finish(id: id)
        })
        #expect(sleeps == 1)
        #expect(released)
    }

    @Test func testGuardFailureDoesNotAdvertiseReadiness() throws {
        let id = UUID()
        let directory = try AwakeUpdateHandoff.makeDirectory(id: id)
        defer { try? FileManager.default.removeItem(at: directory) }
        AwakeUpdateHandoff.serve(id: id, keepDisplay: false, acquire: { _ in nil },
            sleep: { _ in Issue.record("Failed assertion must not wait") })
        #expect(!(FileManager.default.fileExists(atPath: directory.appendingPathComponent("ready").path)))
    }

    @Test func testEndlessGuardWaitsUntilExplicitRelease() throws {
        let id = UUID()
        let directory = try AwakeUpdateHandoff.makeDirectory(id: id)
        var released = false, checks = 0
        AwakeUpdateHandoff.serve(id: id, keepDisplay: false, acquire: { _ in { released = true } },
            sleep: { _ in
                checks += 1
                #expect(!(released))
                #expect(AwakeUpdateHandoff.isLive(id: id))
                if checks == 3 { AwakeUpdateHandoff.finish(id: id) }
            })
        #expect(released)
        #expect(checks == 3)
        #expect(!(FileManager.default.fileExists(atPath: directory.path)))
    }

    @Test func testMissingLeaseNeverAcquiresPowerAssertion() {
        AwakeUpdateHandoff.serve(id: UUID(), keepDisplay: false, acquire: { _ in
            Issue.record("No lease must not change power state"); return nil
        }, sleep: { _ in Issue.record("No lease must not wait") })
    }
    @Test func testReadyFileWithoutLiveGuardCannotBypassSingleInstance() throws {
        let id = UUID()
        let directory = try AwakeUpdateHandoff.makeDirectory(id: id)
        defer { AwakeUpdateHandoff.finish(id: id) }
        try Data("12345".utf8).write(to: directory.appendingPathComponent("ready"))
        _ = FileManager.default.createFile(atPath: directory.appendingPathComponent("lock").path, contents: Data())
        #expect(!(AwakeUpdateHandoff.isLive(id: id)))
        #expect((AwakeUpdateHandoff.processID(id: id)) == nil)
    }

    @Test func testGuardRecoveryDistinguishesLiveLostAndRestoredProtection() throws {
        let id = UUID()
        _ = try AwakeUpdateHandoff.makeDirectory(id: id)
        AwakeUpdateHandoff.serve(id: id, keepDisplay: false, acquire: { _ in {} }, sleep: { _ in
            #expect(AwakeUpdateHandoff.recover(id: id, acquire: { false }) == .guarded)
            #expect(AwakeUpdateHandoff.recover(id: id, acquire: { true }) == .owned)
            AwakeUpdateHandoff.finish(id: id)
        })
        #expect(AwakeUpdateHandoff.recover(id: id, acquire: { false }) == .lost)
        #expect(AwakeUpdateHandoff.recover(id: id, acquire: { true }) == .owned)
    }

}
