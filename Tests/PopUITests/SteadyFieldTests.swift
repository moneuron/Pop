import AppKit
import SwiftUI
import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
@MainActor
final class SteadyFieldTests {
    // WORKAROUND: XCTest crashes while releasing this AppKit fixture on macOS 27.
    private static var retainedFixtures: [AnyObject] = []

    @Test func testDurationPlaceholderAndValueKeepTheirRenderedRightEdgeInBothThemes() throws {
        for dark in [false, true] {
            let draft = Draft()
            let host = NSHostingView(rootView: Editor(draft: draft, duration: true)
                .frame(width: 74, height: 18)
                .background(dark ? Color.black : Color.white))
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 74, height: 18),
                                  styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = host
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.orderFrontRegardless()
            Self.retainedFixtures.append(contentsOf: [draft as AnyObject, host, window])
            defer { window.orderOut(nil) }
            pump()

            func renderedRightEdge(_ name: String) throws -> Int {
                host.layoutSubtreeIfNeeded()
                let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                host.cacheDisplay(in: host.bounds, to: image)
                if let directory = ProcessInfo.processInfo.environment["POP_ISSUE_PROBE_ARTIFACT_DIR"] {
                    try #require(image.representation(using: .png, properties: [:]))
                        .write(to: URL(fileURLWithPath: directory).appendingPathComponent(name + ".png"))
                }
                var right: Int?
                for y in 0..<image.pixelsHigh {
                    for x in 0..<image.pixelsWide {
                        guard let colour = image.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                        let background: CGFloat = dark ? 0.0 : 1.0
                        let difference = abs(colour.redComponent - background)
                            + abs(colour.greenComponent - background) + abs(colour.blueComponent - background)
                        if difference > 0.3 { right = max(right ?? x, x) }
                    }
                }
                return try #require(right, "The field must render visible glyphs")
            }
            let theme = dark ? "dark" : "light"
            let placeholder = try renderedRightEdge("placeholder-\(theme)")
            draft.text = "0:00:00"
            pump()
            let value = try renderedRightEdge("value-\(theme)")
            #expect((abs(placeholder - value)) <= (1), "Placeholder and value must share the right edge")
        }
    }

    private final class Draft: ObservableObject {
        @Published var text = ""
        @Published var focused = false
        @Published var committed = ""
    }

    private struct Editor: View {
        @ObservedObject var draft: Draft
        var exitsOnPointerLeave = false
        var duration = false

        var body: some View {
            SteadyField(text: $draft.text, placeholder: duration ? "0:00:00" : "",
                        alignment: duration ? .right : .natural, focus: $draft.focused,
                        onEndEditing: { draft.committed = draft.text },
                        onOutsideInteraction: exitsOnPointerLeave ? { draft.focused = false } : nil)
        }
    }

    @Test func testOpeningFieldAllowsActivationAndHandlesKeyEvents() async throws {
        _ = NSApplication.shared
        let draft = Draft()
        let host = NSHostingView(rootView: Editor(draft: draft))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        _ = StatusItemController.preventActivation(of: window)
        window.orderFrontRegardless()
        Self.retainedFixtures.append(contentsOf: [draft as AnyObject, host, window])
        defer { window.orderOut(nil) }
        await pumpAsync()

        draft.focused = true
        await pumpAsync()
        let field = try #require(descendants(of: host).compactMap { $0 as? NSTextField }.first)
        #expect((field.currentEditor()) != nil)
        let getter = Selector(("_preventsActivation"))
        if #available(macOS 27.0, *) {
            typealias Getter = @convention(c) (AnyObject, Selector) -> Bool
            #expect(window.responds(to: getter))
            #expect(!(unsafeBitCast(window.method(for: getter), to: Getter.self)(window, getter)), "Opening a field must release the nonactivating window tag")
        }
        let editor = try #require(field.currentEditor() as? NSTextView)
        for letter in "Draft" {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil,
                characters: String(letter), charactersIgnoringModifiers: String(letter),
                isARepeat: false, keyCode: 0))
            editor.keyDown(with: event)
            await pumpAsync()
        }
        #expect(draft.text == "Draft")
    }

    @Test func testTypingKeepsProjectNameFieldFocused() async {
        let draft = Draft()
        let host = NSHostingView(rootView: Editor(draft: draft))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        Self.retainedFixtures.append(contentsOf: [draft as AnyObject, host, window])
        host.layoutSubtreeIfNeeded()

        draft.focused = true
        await pumpAsync()
        guard let field = descendants(of: host).compactMap({ $0 as? NSTextField }).first else {
            Issue.record("SteadyField did not create a text field")
            return
        }
        #expect((field.currentEditor()) != nil)

        for letter in "Project" {
            field.currentEditor()?.insertText(String(letter))
            await pumpAsync()
            #expect((field.currentEditor()) != nil, "Focus fell after typing \(letter)")
        }
        #expect(draft.text == "Project")

        draft.focused = false
        host.layoutSubtreeIfNeeded()
        draft.focused = true
        host.layoutSubtreeIfNeeded()
        await pumpAsync()
        #expect((field.currentEditor()) != nil, "An obsolete focus request removed the caret")
    }

    @Test func testPointerExitFieldSharesFocusAndFinishesItsLastEdit() async throws {
        _ = NSApplication.shared
        let draft = Draft()
        let host = NSHostingView(rootView: Editor(draft: draft, exitsOnPointerLeave: true))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 40),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        defer { window.orderOut(nil) }
        Self.retainedFixtures.append(contentsOf: [draft as AnyObject, host, window])
        await pumpAsync()
        let field = try #require(descendants(of: host).compactMap { $0 as? NSTextField }.first)
        window.makeFirstResponder(field)
        #expect(draft.focused)
        field.currentEditor()?.insertText("75")
        let event = try #require(NSEvent.enterExitEvent(
            with: .mouseExited, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0,
            trackingNumber: 0, userData: nil))
        field.mouseExited(with: event)
        await pumpAsync()
        #expect(!(draft.focused))
        #expect((field.currentEditor()) == nil)
        #expect(draft.committed == "75")
    }

    private func pumpAsync() async {
        for _ in 0..<4 {
            try? await Task.sleep(nanoseconds: 15_000_000)
        }
    }

    private func pump() {
        for _ in 0..<4 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }

    private func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap { descendants(of: $0) }
    }
}
