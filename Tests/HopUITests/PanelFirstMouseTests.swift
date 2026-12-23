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

    @Test func testCustomHostingViewStillTracksPanelHeight() {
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
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        controller.view.layoutSubtreeIfNeeded()
        #expect((controller.view.fittingSize.height) < (tall - 50))
        #expect((controller.preferredContentSize.height) < (tallPreferred - 50))
        Self.retainedFixtures.append(contentsOf: [content as AnyObject, controller, window])
    }

    @Test func testExplicitPopoverSizeSurvivesHostingLayout() {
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
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        NSApp.deactivate()

        content.tall = false
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        popover.contentSize = NSSize(width: 368, height: 200)
        controller.view.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        #expect(abs((popover.contentSize.height) - (200)) <= 1)
        #expect((controller.view.window?.frame.height ?? 0) < (250))
        popover.close()
        anchorWindow.orderOut(nil)
        Self.retainedFixtures.append(contentsOf: [content as AnyObject, controller, anchorWindow, popover])
    }

    @Test func testTabOverlayUsesWindowCoordinatesWithoutAddingContentInsetAgain() {
        let windowFrame = NSRect(x: 833, y: 82, width: 394, height: 849)
        let measuredTabRect = CGRect(x: 27, y: 32, width: 234, height: 32)
        let overlayFrame = StatusItemController.tabPanelFrame(
            in: windowFrame, for: measuredTabRect)

        #expect(overlayFrame == NSRect(x: 860, y: 867, width: 234, height: 32))
    }

    @Test func testWithdrawnMediaIsRemovedFromSavedLayoutWithoutResettingOtherModules() throws {
        let defaults = UserDefaults.standard
        let keys = [SettingsKey.panelTabs, SettingsKey.moduleVisibilityMigrated,
                    SettingsKey.canonicalLayoutSeeded, SettingsKey.optInModulesSeeded170]
        let saved = Dictionary(uniqueKeysWithValues: keys.map { ($0, defaults.object(forKey: $0)) })
        defer {
            for (key, value) in saved {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        for key in keys.dropFirst() { defaults.set(true, forKey: key) }
        let first = PanelTab(icon: "house", moduleKeys: ["convert", "media", "timer"])
        let second = PanelTab(icon: "tray", moduleKeys: ["archive", "uninstall"])
        for legacyInactive in [false, true] {
            var original = PanelTabsModel(tabs: [first, second], hidden: ["media", "uninstall"])
            if legacyInactive {
                original.tabs[0].moduleKeys.removeAll { $0 == "media" }
                original.inactive = ["media"]
                original.hidden.remove("media")
            }
            defaults.set(original.encoded(), forKey: SettingsKey.panelTabs)
            #expect(!(PanelView.storedModuleOrder().contains("media")))
            let result = try #require(PanelTabsModel.decode(
                defaults.string(forKey: SettingsKey.panelTabs) ?? ""))
            #expect(result.tabs.map(\.id) == original.tabs.map(\.id))
            #expect(result.tabs[0].moduleKeys == ["convert", "timer"])
            #expect(result.tabs[1].moduleKeys == second.moduleKeys)
            #expect(result.hidden == ["uninstall"])
            #expect(!(result.inactive.contains("media")))
            let savedRaw = defaults.string(forKey: SettingsKey.panelTabs)
            _ = PanelView.storedModuleOrder()
            #expect(defaults.string(forKey: SettingsKey.panelTabs) == savedRaw)
        }
    }

    @Test func testPanelPrefersShorterHeightAfterSwitchingFromLongSpace() async throws {
        let defaults = UserDefaults.standard
        let keys = [SettingsKey.panelTabs, "activeSpaceID", "debugPanelFrameLog",
                    SettingsKey.trackerTabSeeded, SettingsKey.todosSeeded,
                    SettingsKey.moduleVisibilityMigrated, SettingsKey.canonicalLayoutSeeded,
                    SettingsKey.optInModulesSeeded, SettingsKey.optInModulesSeeded170]
        let saved = Dictionary(uniqueKeysWithValues: keys.map { ($0, defaults.object(forKey: $0)) })
        defer {
            for (key, value) in saved {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        for key in keys.dropFirst(2) { defaults.set(true, forKey: key) }
        let tallTab = PanelTab(icon: "house", moduleKeys: [
            "awake", "vpn", "keyboard", "todos",
        ])
        let shortTab = PanelTab(icon: "tray", moduleKeys: ["torrent"])
        defaults.set(PanelTabsModel(tabs: [tallTab, shortTab]).encoded(),
                     forKey: SettingsKey.panelTabs)
        defaults.set(tallTab.id.uuidString, forKey: "activeSpaceID")

        let model = AppModel(preview: true)
        var measuredSizes: [CGSize] = []
        let controller = IntegralSizeHostingController(rootView: AnyView(
            PanelView(initial: .firstSpace).environmentObject(model)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        ))
        controller.enableExplicitPopoverSizing()
        controller.enableFirstMouse()
        let window = NSWindow(contentRect: NSRect(x: 600, y: 500, width: 368, height: 50),
                              styleMask: [.titled], backing: .buffered, defer: false)
        let anchor = NSView(frame: NSRect(x: 0, y: 0, width: 368, height: 50))
        window.contentView = anchor
        window.orderFront(nil)
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        popover.contentViewController = controller
        model.panelContentSizeChanged = { [weak popover] size in
            measuredSizes.append(size)
            DispatchQueue.main.async { popover?.contentSize = size }
        }
        controller.view.layoutSubtreeIfNeeded()
        popover.contentSize = controller.view.fittingSize
        popover.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
        try? await Task.sleep(nanoseconds: 200_000_000)
        // A runner without a window server never lays SwiftUI out inside the
        // popover: every measurement reads zero and there is nothing to test.
        if controller.view.frame.height < 1 { return }
        let tallHeight = popover.contentSize.height
        let tallWindowHeight = controller.view.window?.frame.height ?? 0
        NSApp.deactivate()
        measuredSizes.removeAll()

        model.isPanelOpen = { true }
        var immediateHeight: CGFloat?
        model.panelContentSizeWillChange = { [weak popover] size in
            // a space measured before is resized from its cached height at once,
            // and then no later measurement differs: either report counts
            measuredSizes.append(size)
            popover?.contentSize = size
            immediateHeight = popover?.contentSize.height
        }

        model.openTab = .spaceContaining("torrent")
        let resizeDeadline = Date().addingTimeInterval(4)
        while (popover.contentSize.height <= 1 || popover.contentSize.height >= tallHeight - 100
               || immediateHeight.map { abs(popover.contentSize.height - $0) <= 2 } ?? true)
            && Date() < resizeDeadline {
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
        controller.view.layoutSubtreeIfNeeded()
        let shortHeight = popover.contentSize.height
        #expect((abs(shortHeight - (immediateHeight ?? shortHeight))) > (2), "the first visit must replace its provisional resize with a content measurement")
        print("PANEL TEST tall=\(tallHeight) short=\(shortHeight) shown=\(popover.isShown) "
              + "window=\(controller.view.window?.frame.height ?? -1) view=\(controller.view.frame.height) "
              + "reported=\(measuredSizes.map(\.height)) immediate=\(immediateHeight ?? -1)")
        if shortHeight < 1 && measuredSizes.allSatisfy({ $0.height < 1 }) { return }
        #expect((shortHeight) < (tallHeight - 100), "panel should not leave an empty background below a shorter tab")
        #expect((measuredSizes.last?.height ?? .infinity) < (tallHeight - 100), "the panel must report its measured height instead of the stale host fitting size")
        #expect(abs((measuredSizes.last?.height ?? 0) - (shortHeight)) <= 2, "the reported height must match the panel's visible content height")
        model.openTab = .spaceContaining("awake")
        try? await Task.sleep(nanoseconds: 200_000_000)
        immediateHeight = nil
        model.openTab = .spaceContaining("torrent")
        try? await Task.sleep(nanoseconds: 20_000_000)
        #expect(abs((immediateHeight ?? 0) - (shortHeight)) <= 2, "a previously measured tab must resize in its click handler")
        #expect((controller.view.window?.frame.height ?? 0) < (tallWindowHeight - 100), "the visible popover window must shrink even while Hop is inactive")
        popover.close()
        window.orderOut(nil)
        Self.retainedFixtures.append(contentsOf: [model as AnyObject, controller, window, popover])
    }
}
