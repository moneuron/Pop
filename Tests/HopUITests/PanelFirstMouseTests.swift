import AppKit
import SwiftUI
import Foundation
import Testing
import HopCore
@testable import Hop

@Suite(.serialized)
@MainActor
final class PanelFirstMouseTests {
    private static var retainedFixtures: [AnyObject] = []

    private final class Content: ObservableObject {
        @Published var tall = false
    }

    private struct ResizingContent: View {
        @ObservedObject var content: Content

        var body: some View {
            Rectangle().frame(width: 120, height: content.tall ? 100 : 20)
        }
    }

    private struct PopoverResizingContent: View {
        @ObservedObject var content: Content

        var body: some View {
            Rectangle().frame(width: 368, height: content.tall ? 700 : 200)
        }
    }

    @Test func testGestureRowAcceptsFirstClickInInactivePanel() {
        _ = NSApplication.shared
        let controller = IntegralSizeHostingController(rootView: AnyView(
            Text("Open task")
                .frame(width: 120, height: 40)
                .contentShape(Rectangle())
                .onTapGesture {}
        ))
        controller.enableFirstMouse()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentViewController = controller
        controller.view.layoutSubtreeIfNeeded()
        let event = NSEvent.mouseEvent(with: .leftMouseDown,
                                      location: NSPoint(x: 60, y: 20),
                                      modifierFlags: [], timestamp: 0,
                                      windowNumber: window.windowNumber, context: nil,
                                      eventNumber: 1, clickCount: 1, pressure: 1)!
        #expect(controller.view.acceptsFirstMouse(for: event))
        Self.retainedFixtures.append(contentsOf: [controller, window, event])
    }

    @Test func testCustomHostingViewStillTracksPanelHeight() async {
        let content = Content()
        content.tall = true
        let controller = IntegralSizeHostingController(rootView: AnyView(
            ResizingContent(content: content)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        ))
        controller.sizingOptions = .preferredContentSize
        controller.enableFirstMouse()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 100),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentViewController = controller
        controller.view.layoutSubtreeIfNeeded()
        let tall = controller.view.fittingSize.height
        let tallPreferred = controller.preferredContentSize.height
        content.tall = false
        try? await Task.sleep(nanoseconds: 100_000_000)
        controller.view.layoutSubtreeIfNeeded()
        #expect((controller.view.fittingSize.height) < (tall - 50))
        #expect((controller.preferredContentSize.height) < (tallPreferred - 50))
        Self.retainedFixtures.append(contentsOf: [content as AnyObject, controller, window])
    }

    @Test func testExplicitPopoverSizeSurvivesHostingLayout() async {
        let content = Content()
        content.tall = true
        let controller = IntegralSizeHostingController(rootView: AnyView(
            PopoverResizingContent(content: content)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        ))
        controller.enableExplicitPopoverSizing()
        controller.enableFirstMouse()
        let anchorWindow = NSWindow(contentRect: NSRect(x: 600, y: 500, width: 368, height: 50),
                                    styleMask: [.titled], backing: .buffered, defer: false)
        let anchor = NSView(frame: NSRect(x: 0, y: 0, width: 368, height: 50))
        anchorWindow.contentView = anchor
        anchorWindow.orderFront(nil)
        let popover = NSPopover()
        popover.animates = false
        popover.contentViewController = controller
        popover.contentSize = NSSize(width: 368, height: 700)
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        try? await Task.sleep(nanoseconds: 100_000_000)
        NSApp.deactivate()

        content.tall = false
        try? await Task.sleep(nanoseconds: 100_000_000)
        popover.contentSize = NSSize(width: 368, height: 200)
        controller.view.layoutSubtreeIfNeeded()
        try? await Task.sleep(nanoseconds: 100_000_000)
        #expect(abs((popover.contentSize.height) - (200)) <= 1)
        #expect((controller.view.window?.frame.height ?? 0) < (250))
        popover.close()
        anchorWindow.orderOut(nil)
        Self.retainedFixtures.append(contentsOf: [content as AnyObject, controller, anchorWindow, popover])
    }
}
