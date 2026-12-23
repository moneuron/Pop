import Foundation
import Testing
@testable import HopCore

/// SPEC: docs/spec.md — "Signing, notarisation, and why permissions must
/// survive an update". Nothing below shows up in a build or on the machine that
/// made the release; it shows up on the machine of somebody installing Hop for
/// the first time.
@Suite(.serialized)
final class SigningTests {

    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // HopCoreTests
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

    @Test func testMicrophoneCheckHasTheRuntimeEntitlementAndUsageDescription() throws {
        #expect(try plist("scripts/Hop.entitlements")["com.apple.security.device.audio-input"] as? Bool == true)
        #expect(!((try plist("scripts/Info.plist")["NSMicrophoneUsageDescription"] as? String ?? "").isEmpty))
        #expect(!((try plist("scripts/Info.plist")["NSAudioCaptureUsageDescription"] as? String ?? "").isEmpty))
    }

    @Test func testAppleEventsAreEntitledUnderTheHardenedRuntime() throws {
        let entitlements = try plist("scripts/Hop.entitlements")
        #expect((entitlements["com.apple.security.automation.apple-events"] as? Bool) == (true), "without this the iWork export and the lid switch fail under the hardened runtime")
    }

    /// The converter renders web pages through WebKit, whose JavaScript engine
    /// compiles code at run time. Under the hardened runtime that is refused
    /// unless it is entitled, and the WebContent process dies with the page
    /// half-drawn — on the user's machine, never on a debug build.
    @Test func testWebKitIsEntitledToCompileJavaScript() throws {
        let entitlements = try plist("scripts/Hop.entitlements")
        #expect((entitlements["com.apple.security.cs.allow-jit"] as? Bool) == (true), "without this the html group renders pages in a process macOS keeps killing")
    }

    @Test func testAppleEventsCarryAUsageDescription() throws {
        let info = try plist("scripts/Info.plist")
        let description = info["NSAppleEventsUsageDescription"] as? String
        #expect((description) != nil, "macOS kills a process that sends an Apple event without one")
        #expect(!(description?.isEmpty ?? true))
    }

    @Test func testEveryBundleIsSignedThroughTheOneSigningHelper() throws {
        for script in ["scripts/build-app.sh", "scripts/release.sh"] {
            let source = try text(script)
            #expect(source.contains("source scripts/signing.sh"), "\(script) signs outside the shared helper")
            #expect(source.contains("hop_sign_app"), "\(script) does not use the shared signing options")
        }
    }

    @Test func testTheSigningHelperTurnsOnTheHardenedRuntimeAndTheEntitlements() throws {
        let source = try text("scripts/signing.sh")
        #expect(source.contains("--options runtime"), "a build without the hardened runtime cannot be notarised")
        #expect(source.contains("--entitlements"), "a build signed without entitlements loses its Apple events")
    }

    @Test func testAReleaseIsNotarisedAndStapled() throws {
        let source = try text("scripts/release.sh")
        #expect(source.contains("notarytool submit"), "a release that is never submitted is blocked on every first install")
        #expect(source.contains("stapler staple"), "without a stapled ticket a first launch offline is blocked")
        #expect(!(source.contains("--sign \"-\"")), "an ad-hoc signature in the release path resets every user's permissions")
    }

    @Test func testTheReleaseGateChecksWhatTheUsersMacWillDecide() throws {
        let source = try text("scripts/verify-release.sh")
        #expect(source.contains("spctl"), "the gate has to ask Gatekeeper about the served copy, not just unpack it")
        #expect(source.contains("stapler validate"))
    }
}
