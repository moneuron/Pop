import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class TorrentRemovalsTests {
    private let a = String(repeating: "a", count: 40)
    private let b = String(repeating: "b", count: 40)

    @Test func testARemovalStaysPendingUntilTheEngineStopsListingIt() {
        var r = TorrentRemovals()
        r.add(infoHash: a, deleteFiles: false)
        #expect(r.contains(a))

        #expect(r.settle(listed: [a]) == [])
        #expect(r.contains(a), "the engine still holds it: the removal did not land")

        #expect(r.settle(listed: []) == [PendingTorrentRemoval(infoHash: a, deleteFiles: false)])
        #expect(r.isEmpty)
    }

    @Test func testHashesAreComparedWithoutCase() {
        var r = TorrentRemovals()
        r.add(infoHash: a.uppercased(), deleteFiles: false)
        #expect(r.contains(a))
        #expect(r.settle(listed: [a]).count == 0)
        #expect(r.settle(listed: [b]).count == 1)
    }

    @Test func testDeletingWithFilesWinsOverAnEarlierForget() {
        var r = TorrentRemovals()
        r.add(infoHash: a, deleteFiles: true)
        r.add(infoHash: a, deleteFiles: false)
        #expect(r.pending == [PendingTorrentRemoval(infoHash: a, deleteFiles: true)])
        r.add(infoHash: b, deleteFiles: false)
        r.add(infoHash: b, deleteFiles: true)
        #expect(r.pending.last == PendingTorrentRemoval(infoHash: b, deleteFiles: true))
        #expect(r.pending.count == 2)
    }

    @Test func testAddingTheTorrentBackCancelsItsRemoval() {
        var r = TorrentRemovals()
        r.add(infoHash: a, deleteFiles: false)
        r.cancel(infoHash: a.uppercased())
        #expect(!(r.contains(a)))
    }

    @Test func testVisibleHidesTorrentsStillBeingRemoved() {
        var r = TorrentRemovals()
        r.add(infoHash: a, deleteFiles: false)
        #expect(r.visible([a, b], infoHash: { $0 }) == [b])
    }

    @Test func testPlaceholdersTravelWithTheRemovalUntilItSettles() throws {
        var r = TorrentRemovals()
        let files = [PendingTorrentRemoval.Placeholder(name: "movie.mkv", lengthBytes: 100)]
        r.add(infoHash: a, deleteFiles: false, outputFolder: "/dl", placeholders: files)
        r.add(infoHash: a, deleteFiles: false)
        var back = try JSONDecoder().decode(TorrentRemovals.self, from: JSONEncoder().encode(r))
        let settled = back.settle(listed: [])
        #expect(settled.first?.outputFolder == "/dl")
        #expect(settled.first?.placeholders == files)
    }

    @Test func testAFileWithoutPlaceholderFieldsStillDecodes() throws {
        let json = #"{"pending":[{"infoHash":"\#(a)","deleteFiles":true}]}"#
        let r = try JSONDecoder().decode(TorrentRemovals.self, from: Data(json.utf8))
        #expect(r.pending == [PendingTorrentRemoval(infoHash: a, deleteFiles: true)])
    }

    @Test func testSomethingThatIsNotAnInfoHashIsNeverKept() throws {
        var r = TorrentRemovals()
        r.add(infoHash: "../torrents x", deleteFiles: true)
        #expect(r.isEmpty)
        let json = #"{"pending":[{"infoHash":"a b%","deleteFiles":true},{"infoHash":"\#(b)","deleteFiles":false}]}"#
        let decoded = try JSONDecoder().decode(TorrentRemovals.self, from: Data(json.utf8))
        #expect(decoded.pending.map(\.infoHash) == [b])
    }

    @Test func testRoundTripsThroughJSON() throws {
        var r = TorrentRemovals()
        r.add(infoHash: a, deleteFiles: true)
        let back = try JSONDecoder().decode(TorrentRemovals.self, from: JSONEncoder().encode(r))
        #expect(back == r)
    }
}
