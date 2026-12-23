import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class ProductLinkTests {
    @Test func testEnglishIsTheBareDomain() {
        #expect(ProductLink.page(for: "en") == "https://hop.tools/")
    }

    /// Every language the app speaks has a page of its own on the site, the
    /// fifteen the old footer sent to English included.
    @Test func testEveryOtherLanguageHasItsOwnPage() {
        for code in ["ru", "de", "es", "pt", "fr", "it", "zh", "ja", "nl", "ko", "th",
                     "vi", "hi", "id", "tr", "pl", "sr", "ar", "he", "fa", "ur"] {
            #expect((ProductLink.page(for: code)) == ("https://hop.tools/\(code)/"), Comment(rawValue: code))
        }
    }

    /// A code the site does not publish falls back to the English page rather
    /// than to a link that answers 404.
    @Test func testAnUnknownCodeFallsBackToEnglish() {
        #expect(ProductLink.page(for: "xx") == "https://hop.tools/")
        #expect(ProductLink.page(for: "") == "https://hop.tools/")
    }

    @Test func testTheRepositoryLink() {
        #expect(ProductLink.repository == "https://github.com/antonyshakirov/hop")
    }
}
