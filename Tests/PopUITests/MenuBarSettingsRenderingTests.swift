import AppKit
import CoreText
import PopCore
import SwiftUI
import Foundation
import Testing
@testable import Pop

@Suite(.serialized)
@MainActor
final class MenuBarSettingsRenderingTests {
    @Test func testChangedSettingsTextWrapsInEveryLanguageAtMinimumAndRegularWidths() {
        let keys: [L10nKey] = [.barTitle, .barRotating, .barTogether, .barDetailed, .menuBarIconOnly]
        for lang in AppLanguage.allCases {
            let font = lang.isRTL ? NSFont.systemFont(ofSize: 12, weight: .medium)
                : NSFont.monospacedSystemFont(ofSize: 12, weight: .medium)
            for width in [240.0, 340.0, 440.0] {
                let texts = keys.map { L10n.t($0, lang) }
                    + MenuBarMetric.allCases.map { MenuBarReading.title($0, lang: lang) }
                for text in texts { checkLines(text, width: width, font: font, lang: lang) }
            }
            let hintFont = lang.isRTL ? NSFont.systemFont(ofSize: 10, weight: .medium)
                : NSFont.monospacedSystemFont(ofSize: 10, weight: .medium)
            for width in [500.0, 600.0] {
                checkLines(L10n.t(.barHint, lang), width: width, font: hintFont, lang: lang)
            }
        }
    }

    @Test func testSettingsRenderInBothThemesWithSelectedAndIconOnlyStates() throws {
        let defaults = UserDefaults.standard
        let keys = [Theme.themeKey, SettingsKey.appLanguage, SettingsKey.menuBarReadings,
                    SettingsKey.menuBarIconOnly, SettingsKey.panelTabs]
        let saved = keys.map { defaults.object(forKey: $0) }
        let wasSnapshot = Snapshot.active
        Snapshot.active = true
        defer {
            Snapshot.active = wasSnapshot
            for (key, value) in zip(keys, saved) {
                if let value { defaults.set(value, forKey: key) }
                else { defaults.removeObject(forKey: key) }
            }
        }
        defaults.removeObject(forKey: SettingsKey.panelTabs)
        var config = MenuBarReadings()
        config.enabled = [.awake, .vpn, .torrents]
        config.layout = .together
        defaults.set(config.encoded, forKey: SettingsKey.menuBarReadings)
        let model = AppModel(preview: true)
        for lang in [AppLanguage.en] {
            defaults.set(lang.rawValue, forKey: SettingsKey.appLanguage)
            for dark in [false, true] {
                defaults.set(dark ? "dark" : "light", forKey: Theme.themeKey)
                for width: CGFloat in [548.0, 648.0] {
                    defaults.set(false, forKey: SettingsKey.menuBarIconOnly)
                    let view = MenuBarSettingsView(lang: lang).environmentObject(model)
                        .padding(14).frame(width: width).background(Theme.background)
                        .environment(\.colorScheme, dark ? .dark : .light)
                        .environment(\.layoutDirection, lang.isRTL ? .rightToLeft : .leftToRight)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 2
                    let image = try #require(renderer.nsImage)
                    #expect(image.size.width == width)
                    #expect(image.size.height > 200)
                }
            }
        }
        defaults.set(true, forKey: SettingsKey.menuBarIconOnly)
        let renderer = ImageRenderer(content: MenuBarSettingsView(lang: .en)
            .environmentObject(model).padding(14).frame(width: 548).background(Theme.background))
        #expect(renderer.nsImage != nil)
    }

    private func checkLines(_ text: String, width: Double, font: NSFont, lang: AppLanguage) {
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let setter = CTFramesetterCreateWithAttributedString(attributed)
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 2000), transform: nil)
        let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), path, nil)
        let lines = (CTFrameGetLines(frame) as! [CTLine]).map { ctLine -> String in
            let range = CTLineGetStringRange(ctLine)
            return (text as NSString).substring(with: NSRange(location: range.location, length: range.length))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        #expect(!(lines.isEmpty))
        for rendered in lines.dropLast() {
            let last = rendered.components(separatedBy: .whitespaces).last ?? ""
            #expect(!(L10n.shortWords(lang).contains(last.lowercased())), "\(lang.rawValue) \(width): \(rendered)")
        }
        for rendered in lines {
            #expect(!(rendered.hasPrefix("—") || rendered.hasPrefix("–")), "\(lang.rawValue) \(width): \(rendered)")
        }
    }
}
