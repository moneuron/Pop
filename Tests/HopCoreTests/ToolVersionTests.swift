import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class ToolVersionTests {
    @Test func testNoMinimumNeverAsksForUpdate() {
        #expect(!(ToolVersion.isBelow("1.0", minimum: nil)))
        #expect(!(ToolVersion.isBelow(nil, minimum: nil)))
    }

    /// Installs made before versions were recorded have no version on disk; the
    /// only engine ever shipped that way is 8.1.1, so unknown counts as old.
    @Test func testUnknownInstalledVersionIsBelowAnyMinimum() {
        #expect(ToolVersion.isBelow(nil, minimum: "9.0.1"))
        #expect(ToolVersion.isBelow("", minimum: "9.0.1"))
        #expect(ToolVersion.isBelow("garbage", minimum: "9.0.1"))
    }

    @Test func testComparesComponentsNumerically() {
        #expect(ToolVersion.isBelow("8.1.1", minimum: "9.0.1"))
        #expect(!(ToolVersion.isBelow("9.0.1", minimum: "9.0.1")))
        #expect(!(ToolVersion.isBelow("9.0.10", minimum: "9.0.2")))
        #expect(ToolVersion.isBelow("9.0.2", minimum: "9.0.10"))
        #expect(!(ToolVersion.isBelow("9.1", minimum: "9.0.1")))
        #expect(!(ToolVersion.isBelow("9.0", minimum: "9.0.0")))
        #expect(!(ToolVersion.isBelow("v9.0.1", minimum: "9.0.1")))
    }
}
