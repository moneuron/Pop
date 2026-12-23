import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
final class PanelSpaceHeightCacheTests {
    @Test func testExpandedCardCannotLeaveItsHeightForTheNextVisit() {
        let space = UUID()
        var cache = PanelSpaceHeightCache()

        cache.store(190, for: space, revision: cache.revision(for: space))
        #expect(cache.height(for: space) == 190)

        let oldRevision = cache.revision(for: space)
        cache.setExpanded(true, module: "tracker", in: space)
        #expect((cache.height(for: space)) == nil)
        cache.store(340, for: space, revision: cache.revision(for: space))
        #expect((cache.height(for: space)) == nil)

        cache.setExpanded(false, module: "tracker", in: space)
        cache.store(340, for: space, revision: oldRevision)
        #expect((cache.height(for: space)) == nil)
        cache.store(190, for: space, revision: cache.revision(for: space))
        #expect(cache.height(for: space) == 190)
    }

    @Test func testOneCollapsedModuleDoesNotCacheWhileAnotherIsExpanded() {
        let space = UUID()
        var cache = PanelSpaceHeightCache()
        cache.setExpanded(true, module: "tracker", in: space)
        cache.setExpanded(true, module: "todos", in: space)
        cache.setExpanded(false, module: "tracker", in: space)
        cache.store(300, for: space, revision: cache.revision(for: space))
        #expect((cache.height(for: space)) == nil)

        cache.setExpanded(false, module: "todos", in: space)
        cache.store(190, for: space, revision: cache.revision(for: space))
        #expect(cache.height(for: space) == 190)
    }

    @Test func testTabReconfigurationKeepsExpandedCardOutOfTheCache() {
        let space = UUID()
        var cache = PanelSpaceHeightCache()
        cache.setExpanded(true, module: "todos", in: space)
        let beforeChange = cache.revision(for: space)
        cache.clear()
        cache.store(320, for: space, revision: cache.revision(for: space))
        #expect((cache.height(for: space)) == nil)

        cache.setExpanded(false, module: "todos", in: space)
        cache.store(320, for: space, revision: beforeChange)
        #expect((cache.height(for: space)) == nil)
    }

    @Test func testReconfigurationRejectsAFirstMeasurementQueuedBeforeTabsChanged() {
        var cache = PanelSpaceHeightCache()
        let space = UUID()
        let oldRevision = cache.revision(for: space)
        cache.clear()
        cache.store(800, for: space, revision: oldRevision)
        #expect((cache.height(for: space)) == nil)
        cache.store(400, for: space, revision: cache.revision(for: space))
        #expect(cache.height(for: space) == 400)
    }

    @Test func testANothingMeasurementIsNotRemembered() {
        var cache = PanelSpaceHeightCache()
        let space = UUID()
        cache.store(0, for: space, revision: 0)
        #expect((cache.height(for: space)) == nil)
        cache.store(420, for: space, revision: 0)
        cache.store(0, for: space, revision: 0)
        #expect(cache.height(for: space) == 420)
    }
}
