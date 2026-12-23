import AppKit
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class PanelDismissalTests {
    private let panel = NSRect(x: 100, y: 100, width: 360, height: 500)

    @Test func testStatusButtonMouseDownLeavesThePanelForItsMouseUpToggle() {
        #expect(!(StatusItemController.shouldClosePopover(
            pointer: NSPoint(x: 180, y: 625), panelFrame: panel, explicit: false,
            statusButtonFrame: NSRect(x: 160, y: 610, width: 40, height: 24))))
    }

    @Test func testExplicitIconToggleCanCloseAboveThePanel() {
        #expect(StatusItemController.shouldClosePopover(
            pointer: NSPoint(x: 180, y: 625), panelFrame: panel, explicit: true,
            statusButtonFrame: NSRect(x: 160, y: 610, width: 40, height: 24)))
    }

    @Test func testTabClickInsidePanelCannotDismissIt() {
        #expect(!(StatusItemController.shouldClosePopover(
            pointer: NSPoint(x: 180, y: 570), panelFrame: panel, explicit: false)))
    }

    @Test func testClickOutsideStillDismissesPanel() {
        #expect(StatusItemController.shouldClosePopover(
            pointer: NSPoint(x: 90, y: 570), panelFrame: panel, explicit: false))
    }

    @Test func testExplicitCloseWorksEvenWithPointerInside() {
        #expect(StatusItemController.shouldClosePopover(
            pointer: NSPoint(x: 180, y: 570), panelFrame: panel, explicit: true))
    }

    @Test func testEscapeCanCloseWhilePointerIsInside() {
        #expect(StatusItemController.shouldClosePopover(
            pointer: NSPoint(x: 180, y: 570), panelFrame: panel,
            explicit: false, keyboardEvent: true))
    }
}
