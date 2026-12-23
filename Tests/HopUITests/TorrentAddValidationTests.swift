import Foundation
import Testing
@testable import Hop
import HopCore

@Suite(.serialized)
final class TorrentAddValidationTests {
    @MainActor
    @Test func testInvalidSelectionIsRejectedWithoutAnEngine() async {
        let controller = TorrentController()
        let pending = TorrentController.PendingAdd(source: .file(Data()), name: "test", files: [
            TorrentFile(index: 0, name: "one.bin", lengthBytes: 10, selected: true),
            TorrentFile(index: 1, name: "two.bin", lengthBytes: 10, selected: true),
        ])
        for selection: Set<Int> in [[], [-1], [2], [0, 2]] {
            do {
                try await controller.confirmAdd(pending, selectedIndices: selection)
                Issue.record("Invalid selection was accepted")
            } catch {
                #expect(error as? TorrentEngineClient.EngineError == .invalidSelection)
            }
            #expect(controller.torrents.isEmpty)
        }
    }
}
