import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class RqbitListDecodingTests {
    private func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")!
        return try Data(contentsOf: url)
    }
    private let expectedInfoHash = "481b6e3617be4c88f96cb25e47c9d8272130071e"
    private let torrentName = "debian-13.6.0-amd64-netinst.iso"

    @Test func testListOnlyHasNoIdButHasFiles() throws {
        let r = try RqbitDecoding.addResult(from: fixture("rqbit-add-list-only"))
        #expect((r.id) == nil)
        #expect(r.infoHash == expectedInfoHash)
        #expect(r.name == torrentName)
        #expect(r.files.count == 1)
        #expect(r.files[0].index == 0)
        #expect(r.files[0].name == torrentName)
        #expect(r.files[0].lengthBytes == 791674880)
        #expect(r.files[0].selected)
    }
    @Test func testRealAddHasIntegerId() throws {
        let r = try RqbitDecoding.addResult(from: fixture("rqbit-add"))
        #expect(r.id == "0")
        #expect(r.infoHash == expectedInfoHash)
        #expect(r.files.count == 1)
    }
    @Test func testListDecodesItems() throws {
        let items = try RqbitDecoding.list(from: fixture("rqbit-list"))
        #expect(items.count == 1)
        #expect(items[0].id == "0")
        #expect(items[0].infoHash == expectedInfoHash)
        #expect(items[0].name == torrentName)
    }

    // rqbit 9.0.1 adds total_pieces, per-file components/attributes and drops the
    // trailing slash on a listed output_folder; the fields Pop reads are unchanged.
    @Test func testRqbit9ListOnlyDecodes() throws {
        let r = try RqbitDecoding.addResult(from: fixture("rqbit9-add-list-only"))
        #expect((r.id) == nil)
        #expect(r.infoHash == "8a6007286dfea5b2a5bbda15a6a774434eb03ed7")
        #expect(r.name == "hns-stan.mkv")
        #expect(r.files.count == 1)
        #expect(r.files[0].lengthBytes == 9128454644)
        #expect(r.files[0].selected)
    }
    @Test func testRqbit9ListDecodes() throws {
        let items = try RqbitDecoding.list(from: fixture("rqbit9-list"))
        #expect(items.count == 1)
        #expect(items[0].id == "0")
        #expect(items[0].infoHash == "8a6007286dfea5b2a5bbda15a6a774434eb03ed7")
        #expect(items[0].outputFolder == "/tmp/pop-tests/out")
    }
}
