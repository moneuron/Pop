import Foundation
import Testing
import CryptoKit
@testable import HopCore

@Suite(.serialized)
final class EngineSignatureTests {
    @Test func testValidSignatureVerifies() throws {
        let key = Curve25519.Signing.PrivateKey()
        let data = Data("hello engine".utf8)
        let sig = try key.signature(for: data)
        let pub = key.publicKey.rawRepresentation.base64EncodedString()
        #expect(EngineSignature.isValid(signature: sig, for: data, publicKeyBase64: pub))
    }
    @Test func testTamperedDataFails() throws {
        let key = Curve25519.Signing.PrivateKey()
        let sig = try key.signature(for: Data("original".utf8))
        let pub = key.publicKey.rawRepresentation.base64EncodedString()
        #expect(!(EngineSignature.isValid(signature: sig, for: Data("tampered".utf8), publicKeyBase64: pub)))
    }
    @Test func testWrongKeyFails() throws {
        let key = Curve25519.Signing.PrivateKey()
        let data = Data("hello".utf8)
        let sig = try key.signature(for: data)
        let otherPub = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        #expect(!(EngineSignature.isValid(signature: sig, for: data, publicKeyBase64: otherPub)))
    }
    @Test func testMalformedKeyStringFails() {
        #expect(!(EngineSignature.isValid(signature: Data(), for: Data("x".utf8), publicKeyBase64: "!!!not base64!!!")))
    }
    @Test func testManifestDecodes() throws {
        let json = Data(#"{"version":"8.1.1","url":"https://x/rqbit","sig":"https://x/rqbit.sig","size":12345,"sha256":"abc"}"#.utf8)
        let m = try JSONDecoder().decode(EngineManifest.self, from: json)
        #expect(m.version == "8.1.1")
        #expect(m.url == "https://x/rqbit")
        #expect(m.sig == "https://x/rqbit.sig")
        #expect(m.size == 12345)
    }
    @Test func testManifestDecodesWithoutOptionals() throws {
        let json = Data(#"{"version":"8.1.1","url":"https://x/rqbit","sig":"https://x/rqbit.sig"}"#.utf8)
        let m = try JSONDecoder().decode(EngineManifest.self, from: json)
        #expect((m.size) == nil)
        #expect((m.sha256) == nil)
    }
}
