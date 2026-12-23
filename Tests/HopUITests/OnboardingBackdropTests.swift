import SwiftUI
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
final class OnboardingBackdropTests {
    @Test func testStopsOnlyWhenTheWindowIsInactive() {
        #expect(OnboardingBackdrop.isPaused(.inactive))
        #expect(!(OnboardingBackdrop.isPaused(.key)))
        #expect(!(OnboardingBackdrop.isPaused(.active)))
    }
}
