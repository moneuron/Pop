import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class TorrentEngineClientRequestTests {
    let base = URL(string: "http://127.0.0.1:3030")!

    @Test func testAddListOnlySetsQueryAndBody() {
        let body = Data("magnet:?xt=urn:btih:abc".utf8)
        let r = TorrentEngineClient.addRequest(base: base, body: body,
                                               listOnly: true, outputFolder: nil)
        #expect(r.httpMethod == "POST")
        #expect(r.url!.absoluteString.contains("/torrents"))
        #expect(r.url!.absoluteString.contains("list_only=true"))
        #expect(r.httpBody == body)
    }
    @Test func testAddBodyIsPassedThroughUnchangedForBinary() {
        // The start of a bencoded .torrent ("d8:") — raw bytes must survive
        // verbatim, never re-encoded as a string, or rqbit rejects the payload.
        let body = Data([0x64, 0x38, 0x3a])
        let r = TorrentEngineClient.addRequest(base: base, body: body,
                                               listOnly: false, outputFolder: nil)
        #expect(r.httpBody == body)
    }
    @Test func testUpdateOnlyFilesBody() throws {
        let r = TorrentEngineClient.updateOnlyFilesRequest(base: base, id: "0", indices: [0, 2])
        #expect(r.httpMethod == "POST")
        #expect(r.url!.absoluteString.hasSuffix("/torrents/0/update_only_files"))
        let json = try JSONSerialization.jsonObject(with: r.httpBody!) as! [String: [Int]]
        #expect(json["only_files"] == [0, 2])
    }
    @Test func testStatsPath() {
        let r = TorrentEngineClient.statsRequest(base: base, id: "0")
        #expect(r.httpMethod == "GET")
        #expect(r.url!.absoluteString.hasSuffix("/torrents/0/stats/v1"))
    }
    @Test func testListPath() {
        let r = TorrentEngineClient.listRequest(base: base)
        #expect(r.httpMethod == "GET")
        #expect(r.url!.absoluteString.hasSuffix("/torrents"))
    }
    @Test func testPauseAndDeletePaths() {
        #expect(TorrentEngineClient.pauseRequest(base: base, id: "3").url!.absoluteString.hasSuffix("/torrents/3/pause"))
        #expect(TorrentEngineClient.deleteRequest(base: base, id: "3").url!.absoluteString.hasSuffix("/torrents/3/delete"))
    }
    @Test func testOutputFolderIsPercentEncoded() {
        let r = TorrentEngineClient.addRequest(base: base, body: Data("magnet:x".utf8),
                                               listOnly: false, outputFolder: "/Users/x/My Files")
        #expect(r.url!.absoluteString.contains("output_folder=/Users/x/My%20Files"))
    }
}
