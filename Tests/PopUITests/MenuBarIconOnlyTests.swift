import AppKit
import Foundation
import PopCore
import Testing
@testable import Pop

@Suite(.serialized)
@MainActor
final class MenuBarIconOnlyTests {
    @Test func testIconOnlyClearsMarksAndReadingsAndRestoresCurrentState() throws {
        let defaults = UserDefaults.standard
        let keys = ["menuBarIconOnly", SettingsKey.menuBarReadings, SettingsKey.vpnMenuBarMark]
        let saved = keys.map { defaults.object(forKey: $0) }
        defer {
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: "menuBarIconOnly")
        defaults.set(true, forKey: SettingsKey.vpnMenuBarMark)
        var readings = MenuBarReadings()
        readings.enabled = [.awake]
        defaults.set(readings.encoded, forKey: SettingsKey.menuBarReadings)

        let model = AppModel(preview: true)
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        defer { NSStatusBar.system.removeStatusItem(item) }
        let button = try #require(item.button)
        let controller = StatusItemController(model: model, statusItem: item)
        controller.refreshButton()
        let initialImage = try #require(button.image)
        #expect(!initialImage.isTemplate)
        #expect(!(button.title.isEmpty))

        defaults.set(true, forKey: "menuBarIconOnly")
        controller.refreshButton()
        #expect(button.image === MenuBarIcon.plainDialTemplate)
        #expect(button.title == "")
        let tiff = try #require(button.image?.tiffRepresentation)
        let bitmap = try #require(NSBitmapImageRep(data: tiff))
        let leftBand = Int(CGFloat(bitmap.pixelsWide) * 4 / MenuBarIcon.canvasSize.width)
        let hasLeftDecoration = (0..<leftBand).contains { x in
            (0..<bitmap.pixelsHigh).contains { y in (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.05 }
        }
        #expect(!(hasLeftDecoration), "Icon-only mode must remove the Dev mark as well as module marks")
        #expect(model.keepAwake.isActive)
        #expect(defaults.bool(forKey: SettingsKey.vpnMenuBarMark))

        defaults.set(false, forKey: "menuBarIconOnly")
        controller.refreshButton()
        let restoredImage = try #require(button.image)
        #expect(!restoredImage.isTemplate)
        #expect(!(button.title.isEmpty))
    }
}
