import Foundation
import Testing
import SwiftUI
import Carbon.HIToolbox
import HopCore
@testable import Hop

@Suite(.serialized)
@MainActor
final class HotkeyDisableTests {
    @Test func testExplicitlyClearedKeyDoesNotFallBackToDefault() throws {
        let action = try #require(ModuleCatalog.modules.first { $0.id == "awake" }?.actions.first)
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: action.storageKey)
        defer { if let saved { defaults.set(saved, forKey: action.storageKey) } else { defaults.removeObject(forKey: action.storageKey) } }
        defaults.set("", forKey: action.storageKey)
        let manager = HotkeyManager.shared
        #expect((manager.combo(for: action)) == nil)
        #expect(!(manager.isDefault(action)))
        #expect((HotkeyManager().combo(for: action)) == nil)
        manager.reset(action)
        #expect(manager.isDefault(action))
    }

    @Test func testNativeClearButtonReleasesTheReservedCombination() throws {
        let action = try #require(ModuleCatalog.modules.first { $0.id == "awake" }?.actions.first)
        let defaults = UserDefaults.standard
        let saved = defaults.object(forKey: action.storageKey)
        let manager = HotkeyManager.shared
        let enabled = ModuleActivation.isOn("awake")
        defer {
            manager.disable(action)
            if let saved { defaults.set(saved, forKey: action.storageKey) } else { defaults.removeObject(forKey: action.storageKey) }
        }
        let combo = HotkeyManager.Combo(keyCode: UInt32(kVK_F20), modifiers: UInt32(controlKey | optionKey | shiftKey | cmdKey))
        #expect(manager.setCombo(combo, for: action))
        manager.setHandler(action) {}
        var held: EventHotKeyRef?
        let duplicate = RegisterEventHotKey(combo.keyCode, combo.modifiers,
            EventHotKeyID(signature: 0x48505453, id: 1), GetEventDispatcherTarget(), 0, &held)
        if let held { UnregisterEventHotKey(held) }
        #expect(duplicate != noErr)
        let host = NSHostingView(rootView: HotkeyClearButton(label: "disable shortcut", id: action.storageKey) {
            manager.disable(action)
        }.frame(width: 18, height: 18))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 60, height: 40), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false; window.contentView = host
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        func buttons(_ view: NSView) -> [NSButton] { (view as? NSButton).map { [$0] } ?? view.subviews.flatMap(buttons) }
        let button = try #require(buttons(host).first { $0.identifier?.rawValue == "hop.hotkey.clear." + action.storageKey })
        #expect((button.image) != nil); #expect(button.title == "")
        button.performClick(nil)
        #expect((manager.combo(for: action)) == nil)
        #expect(ModuleActivation.isOn("awake") == enabled)
        var available: EventHotKeyRef?
        let result = RegisterEventHotKey(combo.keyCode, combo.modifiers,
            EventHotKeyID(signature: 0x48505453, id: 2), GetEventDispatcherTarget(), 0, &available)
        if let available { UnregisterEventHotKey(available) }
        #expect(result == noErr)
    }
}
