import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class TorrentEngineClientTests {
    let base = URL(string: "http://127.0.0.1:3030")!
    private func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")!)
    }
    struct StubTransport: HTTPTransport {
        let data: Data
        let status: Int
        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            (data, HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
    }
    struct AuthCheckingTransport: HTTPTransport {
        let expected: String
        let data: Data
        func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            guard request.value(forHTTPHeaderField: "Authorization") == expected else { throw URLError(.userAuthenticationRequired) }
            return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
    }

    @Test func testStatsRoundTrip() async throws {
        let client = TorrentEngineClient(baseURL: base, basicAuth: "hop:t",
                                         transport: StubTransport(data: try fixture("rqbit-stats"), status: 200))
        let stats = try await client.stats(id: "0")
        #expect((stats.totalBytes) > (0))
        #expect(stats.peersLive == 104)
    }
    @Test func testListRoundTrip() async throws {
        let client = TorrentEngineClient(baseURL: base, basicAuth: "hop:t",
                                         transport: StubTransport(data: try fixture("rqbit-list"), status: 200))
        let items = try await client.list()
        #expect(items.count == 1)
        #expect(items[0].id == "0")
    }
    @Test func testAddListOnlyRoundTrip() async throws {
        let client = TorrentEngineClient(baseURL: base, basicAuth: "hop:t",
                                         transport: StubTransport(data: try fixture("rqbit-add-list-only"), status: 200))
        let r = try await client.addListOnly(body: Data("magnet:x".utf8))
        #expect((r.id) == nil)
        #expect(r.files.count == 1)
    }
    @Test func testAddsBasicAuthHeader() async throws {
        let expected = "Basic " + Data("hop:secret".utf8).base64EncodedString()
        let client = TorrentEngineClient(baseURL: base, basicAuth: "hop:secret",
                                         transport: AuthCheckingTransport(expected: expected, data: try fixture("rqbit-list")))
        _ = try await client.list() // succeeds only if the Authorization header matched
    }
    @Test func testNon2xxThrows() async throws {
        let client = TorrentEngineClient(baseURL: base, basicAuth: "hop:t",
                                         transport: StubTransport(data: Data(), status: 500))
        do { _ = try await client.list(); Issue.record("expected throw") }
        catch { #expect(error as? TorrentEngineClient.EngineError == .http(500)) }
    }
}
