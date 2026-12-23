import AppKit
import Foundation
import Testing
@testable import Hop

@Suite(.serialized)
@MainActor
final class DockQuitTests {
    private static var retainedFixtures: [AnyObject] = []

    private final class ClosableWindow: NSWindow {
        override func performClose(_ sender: Any?) {
            if delegate?.windowShouldClose?(self) ?? true {
                orderOut(nil)
            }
        }
    }

    private final class MinimizedWindow: NSWindow {
        var stubbedMiniaturized = true
        var closeRequested = false
        override var isMiniaturized: Bool { stubbedMiniaturized }
        override func performClose(_ sender: Any?) {
            closeRequested = true
            stubbedMiniaturized = false
            orderOut(nil)
        }
    }
    private func event(reason: OSType? = nil,
                       eventID: AEEventID = AEEventID(kAEQuitApplication)) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass),
                                          eventID: eventID, targetDescriptor: nil,
                                          returnID: AEReturnID(kAutoGenerateReturnID),
                                          transactionID: AETransactionID(kAnyTransactionID))
        if let reason {
            event.setAttribute(NSAppleEventDescriptor(typeCode: reason),
                               forKeyword: AEKeyword(kAEQuitReason))
        }
        return event
    }

    @Test func testDockQuitKeepsHopRunningEvenAfterItsLastWindowDisappears() {
        let delegate = AppDelegate()
        #expect(delegate.terminationReply(event: event(),
            senderBundleIdentifier: "com.apple.dock") == .terminateCancel)
    }

    @Test func testRepeatedDockQuitStillKeepsHopRunning() {
        let delegate = AppDelegate()
        for _ in 0..<3 {
            #expect(delegate.terminationReply(event: event(),
                senderBundleIdentifier: "com.apple.dock") == .terminateCancel)
        }
    }

    @Test func testSystemSessionTerminationFromDockStillWorks() {
        let delegate = AppDelegate()
        for reason in [kAEQuitAll, kAEShutDown, kAERestart, kAEReallyLogOut] {
            #expect(delegate.terminationReply(event: event(reason: OSType(reason)),
                senderBundleIdentifier: "com.apple.dock") == .terminateNow)
        }
    }

    @Test func testQuitFromOtherApplicationsStillWorks() {
        let delegate = AppDelegate()
        for sender in ["com.apple.loginwindow", "com.apple.finder", "com.antonshakirov.minimo"] {
            #expect(delegate.terminationReply(event: event(),
                senderBundleIdentifier: sender) == .terminateNow)
        }
    }

    @Test func testInternalQuitWithoutAppleEventStillWorks() {
        #expect(AppDelegate().terminationReply(event: nil,
            senderBundleIdentifier: nil) == .terminateNow)
    }

    @Test func testNonQuitEventFromDockDoesNotChangeTermination() {
        #expect(AppDelegate().terminationReply(event: event(eventID: AEEventID(kAEOpenApplication)),
            senderBundleIdentifier: "com.apple.dock") == .terminateNow)
    }

    @Test func testDockQuitClosesVisibleWindow() {
        let window = window()
        window.orderFront(nil)
        defer {
            window.orderOut(nil)
            Self.retainedFixtures.append(window)
        }
        #expect(window.isVisible)
        let reply = AppDelegate().terminationReply(event: event(),
            senderBundleIdentifier: "com.apple.dock", windows: [window])
        #expect(reply == .terminateCancel)
        #expect(!(window.isVisible))
    }

    @Test func testDockQuitClosesMinimizedWindow() {
        _ = NSApplication.shared
        let window = MinimizedWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 100),
                                     styleMask: [.titled, .closable, .miniaturizable],
                                     backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        defer {
            window.orderOut(nil)
            Self.retainedFixtures.append(window)
        }
        #expect(window.isMiniaturized)
        #expect(AppDelegate().terminationReply(event: event(),
            senderBundleIdentifier: "com.apple.dock", windows: [window]) == .terminateCancel)
        #expect(window.closeRequested)
        #expect(!(window.isVisible))
        #expect(!(window.isMiniaturized))
    }

    @Test func testDockQuitRespectsWindowCloseCancellation() {
        let window = window()
        let veto = CloseVeto()
        window.delegate = veto
        window.orderFront(nil)
        defer {
            window.delegate = nil
            window.orderOut(nil)
            Self.retainedFixtures.append(contentsOf: [window, veto])
        }
        #expect(window.isVisible)
        #expect(AppDelegate().terminationReply(event: event(),
            senderBundleIdentifier: "com.apple.dock", windows: [window]) == .terminateCancel)
        #expect(window.isVisible)
        #expect(veto.requests == 1)
    }

    @Test func testSessionReasonAsParameterStillAllowsTermination() {
        let event = event()
        event.setParam(NSAppleEventDescriptor(typeCode: OSType(kAEShutDown)),
                       forKeyword: AEKeyword(kAEQuitReason))
        #expect(AppDelegate().terminationReply(event: event,
            senderBundleIdentifier: "com.apple.dock") == .terminateNow)
    }

    private func window() -> NSWindow {
        _ = NSApplication.shared
        let window = ClosableWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 100),
                                    styleMask: [.titled, .closable, .miniaturizable],
                                    backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        return window
    }

    private final class CloseVeto: NSObject, NSWindowDelegate {
        var requests = 0
        func windowShouldClose(_ sender: NSWindow) -> Bool {
            requests += 1
            return false
        }
    }

    @Test func testClosingLastWindowDoesNotTerminateHop() {
        #expect(!(AppDelegate().applicationShouldTerminateAfterLastWindowClosed(NSApplication.shared)))
    }
}
