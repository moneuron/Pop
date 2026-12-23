import AppKit
import HopCore
import SwiftUI
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class NumericFieldTests {
    private static var retainedFixtures: [AnyObject] = []
    private var windows: [NSWindow] = []

    deinit {
        let toClose = windows
        windows.removeAll()
        if !toClose.isEmpty {
            DispatchQueue.main.async {
                for window in toClose { window.orderOut(nil) }
            }
        }
    }

    private final class Values: ObservableObject {
        @Published var stored = 100
        @Published var visible = 3
        @Published var rate = 1234
        @Published var slider = 20
        @Published var unit: RateUnit = .kb
    }

    private struct Fields: View {
        @ObservedObject var values: Values

        var body: some View {
            VStack {
                NumericField(value: $values.stored, range: 5...300)
                NumericField(value: $values.visible, range: 1...10)
                RateLimitField(kb: $values.rate, unit: values.unit)
                MiniSlider(value: $values.slider, range: 10...100)
            }
        }
    }

    @Test func testTenVisibleRowsSurviveMovingToTheStorageField() throws {
        let (values, window, fields) = try fixture()
        let visible = try #require(fields.first { $0.stringValue == "3" })
        let storage = try #require(fields.first { $0.stringValue == "100" })
        window.makeFirstResponder(visible)
        let editor = try #require(visible.currentEditor())
        editor.selectAll(nil)
        editor.insertText("10")
        pump()
        window.makeFirstResponder(storage)
        pump()
        #expect(values.visible == 10)
        #expect(visible.stringValue == "10")
        #expect(values.stored == 100)
    }

    @Test func testImmediateFocusTransferStillCommitsTheTypedNumber() throws {
        let (values, window, fields) = try fixture()
        let storage = try #require(fields.first { $0.stringValue == "100" })
        let visible = try #require(fields.first { $0.stringValue == "3" })
        window.makeFirstResponder(storage)
        let editor = try #require(storage.currentEditor())
        editor.selectAll(nil)
        editor.insertText("2")
        window.makeFirstResponder(visible)
        pump()
        #expect(values.stored == 5)
        #expect(storage.stringValue == "5")
        #expect((visible.currentEditor()) != nil, "An old field reclaimed the caret")
    }

    @Test func testRapidReturnDoesNotLetAnOldBlurClearTheCaret() throws {
        let (_, window, fields) = try fixture()
        let storage = try #require(fields.first { $0.stringValue == "100" })
        let visible = try #require(fields.first { $0.stringValue == "3" })
        window.makeFirstResponder(visible)
        visible.currentEditor()?.insertText("9")
        pump()
        window.makeFirstResponder(storage)
        storage.currentEditor()?.insertText("8")
        window.makeFirstResponder(visible)
        pump()
        #expect((visible.currentEditor()) != nil)
    }

    @Test func testRateLimitSurvivesImmediateFocusTransfer() throws {
        let (values, window, fields) = try fixture()
        let rate = try #require(fields.first { $0.stringValue == "1234" })
        let visible = try #require(fields.first { $0.stringValue == "3" })
        window.makeFirstResponder(rate)
        rate.currentEditor()?.selectAll(nil)
        rate.currentEditor()?.insertText("500")
        window.makeFirstResponder(visible)
        pump()
        #expect(values.rate == 500)
        #expect(rate.stringValue == "500")
        #expect((visible.currentEditor()) != nil)
    }

    @Test func testSliderNumberClampsBeforeMovingToAnotherField() throws {
        let (values, window, fields) = try fixture()
        let slider = try #require(fields.first { $0.stringValue == "20" })
        let visible = try #require(fields.first { $0.stringValue == "3" })
        window.makeFirstResponder(slider)
        slider.currentEditor()?.selectAll(nil)
        slider.currentEditor()?.insertText("1")
        window.makeFirstResponder(visible)
        pump()
        #expect(values.slider == 10)
        #expect(slider.stringValue == "10")
        #expect((visible.currentEditor()) != nil)
    }

    @Test func testUnitChangesOnlyReformatTheStoredRate() throws {
        let (values, window, fields) = try fixture()
        let rate = try #require(fields.first { $0.stringValue == "1234" })
        let visible = try #require(fields.first { $0.stringValue == "3" })
        window.makeFirstResponder(rate)
        values.unit = .mb
        pump()
        window.makeFirstResponder(visible)
        pump()
        #expect(values.rate == 1234)
        #expect(rate.stringValue == "1.2")
    }

    @Test func testFocusingAnUntouchedLegacyValueDoesNotRewriteIt() throws {
        let (values, window, fields) = try fixture()
        let storage = try #require(fields.first { $0.stringValue == "100" })
        let visible = try #require(fields.first { $0.stringValue == "3" })
        values.stored = 0
        pump()
        window.makeFirstResponder(storage)
        window.makeFirstResponder(visible)
        pump()
        #expect(values.stored == 0)
    }

    private func fixture() throws -> (Values, NSWindow, [NSTextField]) {
        _ = NSApplication.shared
        let values = Values()
        let host = NSHostingView(rootView: Fields(values: values))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 160),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        Self.retainedFixtures.append(contentsOf: [values as AnyObject, host, window])
        windows.append(window)
        pump()
        host.layoutSubtreeIfNeeded()
        return (values, window, descendants(of: host).compactMap { $0 as? NSTextField })
    }

    private func pump() {
        for _ in 0..<4 { RunLoop.main.run(until: Date().addingTimeInterval(0.01)) }
    }

    private func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap { descendants(of: $0) }
    }
}
