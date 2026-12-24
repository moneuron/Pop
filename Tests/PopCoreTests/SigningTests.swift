import Foundation
import Testing
@testable import PopCore

/// Verifies Pop's bundle identity, entitlements, usage descriptions, and local
/// hardened-runtime signing script stay in sync.
@Suite(.serialized)
final class SigningTests {

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // PopCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // repo root
    }

    private func text(_ path: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(path), encoding: .utf8)
    }

    private func plist(_ path: String) throws -> [String: Any] {
        let data = try Data(contentsOf: repoRoot.appendingPathComponent(path))
        let parsed = try PropertyListSerialization.propertyList(
            from: data, options: [], format: nil) as? [String: Any]
        return try #require(parsed)
    }

    @Test func testBundleIdentityIsPop() throws {
        let info = try plist("scripts/Info.plist")
        #expect(info["CFBundleIdentifier"] as? String == "local.pop.app")
        #expect(info["CFBundleName"] as? String == "Pop")
        #expect(info["CFBundleDisplayName"] as? String == "Pop")
        #expect(info["CFBundleExecutable"] as? String == "Pop")
        #expect(info["CFBundleShortVersionString"] as? String == "1.1.0")
        #expect(info["CFBundleVersion"] as? String == "2")
        #expect(info["LSUIElement"] as? Bool == true)
    }

    @Test func testAppleEventsAreEntitledUnderTheHardenedRuntime() throws {
        let entitlements = try plist("scripts/Pop.entitlements")
        #expect(entitlements["com.apple.security.automation.apple-events"] as? Bool == true,
                "without this the closed-lid admin prompt fails under the hardened runtime")
        #expect(entitlements.count == 1,
                "Pop only requests the apple-events entitlement")
    }

    @Test func testUsageDescriptionsMatchKeptFeatures() throws {
        let info = try plist("scripts/Info.plist")
        let appleEvents = info["NSAppleEventsUsageDescription"] as? String
        #expect(appleEvents != nil && !(appleEvents?.isEmpty ?? true),
                "macOS kills a process that sends an Apple event without a usage description")
        let downloads = info["NSDownloadsFolderUsageDescription"] as? String
        #expect(downloads != nil && !(downloads?.isEmpty ?? true),
                "Pop saves torrents to the Downloads folder")
        #expect(info["NSMicrophoneUsageDescription"] == nil)
        #expect(info["NSAudioCaptureUsageDescription"] == nil)
    }

    @Test func testBuildScriptSignsWithHardenedRuntimeAndPopEntitlements() throws {
        let source = try text("scripts/build-app.sh")
        #expect(source.contains("--options runtime"))
        #expect(source.contains("--entitlements scripts/Pop.entitlements"))
        #expect(source.contains("codesign --verify --deep --strict"))
    }
}
