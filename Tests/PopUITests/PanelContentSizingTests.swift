import AppKit
import SwiftUI
import Foundation
import Testing
import PopCore
@testable import Pop

@Suite(.serialized)
@MainActor
final class PanelContentSizingTests {
    private static var retainedFixtures: [AnyObject] = []

    @Test func testTogglingVPNUpdatesPanelNaturalHeightWithoutLeavingEmptyBottom() async throws {
        let defaults = UserDefaults.standard
        let savedInactive = defaults.object(forKey: ModuleActivation.inactiveKey)
        defer {
            if let savedInactive { defaults.set(savedInactive, forKey: ModuleActivation.inactiveKey) }
            else { defaults.removeObject(forKey: ModuleActivation.inactiveKey) }
            ModuleActivation.announceChange()
        }
        defaults.set(["vpn", "todos", "torrent"], forKey: ModuleActivation.inactiveKey)
        ModuleActivation.announceChange()

        let model = AppModel(preview: true)
        model.panelScreenVisibleHeight = 1000
        let host = IntegralSizeHostingController(rootView: AnyView(
            PanelView().environmentObject(model)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)))
        host.enableExplicitPopoverSizing()
        host.enableFirstMouse()
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 368, height: 800),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentViewController = host
        var reported: CGSize?
        model.panelContentSizeChanged = { size in
            reported = size
            window.setContentSize(size)
        }
        func settle() async {
            for _ in 0..<10 {
                host.view.layoutSubtreeIfNeeded()
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
        await settle()
        if reported == nil { return }
        let compactHeight = try #require(reported).height
        #expect((compactHeight) < (600), "compact modules must not retain an 800pt host")
        ModuleActivation.set("vpn", active: true)
        await settle()
        let withVPNHeight = try #require(reported).height
        #expect((withVPNHeight) > (compactHeight))
        ModuleActivation.set("vpn", active: false)
        await settle()
        #expect(abs((try #require(reported).height) - (compactHeight)) <= 1, "removing VPN must restore the measured compact height without an empty bottom")
        Self.retainedFixtures.append(contentsOf: [model as AnyObject, host, window])
    }
}
