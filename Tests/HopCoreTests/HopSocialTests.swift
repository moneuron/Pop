import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class HopSocialTests {
    @Test func testEveryLanguageButRussianShowsInstagramAndX() {
        #expect(HopSocial.links(forLanguage: "en").map(\.label) == ["Instagram", "X"])
        #expect(HopSocial.links(forLanguage: "de").map(\.url) == ["https://www.instagram.com/hop.tools/", "https://x.com/hoptools"])
        #expect(HopSocial.links(forLanguage: "ru") == [])
    }
}
