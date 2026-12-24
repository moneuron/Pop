import Foundation
import Testing
@testable import PopCore

@Suite(.serialized)
final class PanelRedrawTests {
    private let panel = "panel"
    private let settings = "settings"

    @Test func testNothingOnScreenTakesNoTicks() {
        var redraw = PanelRedraw()
        do { let _v = !(redraw.ticks()); #expect(_v) }
        do { let _v = !(redraw.ticks()); #expect(_v) }
    }

    @Test func testAVisibleSurfaceTakesEveryTick() {
        var redraw = PanelRedraw()
        _ = redraw.setVisible(true, surface: panel)
        do { let _v = redraw.ticks(); #expect(_v) }
        do { let _v = redraw.ticks(); #expect(_v) }
    }

    @Test func testAppearingOwesOneRedrawForTheTicksItMissed() {
        var redraw = PanelRedraw()
        _ = redraw.ticks()
        do { let _v = redraw.setVisible(true, surface: panel); #expect(_v) }
    }

    @Test func testAppearingWithNothingMissedOwesNothing() {
        var redraw = PanelRedraw()
        do { let _v = !(redraw.setVisible(true, surface: panel)); #expect(_v) }
    }

    @Test func testTheSameSurfaceReportingTwiceOwesNothingTheSecondTime() {
        var redraw = PanelRedraw()
        _ = redraw.ticks()
        do { let _v = redraw.setVisible(true, surface: panel); #expect(_v) }
        do { let _v = !(redraw.setVisible(true, surface: panel)); #expect(_v) }
    }

    @Test func testTheSameSurfaceLeavingTwiceDoesNotUncoverTheOther() {
        var redraw = PanelRedraw()
        _ = redraw.setVisible(true, surface: panel)
        _ = redraw.setVisible(true, surface: settings)
        _ = redraw.setVisible(false, surface: panel)
        _ = redraw.setVisible(false, surface: panel)
        do { let _v = redraw.ticks(); #expect(_v, "the settings window is still on screen") }
    }

    @Test func testTicksGoOnWhileAnySurfaceRemains() {
        var redraw = PanelRedraw()
        _ = redraw.setVisible(true, surface: panel)
        _ = redraw.setVisible(true, surface: settings)
        _ = redraw.setVisible(false, surface: panel)
        do { let _v = redraw.ticks(); #expect(_v) }
        _ = redraw.setVisible(false, surface: settings)
        do { let _v = !(redraw.ticks()); #expect(_v) }
    }

    @Test func testTheSecondSurfaceToAppearOwesNothing() {
        var redraw = PanelRedraw()
        _ = redraw.ticks()
        do { let _v = redraw.setVisible(true, surface: panel); #expect(_v) }
        do { let _v = !(redraw.setVisible(true, surface: settings)); #expect(_v) }
    }

    @Test func testTicksTakenWhileVisibleAreNotOwedOnTheNextAppearance() {
        var redraw = PanelRedraw()
        _ = redraw.setVisible(true, surface: panel)
        _ = redraw.ticks()
        _ = redraw.setVisible(false, surface: panel)
        do { let _v = !(redraw.setVisible(true, surface: panel)); #expect(_v) }
    }

    @Test func testGoingAwayNeverOwesARedraw() {
        var redraw = PanelRedraw()
        _ = redraw.ticks()
        do { let _v = !(redraw.setVisible(false, surface: panel)); #expect(_v) }
    }
}
