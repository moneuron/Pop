import Foundation
import Testing
@testable import HopCore

/// The first loupe on the drawing layer sat black inside its rim for half a
/// second: the stream was still coming up, and there was nothing else to read.
@Suite(.serialized)
final class BackdropPicturesTests {

    @Test func testADisplayWithNothingTakenReadsNothing() {
        let pictures = BackdropPictures<String>()
        #expect((pictures[1]) == nil)
        #expect(!(pictures.isLive(1)))
    }

    @Test func testAStillIsReadUntilTheFirstStreamedFrameReplacesIt() {
        var pictures = BackdropPictures<String>()
        do { let _v = pictures.took(still: "still", on: 1, in: pictures.session); #expect(_v) }
        #expect(pictures[1] == "still")
        #expect(!(pictures.isLive(1)))
        pictures.streamed("live", on: 1)
        #expect(pictures[1] == "live")
        #expect(pictures.isLive(1))
    }

    @Test func testAStillThatLandsAfterTheFirstFrameIsDropped() {
        var pictures = BackdropPictures<String>()
        let session = pictures.session
        pictures.streamed("live", on: 1)
        do { let _v = !(pictures.took(still: "late", on: 1, in: session)); #expect(_v) }
        #expect(pictures[1] == "live")
    }

    @Test func testAStreamStoppedByChoiceLeavesItsLastFrameAsTheStill() {
        var pictures = BackdropPictures<String>()
        pictures.streamed("live", on: 1)
        pictures.paused(1)
        #expect(pictures[1] == "live")
        #expect(!(pictures.isLive(1)))
        do { let _v = pictures.took(still: "newer", on: 1, in: pictures.session); #expect(_v) }
        #expect(pictures[1] == "newer")
    }

    /// SPEC: docs/spec.md — a stream that DIED drops its last frame.
    @Test func testAForgottenDisplayReadsNothing() {
        var pictures = BackdropPictures<String>()
        pictures.streamed("live", on: 1)
        pictures.forget(1)
        #expect((pictures[1]) == nil)
    }

    @Test func testDisplaysKeepTheirOwnPictures() {
        var pictures = BackdropPictures<String>()
        pictures.took(still: "one", on: 1, in: pictures.session)
        pictures.streamed("two", on: 2)
        #expect(pictures[1] == "one")
        #expect(pictures[2] == "two")
        pictures.forget(2)
        #expect(pictures[1] == "one")
    }

    @Test func testAStillTakenBeforeTheLayerClosedIsNeverReadAfter() {
        var pictures = BackdropPictures<String>()
        let before = pictures.session
        pictures.forgetAll()
        do { let _v = !(pictures.took(still: "stale", on: 1, in: before)); #expect(_v) }
        #expect((pictures[1]) == nil)
    }
}
