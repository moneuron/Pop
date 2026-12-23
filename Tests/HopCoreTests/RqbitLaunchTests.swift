import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class RqbitLaunchTests {
    @Test func testFullArgsInCorrectOrder() {
        let a = RqbitLaunch.arguments(port: 1234, downloadFolder: "/out", persistenceDir: "/p",
                                      rateDownBps: 2_000_000, rateUpBps: 500_000)
        #expect(a == ["--http-api-listen-addr", "127.0.0.1:1234",
                           "--ratelimit-download", "2000000",
                           "--ratelimit-upload", "500000",
                           "server", "start", "--persistence-location", "/p", "/out"])
    }
    @Test func testNoRateLimitsWhenNil() {
        let a = RqbitLaunch.arguments(port: 3030, downloadFolder: "/out", persistenceDir: "/p",
                                      rateDownBps: nil, rateUpBps: nil)
        #expect(a == ["--http-api-listen-addr", "127.0.0.1:3030",
                           "server", "start", "--persistence-location", "/p", "/out"])
    }
    @Test func testGlobalFlagsBeforeServerStartAndPersistenceAfter() {
        let a = RqbitLaunch.arguments(port: 1, downloadFolder: "/o", persistenceDir: "/p",
                                      rateDownBps: 10, rateUpBps: nil)
        let serverIdx = a.firstIndex(of: "server")!
        #expect((a.firstIndex(of: "--http-api-listen-addr")!) < (serverIdx))
        #expect((a.firstIndex(of: "--ratelimit-download")!) < (serverIdx))
        #expect((a.firstIndex(of: "--persistence-location")!) > (serverIdx))
        #expect(a.last == "/o") // download folder is the trailing positional
    }
}
