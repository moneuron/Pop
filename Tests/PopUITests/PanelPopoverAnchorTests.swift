import AppKit
import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
@MainActor
final class PanelPopoverAnchorTests {
    private static var retainedFixtures: [AnyObject] = []

    @Test func testMixerWidthChangesKeepTheOpenPopoverFixedAndReopenUsesTheNewPosition() throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.screens.first)
        let openingRect = NSRect(x: screen.visibleFrame.midX, y: screen.visibleFrame.maxY,
                                 width: 22, height: 17)
        let statusWindow = NSWindow(contentRect: openingRect, styleMask: .borderless,
                                    backing: .buffered, defer: false)
        statusWindow.isReleasedWhenClosed = false
        let content = NSViewController()
        content.view = NSView(frame: NSRect(x: 0, y: 0, width: 368, height: 240))
        let popover = NSPopover()
        popover.animates = false
        popover.behavior = .transient
        popover.contentViewController = content
        popover.contentSize = content.view.frame.size
        var anchor = PanelPopoverAnchor(screenRect: statusWindow.frame)
        defer {
            popover.close(); anchor.close(); statusWindow.orderOut(nil)
            Self.retainedFixtures.append(contentsOf: [statusWindow, content, popover])
        }
        anchor.show(popover)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        let openingFrame = try #require(content.view.window?.frame)
        #expect(popover.isShown)
        for width: CGFloat in [30, 41, 33, 22, 41] {
            statusWindow.setFrame(NSRect(x: openingRect.minX - width + 22,
                y: openingRect.minY, width: width, height: 17), display: false)
            anchor.realign(popover)
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
            let frame = try #require(content.view.window?.frame)
            #expect(abs((frame.minX) - (openingFrame.minX)) <= 0.5)
            #expect(abs((frame.maxY) - (openingFrame.maxY)) <= 0.5)
        }
        popover.close(); anchor.close()
        let nextRect = openingRect.offsetBy(dx: -100, dy: 0)
        anchor = PanelPopoverAnchor(screenRect: nextRect)
        anchor.show(popover)
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        let reopenedFrame = try #require(content.view.window?.frame)
        #expect(abs((reopenedFrame.minX) - (openingFrame.minX - 100)) <= 0.5)
        #expect(abs((reopenedFrame.maxY) - (openingFrame.maxY)) <= 0.5)
    }

    @Test func testStatusControllerKeepsPanelFixedWhileIndicatorsChange() async throws {
        let snapshot = Snapshot.active
        Snapshot.active = true
        let defaults = UserDefaults.standard
        let keys = [SettingsKey.menuBarIconOnly, SettingsKey.panelTabs]
        let saved = keys.map { defaults.object(forKey: $0) }
        defer {
            Snapshot.active = snapshot
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.set(false, forKey: SettingsKey.menuBarIconOnly)
        defaults.removeObject(forKey: SettingsKey.panelTabs)
        let model = AppModel(preview: true)
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let controller = StatusItemController(model: model, statusItem: item)
        let existing = Set(NSApp.windows.map(\.windowNumber))
        controller.togglePanel()
        try? await Task.sleep(nanoseconds: 150_000_000)
        let panel = try #require(NSApp.windows.first {
            !existing.contains($0.windowNumber) && $0.isVisible && $0.frame.height > 80
        })
        defer {
            controller.togglePanel()
            try? await Task.sleep(nanoseconds: 50_000_000)
            NSStatusBar.system.removeStatusItem(item)
            Self.retainedFixtures.append(controller)
        }
        let openingFrame = panel.frame
        for iconOnly in [true, false, true, false] {
            defaults.set(iconOnly, forKey: SettingsKey.menuBarIconOnly)
            controller.refreshButton()
            try? await Task.sleep(nanoseconds: 50_000_000)
            #expect(panel.isVisible)
            #expect(abs((panel.frame.minX) - (openingFrame.minX)) <= 0.5)
            #expect(abs((panel.frame.maxY) - (openingFrame.maxY)) <= 0.5)
        }
    }
}
