import Foundation
import Testing
@testable import Pop

/// SPEC: docs/spec.md — "Settings window", the note under a setting.
/// A note under a setting's title is a sentence about the setting, not about
/// the control on the trailing edge. Its column therefore stops short of that
/// control, and the gap between the title and the note is wide enough that the
/// note reads as its own block rather than as a third line of the title.
@Suite(.serialized)
final class SettingsNoteLayoutTests {
    @Test func testNoteColumnStopsShortOfTheTrailingControl() {
        // A row as wide as the settings page's content column.
        let row: CGFloat = 680.0
        let width = SettingsNoteLayout.noteWidth(rowWidth: row)
        #expect((width) < (row))
        #expect(width == row - SettingsNoteLayout.controlReserve)
    }

    @Test func testNoteColumnNeverGoesNegative() {
        #expect(SettingsNoteLayout.noteWidth(rowWidth: 0) == 0)
        #expect(SettingsNoteLayout.noteWidth(rowWidth: 10) == 0)
        #expect(SettingsNoteLayout.noteWidth(rowWidth: SettingsNoteLayout.controlReserve) == 0)
        #expect((SettingsNoteLayout.noteWidth(rowWidth: SettingsNoteLayout.controlReserve + 1)) > (0))
    }

    @Test func testNoteGapIsWiderThanTheGapBetweenTwoLinesOfOneParagraph() {
        // 5pt is the panel's own spacing between the wrapped lines of a single
        // block; a note under a title is a separate block and needs more.
        #expect((SettingsNoteLayout.noteGap) > (5))
    }

    @Test func testTheReserveCoversTheSwitchAndTheGapBeforeIt() {
        // The house switch is 30pt wide, and the row keeps 12pt between the
        // title and the control. A reserve narrower than that would let the
        // note run under the switch's own edge.
        #expect((SettingsNoteLayout.controlReserve) >= (42))
    }
}
