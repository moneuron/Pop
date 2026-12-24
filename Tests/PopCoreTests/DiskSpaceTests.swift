import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class DiskSpaceTests {
    @Test func testFitsBoundary() {
        #expect(DiskSpace.fits(requiredBytes: 100, availableBytes: 100))
        #expect(DiskSpace.fits(requiredBytes: 100, availableBytes: 101))
        #expect(!(DiskSpace.fits(requiredBytes: 100, availableBytes: 99)))
    }
    @Test func testRequiredSumsSelectedOnly() {
        let files = [
            TorrentFile(index: 0, name: "a", lengthBytes: 100, selected: true),
            TorrentFile(index: 1, name: "b", lengthBytes: 50, selected: false),
            TorrentFile(index: 2, name: "c", lengthBytes: 25, selected: true),
        ]
        #expect(DiskSpace.required(for: files) == 125)
    }
}
