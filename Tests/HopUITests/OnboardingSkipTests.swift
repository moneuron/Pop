import AppKit
import SwiftUI
import Foundation
import Testing
import HopCore
@testable import Hop

@Suite(.serialized)
@MainActor
final class OnboardingSkipTests {
    @Test func testSkipIsOfferedOnlyAfterLanguageAndThemeAndBeforeTheEnd() {
        let offered = OnboardStep.ordered.filter(\.allowsSkip)
        #expect(!(offered.contains(.welcome)))
        #expect(!(offered.contains(.setup)))
        #expect(!(offered.contains(.done)))
        #expect(offered.contains(.privacy))
        #expect(offered.contains(.permissions))
        #expect(offered.count == OnboardStep.ordered.count - 3)
    }

    @Test func testSkipKeepsTheChosenModulesAndBackReturnsToTheStep() {
        let key = "vpn"
        let wasOff = PanelView.storedModuleIsInactive(key)
        defer { wasOff ? PanelView.deactivateStoredModule(key) : PanelView.activateStoredModule(key) }
        PanelView.activateStoredModule(key)
        PanelView.deactivateStoredModule(key)

        var summary = OnboardSummary()
        let from = OnboardStep.index(of: .modules(1))
        let didSkip = summary.skip(from: from)
        #expect(didSkip)
        #expect(summary.isShown)
        #expect(PanelView.storedModuleIsInactive(key), "the choice made before the skip survives it")
        #expect(summary.returnIndex == from)
        summary.back()
        #expect(!(summary.isShown))

        let skipWelcome = summary.skip(from: OnboardStep.index(of: .welcome))
        let skipDone = summary.skip(from: OnboardStep.index(of: .done))
        #expect(!skipWelcome)
        #expect(!skipDone)
        #expect(!(summary.isShown))
    }

    @Test func testSummaryCarriesTheDonationLineInEveryLanguage() {
        #expect(OnboardSummary.donationKeys == [.onbFreeBody, .donateTitle])
        for lang in AppLanguage.allCases {
            for key in OnboardSummary.donationKeys + [.onbSkip, .onbSummaryTitle, .onbSummarySubtitle] {
                #expect(!(L10n.t(key, lang).isEmpty), "\(key) in \(lang.rawValue)")
            }
        }
    }

    /// The wizard window is 880x700; the summary is taller than the content area
    /// and must scroll there while the footer keeps its place under the scroll.
    @Test func testSummaryScrollsInsideTheWizardWindowAndKeepsTheFooter() throws {
        let model = AppModel(preview: true)
        let view = OnboardingView(updater: model.updater,
                                  finish: {}, openOnSummaryFrom: OnboardStep.index(of: .privacy))
        let host = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 880, height: 700),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host
        window.orderBack(nil)
        defer { window.orderOut(nil) }
        for _ in 0..<10 { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }
        host.layoutSubtreeIfNeeded()

        func scrollViews(_ v: NSView) -> [NSScrollView] {
            (v as? NSScrollView).map { [$0] } ?? [] + v.subviews.flatMap(scrollViews)
        }
        let scroll = try #require(scrollViews(host).max { $0.frame.height < $1.frame.height })
        let document = try #require(scroll.documentView)
        #expect((document.frame.height) > (0), "the summary must lay out inside the scroll area")
        #expect((scroll.frame.height) < (700), "the footer keeps its own strip below the scroll")
        #expect((scroll.frame.height) >= (600))
        Self.retained.append(contentsOf: [model as AnyObject, window])
    }

    private static var retained: [AnyObject] = []
}
