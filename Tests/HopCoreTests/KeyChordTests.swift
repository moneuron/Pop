import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class KeyChordTests {
    // Modifier raw values matching NSEvent.ModifierFlags.
    private let command: UInt = 1 << 20
    private let shift: UInt = 1 << 17
    private let control: UInt = 1 << 18
    private let option: UInt = 1 << 19
    private let capsLock: UInt = 1 << 16

    // ANSI layout: ⌘V produces "v", keyCode 9. Pastes.
    @Test func testCommandVPastes() {
        #expect(KeyChord.isPasteChord(keyCode: 9, modifierFlags: command))
    }

    // The reproduced bug: a Russian layout makes ⌘V arrive as a Cyrillic
    // character, but the PHYSICAL key is still keyCode 9. Matching by code, it
    // pastes — a character check ("v") silently dropped it.
    @Test func testCommandVOnCyrillicLayoutPastes() {
        // charactersIgnoringModifiers would be a Cyrillic letter; the gate never
        // sees it — only the key code (9) and the modifiers matter.
        #expect(KeyChord.isPasteChord(keyCode: 9, modifierFlags: command))
    }

    // ⌘⇧V (shift-arriving paste) still counts.
    @Test func testCommandShiftVPastes() {
        #expect(KeyChord.isPasteChord(keyCode: 9, modifierFlags: command | shift))
    }

    // Caps lock on must not defeat ⌘V.
    @Test func testCapsLockedCommandVPastes() {
        #expect(KeyChord.isPasteChord(keyCode: 9, modifierFlags: command | capsLock))
    }

    // Plain V with no command (just typing the key, any layout) is not a paste chord.
    @Test func testVWithoutCommandDoesNotPaste() {
        #expect(!(KeyChord.isPasteChord(keyCode: 9, modifierFlags: 0)))
        #expect(!(KeyChord.isPasteChord(keyCode: 9, modifierFlags: shift)))
    }

    // ⌘⌥V and ⌘⌃V are different chords — not paste.
    @Test func testCommandWithOtherModifiersDoesNotPaste() {
        #expect(!(KeyChord.isPasteChord(keyCode: 9, modifierFlags: command | option)))
        #expect(!(KeyChord.isPasteChord(keyCode: 9, modifierFlags: command | control)))
    }

    // A different physical key with ⌘ (e.g. ⌘C = keyCode 8) is not a paste chord.
    @Test func testCommandOnOtherKeyDoesNotPaste() {
        #expect(!(KeyChord.isPasteChord(keyCode: 8, modifierFlags: command)))
    }
}
