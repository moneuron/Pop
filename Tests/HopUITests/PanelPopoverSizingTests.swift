import AppKit
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class PanelPopoverSizingTests {
    private static var retainedFixtures: [AnyObject] = []

    @Test func testRepeatedCompactMeasurementRepairsAHeightRestoredByAppKit() {
        let popover = NSPopover()
        let compact = NSSize(width: 368, height: 400)
        #expect(PanelPopoverSizing.apply(compact, to: popover))
        popover.contentSize = NSSize(width: 368, height: 800)
        #expect(PanelPopoverSizing.apply(compact, to: popover))
        #expect(popover.contentSize == compact)
    }

    @Test func testCorrectActualHeightDoesNotResizeAgain() {
        let popover = NSPopover()
        let compact = NSSize(width: 368, height: 400)
        PanelPopoverSizing.apply(compact, to: popover)
        #expect(!(PanelPopoverSizing.apply(compact, to: popover)))
    }

    @Test func testTallContentClampAlsoFitsTheMeasuredWholePopoverInItsViewport() throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.screens.first, "A native display is required to measure popover chrome")
        let availableHeight = min(CGFloat(600), screen.visibleFrame.height - 80)
        #expect((availableHeight) > (200))
        let desired = PanelHeightLimit.clamp(NSSize(width: 368, height: 1200),
                                            screenVisibleHeight: availableHeight)
        let controller = NSViewController()
        controller.view = NSView(frame: NSRect(origin: .zero, size: desired))
        let anchorWindow = NSWindow(contentRect: NSRect(x: screen.visibleFrame.midX,
            y: screen.visibleFrame.maxY - 24, width: 40, height: 20),
            styleMask: .borderless, backing: .buffered, defer: false)
        anchorWindow.isReleasedWhenClosed = false
        let anchor = NSView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        anchorWindow.contentView = anchor
        let popover = NSPopover()
        popover.animates = false
        popover.contentViewController = controller
        defer {
            popover.close(); anchorWindow.orderOut(nil)
            Self.retainedFixtures.append(contentsOf: [controller, anchorWindow, popover])
        }
        anchorWindow.orderFront(nil)
        PanelPopoverSizing.apply(desired, to: popover)
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        let frame = try #require(controller.view.window?.frame, "The native popover must produce a window")
        #expect(popover.isShown)
        #expect((frame.height) > (0))
        #expect(abs((popover.contentSize.height) - (desired.height)) <= 0.5)
        let measuredChrome = frame.height - popover.contentSize.height
        #expect((measuredChrome) > (0))
        #expect((frame.height) <= (availableHeight), "Whole popover \(frame.height) must fit viewport \(availableHeight); content \(popover.contentSize.height), native chrome \(measuredChrome)")
    }
}
