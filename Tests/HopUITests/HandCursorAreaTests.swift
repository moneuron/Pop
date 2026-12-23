import AppKit
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class HandCursorAreaTests {
    private static var retainedWindows: [NSWindow] = []

    private final class Pointer {
        var visible = true
        var covered = false
        var location = NSPoint(x: 40, y: 15)
        var cursor = NSCursor.arrow
    }

    @Test func testControlRebuildRepairsATextCursorResolvedLaterByAppKit() async {
        await fixture { area, _, pointer in
            area.updateTrackingAreas()
            pointer.cursor = .iBeam
            try? await Task.sleep(nanoseconds: 50_000_000)
            #expect(pointer.cursor == NSCursor.pointingHand)
        }
    }

    @Test func testHiddenControlCannotReplaceAnotherViewsCursor() {
        fixture { area, _, pointer in
            pointer.visible = false
            pointer.cursor = .iBeam
            area.recheck()
            #expect(pointer.cursor == NSCursor.iBeam)
        }
    }

    @Test func testCoveredControlCannotReplaceAnotherWindowsCursor() {
        fixture { area, _, pointer in
            pointer.covered = true
            pointer.cursor = .iBeam
            area.recheck()
            #expect(pointer.cursor == NSCursor.iBeam)
        }
    }

    @Test func testDisabledControlUsesArrowAndCanBecomeClickableWithoutPointerMovement() {
        fixture { area, _, pointer in
            area.isEnabled = false
            area.recheck()
            #expect(pointer.cursor == NSCursor.arrow)
            area.isEnabled = true
            area.refreshCursor()
            #expect(pointer.cursor == NSCursor.pointingHand)
        }
    }

    @Test func testExitDoesNotOverwriteTheCursorChosenByTheNextControl() throws {
        try fixture { area, window, pointer in
            let event = try #require(NSEvent.mouseEvent(with: .mouseMoved, location: .zero,
                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
                eventNumber: 0, clickCount: 0, pressure: 0))
            pointer.cursor = .iBeam
            area.mouseExited(with: event)
            #expect(pointer.cursor == NSCursor.iBeam)
        }
    }

    @Test func testPointerOutsideControlCannotReplaceAnotherViewsCursor() {
        fixture { area, _, pointer in
            pointer.location = NSPoint(x: 200, y: 100)
            pointer.cursor = .iBeam
            area.recheck()
            #expect(pointer.cursor == .iBeam)
        }
    }

    private func fixture(_ body: (HandCursorArea.Area, NSWindow, Pointer) async throws -> Void) async rethrows {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 40),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let pointer = Pointer()
        let area = HandCursorArea.Area(frame: NSRect(x: 0, y: 0, width: 120, height: 40))
        area.pointerState = { window in
            .init(windowVisible: pointer.visible,
                  frontWindowNumber: window.windowNumber + (pointer.covered ? 1 : 0),
                  location: pointer.location)
        }
        area.setCursor = { pointer.cursor = $0 }
        window.contentView = area
        defer { Self.retainedWindows.append(window) }
        try? await Task.sleep(nanoseconds: 50_000_000)
        try await body(area, window, pointer)
    }

    private func fixture(_ body: (HandCursorArea.Area, NSWindow, Pointer) throws -> Void) rethrows {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 40),
            styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let pointer = Pointer()
        let area = HandCursorArea.Area(frame: NSRect(x: 0, y: 0, width: 120, height: 40))
        area.pointerState = { window in
            .init(windowVisible: pointer.visible,
                  frontWindowNumber: window.windowNumber + (pointer.covered ? 1 : 0),
                  location: pointer.location)
        }
        area.setCursor = { pointer.cursor = $0 }
        window.contentView = area
        defer { Self.retainedWindows.append(window) }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        try body(area, window, pointer)
    }
}
