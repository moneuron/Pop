import AppKit
import Foundation
import Testing
@testable import Pop

/// SPEC: docs/spec.md — "Hard invariants of the panel", a click never makes Pop the active app.
@Suite(.serialized)
@MainActor
final class PanelActivationTests {
    @Test func testPanelWindowIsToldNotToActivateOnMacOS27() throws {
        guard #available(macOS 27.0, *) else { return }
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        #expect(StatusItemController.preventActivation(of: window))
        let getter = Selector(("_preventsActivation"))
        #expect(window.responds(to: getter))
        typealias Getter = @convention(c) (AnyObject, Selector) -> Bool
        #expect(unsafeBitCast(window.method(for: getter), to: Getter.self)(window, getter))
    }
}
