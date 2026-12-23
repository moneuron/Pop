import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class FeatureOfferTests {
    @Test func testAModuleAlreadyInThePanelIsNotOffered() {
        #expect(FeatureOffer.remaining(["vpn", "apps"], active: ["vpn"]) == ["apps"])
    }

    /// The whole point: a card that offers what is already on reads as if the
    /// app had forgotten the user.
    @Test func testNothingLeftMeansNoCard() {
        #expect(!(FeatureOffer.worthShowing(["vpn", "apps"], active: ["vpn", "apps"])))
        #expect(FeatureOffer.worthShowing(["vpn", "apps"], active: ["vpn"]))
    }

    @Test func testAnEmptyPanelIsOfferedEverything() {
        #expect(FeatureOffer.remaining(["vpn", "apps"], active: []) == ["vpn", "apps"])
        #expect(FeatureOffer.worthShowing(["uninstall"], active: []))
    }

    @Test func testTheOrderOfTheCardIsKept() {
        #expect(FeatureOffer.remaining(["a", "b", "c"], active: ["b"]) == ["a", "c"])
    }
}
