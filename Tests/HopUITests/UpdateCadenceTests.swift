import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class UpdateCadenceTests {
    @Test func testTheSiteIsAskedForANewReleaseEveryHour() {
        #expect(UpdateChecker.checkInterval == 60 * 60)
    }

    @Test func testAFoundReleaseRetriesItsInstallEveryMinute() {
        #expect(UpdateChecker.installRetryInterval == 60)
    }
}
