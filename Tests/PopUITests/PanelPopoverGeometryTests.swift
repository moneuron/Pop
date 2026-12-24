import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
final class PanelPopoverGeometryTests {
    private let visible = CGRect(x: 1440, y: 90, width: 1512, height: 860)

    @Test func testGrowthAfterAddingVPNKeepsTheOriginalTopEdge() {
        let previous = CGRect(x: 2300, y: 480, width: 394, height: 460)
        let displaced = CGRect(x: 2300, y: 590, width: 394, height: 560)
        let result = PanelPopoverGeometry.anchoredFrame(
            displaced, top: previous.maxY, visibleFrame: visible)
        #expect(result.maxY == previous.maxY)
        #expect(visible.contains(result))
    }

    @Test func testRemovingModulesShrinksDownFromTheSameTopWithoutCumulativeDrift() {
        var frame = CGRect(x: 2300, y: 380, width: 394, height: 560)
        let top = frame.maxY
        for height: CGFloat in [460, 560, 460, 560, 460] {
            frame.size.height = height
            frame = PanelPopoverGeometry.anchoredFrame(frame, top: top, visibleFrame: visible)
            #expect(frame.maxY == top)
        }
    }

    @Test func testScreenChangeClampsTheTopToTheCurrentVisibleScreen() {
        let frame = CGRect(x: 2300, y: 700, width: 394, height: 460)
        let result = PanelPopoverGeometry.anchoredFrame(frame, top: 1160, visibleFrame: visible)
        #expect(result.maxY == visible.maxY)
        #expect(visible.contains(result))
    }

    @Test func testOversizedFrameKeepsItsTopAccessibleAfterMovingToAShorterScreen() {
        let frame = CGRect(x: 2300, y: 300, width: 394, height: 1200)
        let result = PanelPopoverGeometry.anchoredFrame(frame, top: frame.maxY,
                                                       visibleFrame: visible)
        #expect(result.maxY == visible.maxY)
        #expect(result.size == frame.size)
    }

    @Test func testNormallyAnchoredFrameNeedsNoCorrection() {
        let frame = CGRect(x: 2300, y: 480, width: 394, height: 460)
        #expect(PanelPopoverGeometry.anchoredFrame(frame, top: frame.maxY,
                                                        visibleFrame: visible) == frame)
    }
}
