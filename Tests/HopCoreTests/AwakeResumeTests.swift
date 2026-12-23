import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class AwakeResumeTests {
    private let saved = Date(timeIntervalSince1970: 1_000_000)

    private func resume(active: Bool = true, until: Date? = nil, lid: Bool = false) -> AwakeResume {
        AwakeResume(active: active, until: until, optionSeconds: until == nil ? nil : 4 * 3600,
                    lid: lid, savedAt: saved)
    }

    @Test func testEndlessSessionComesBackAfterTheRelaunch() {
        #expect(resume().session(now: saved.addingTimeInterval(5)) == .endless)
    }

    @Test func testTimedSessionKeepsItsOwnEnd() {
        let end = saved.addingTimeInterval(3 * 3600)
        #expect(resume(until: end).session(now: saved.addingTimeInterval(5)) == .until(end))
    }

    @Test func testSessionThatRanOutDuringTheRelaunchStaysOff() {
        let end = saved.addingTimeInterval(3)
        #expect(resume(until: end).session(now: saved.addingTimeInterval(5)) == AwakeResume.Session.none)
    }

    @Test func testNothingComesBackWhenKeepAwakeWasOff() {
        #expect(resume(active: false, lid: true).session(now: saved.addingTimeInterval(5)) == AwakeResume.Session.none)
    }

    @Test func testRecordOlderThanTheRelaunchWindowIsIgnored() {
        let late = saved.addingTimeInterval(AwakeResume.relaunchWindow + 1)
        #expect(resume().session(now: late) == AwakeResume.Session.none)
        #expect(!(resume(lid: true).keepsLid(now: late)))
    }

    @Test func testRecordFromTheFutureIsIgnored() {
        #expect(resume().session(now: saved.addingTimeInterval(-60)) == AwakeResume.Session.none)
    }

    @Test func testLidModeComesBackOnlyWithItsSession() {
        let soon = saved.addingTimeInterval(5)
        #expect(resume(lid: true).keepsLid(now: soon))
        #expect(!(resume(lid: false).keepsLid(now: soon)))
        #expect(!(resume(active: false, lid: true).keepsLid(now: soon)))
        #expect(!(resume(until: saved.addingTimeInterval(3), lid: true).keepsLid(now: soon)))
    }

    @Test func testRecordSurvivesStorage() throws {
        let original = resume(until: saved.addingTimeInterval(900), lid: true)
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(AwakeResume.self, from: data) == original)
    }
    @Test func testLiveEndlessHandoffSurvivesClockChanges() {
        var record = resume(lid: true)
        record.handoffID = UUID()
        for now in [saved.addingTimeInterval(-3600), saved.addingTimeInterval(86400)] {
            #expect(record.session(now: now, liveHandoff: true) == .endless)
            #expect(record.keepsLid(now: now, liveHandoff: true))
            #expect(record.session(now: now, liveHandoff: false) == .none)
        }
        record.active = false
        #expect(record.session(now: saved, liveHandoff: true) == .none)
    }

    @Test func testLegacyRecordDecodesWithoutHandoff() throws {
        let data = try JSONEncoder().encode(resume(lid: true))
        let decoded = try JSONDecoder().decode(AwakeResume.self, from: data)
        #expect((decoded.handoffID) == nil)
        #expect(decoded.session(now: saved) == .endless)
    }

    @Test func testHandoffIDSurvivesStorage() throws {
        var record = resume(lid: true)
        record.handoffID = UUID()
        #expect(try JSONDecoder().decode(AwakeResume.self, from: JSONEncoder().encode(record)) == record)
    }

}
