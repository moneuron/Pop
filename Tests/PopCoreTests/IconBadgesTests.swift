import Foundation
import Testing
@testable import PopCore

/// The pure composition matrix behind the menu-bar star's corner badges:
/// app state → the set of decorations to draw. Every single state, the two
/// same-corner pairs, the alert blink phases, the mono shape mapping and the
/// impossible-state exclusions are pinned here.
@Suite(.serialized)
final class IconBadgesTests {

    // MARK: - Single states

    @Test func testIdleDrawsNothing() {
        let c = IconBadges.compose(IconState())
        #expect(c.isEmpty)
        #expect(c.badges.isEmpty)
        #expect((c.torrent) == nil)
    }

    @Test func testRunningEngineShowsGreenWedge() {
        let c = IconBadges.compose(IconState(engine: .running))
        #expect(c.engineTime)
        #expect(!(c.taskTime))
        #expect(c.badges == [.engineTime])
    }

    @Test func testStopwatchIsTheSameGreenWedgeAsTheTimer() {
        // a stopwatch and a countdown both collapse to .running — the star does
        // not distinguish them (the title shows whether the value climbs or falls)
        let timer = IconBadges.compose(IconState(engine: .running))
        let stopwatch = IconBadges.compose(IconState(engine: .running))
        #expect(timer == stopwatch)
    }

    @Test func testTrackingShowsDarkGreenWedge() {
        let c = IconBadges.compose(IconState(tracking: true))
        #expect(c.taskTime)
        #expect(!(c.engineTime))
        #expect(c.badges == [.taskTime])
    }

    @Test func testNoSleepShowsYellowDot() {
        let c = IconBadges.compose(IconState(noSleep: true))
        #expect(c.badges == [.noSleep])
    }

    @Test func testLidShowsOrangeDot() {
        let c = IconBadges.compose(IconState(lid: true))
        #expect(c.badges == [.lid])
    }

    @Test func testTorrentDownOnly() {
        #expect(IconBadges.compose(IconState(torrentDown: true)).torrent == .down)
    }

    @Test func testTorrentUpOnly() {
        #expect(IconBadges.compose(IconState(torrentUp: true)).torrent == .up)
    }

    @Test func testTorrentBothDirections() {
        #expect(IconBadges.compose(IconState(torrentDown: true, torrentUp: true)).torrent == .both)
    }

    // MARK: - Wedge suppression (digits are the wedge's twin)

    @Test func testEngineWedgeSuppressedWhenItsTimeIsInTheTitle() {
        // countdown digits visible → no redundant green wedge
        let c = IconBadges.compose(IconState(engine: .running, engineTimeInTitle: true))
        #expect(!(c.engineTime))
        #expect(c.isEmpty)
    }

    @Test func testTaskWedgeSuppressedWhenTaskTimeIsInTheTitle() {
        let c = IconBadges.compose(IconState(tracking: true, taskTimeInTitle: true))
        #expect(!(c.taskTime))
    }

    @Test func testPausedEngineShowsNoWedge() {
        // the wedge is a play triangle — it means "running", never "paused"
        let c = IconBadges.compose(IconState(engine: .paused))
        #expect(!(c.engineTime))
        #expect(c.isEmpty)
    }

    @Test func testTimerDigitsHiddenButTaskStillShowsItsWedge() {
        // this is combined-mock row 1: the timer's value is in the title (its
        // wedge dropped) while the tracker keeps its own corner wedge
        let c = IconBadges.compose(IconState(
            engine: .running, engineTimeInTitle: true, tracking: true))
        #expect(!(c.engineTime))
        #expect(c.taskTime)
        #expect(c.badges == [.taskTime])
    }

    // MARK: - Same-corner pairs

    @Test func testBothWedgesWhenDigitsAreHidden() {
        // countdown off: engine + task wedges share the bottom-right corner
        let c = IconBadges.compose(IconState(engine: .running, tracking: true))
        #expect(c.engineTime)
        #expect(c.taskTime)
        #expect(c.badges == [.engineTime, .taskTime])
        #expect(IconBadge.engineTime.corner == .bottomRight)
        #expect(IconBadge.taskTime.corner == .bottomRight)
    }

    @Test func testBothAwakeDotsCanShowTogether() {
        // no-sleep and lid are NOT mutually exclusive — both dots line up top-right
        let c = IconBadges.compose(IconState(noSleep: true, lid: true))
        #expect(c.noSleep)
        #expect(c.lid)
        #expect(c.badges == [.noSleep, .lid])
        #expect(IconBadge.noSleep.corner == .topRight)
        #expect(IconBadge.lid.corner == .topRight)
    }

    // MARK: - Alert blink phases

    @Test func testSteadyAlertLitOnEitherPhase() {
        // monitor red zone burns steadily — lit whether the tick is on or off
        #expect(IconBadges.compose(IconState(alertSteady: true, blinkOn: true)).alert)
        #expect(IconBadges.compose(IconState(alertSteady: true, blinkOn: false)).alert)
    }

    @Test func testBlinkingAlertFollowsThePhase() {
        // an 8h task blinks: lit on the lit phase, gone on the dark phase
        #expect(IconBadges.compose(IconState(alertBlinking: true, blinkOn: true)).alert)
        #expect(!(IconBadges.compose(IconState(alertBlinking: true, blinkOn: false)).alert))
    }

    @Test func testSteadySourceKeepsBlinkingSourceLitOnTheDarkPhase() {
        let c = IconBadges.compose(IconState(
            alertSteady: true, alertBlinking: true, blinkOn: false))
        #expect(c.alert)
    }

    @Test func testNoAlertWhenNeitherSourceActive() {
        #expect(!(IconBadges.compose(IconState(blinkOn: true)).alert))
    }

    // MARK: - Mono shape mapping

    @Test func testMonoShapeMappingIsFixed() {
        // first mark of each pair filled, second outline — so colour-off keeps
        // the two same-corner marks distinct
        #expect(IconBadge.noSleep.monoFilled)
        #expect(!(IconBadge.lid.monoFilled))
        #expect(IconBadge.engineTime.monoFilled)
        #expect(!(IconBadge.taskTime.monoFilled))
        #expect(IconBadge.alert.monoFilled)
    }

    @Test func testColoredFlagPassesThrough() {
        #expect(IconBadges.compose(IconState(colored: true)).colored)
        #expect(!(IconBadges.compose(IconState(colored: false)).colored))
    }

    // MARK: - Worst case — every corner occupied

    @Test func testEveryCornerAtOnce() {
        // combined-mock worst case: "!" + two dots + two wedges + both arrows
        let c = IconBadges.compose(IconState(
            engine: .running, tracking: true,
            noSleep: true, lid: true,
            alertSteady: true, blinkOn: true,
            torrentDown: true, torrentUp: true))
        #expect(Set(c.badges) == Set([.alert, .noSleep, .lid, .engineTime, .taskTime]))
        #expect(c.torrent == .both)
        #expect(!(c.isEmpty))
        // one attention mark, two top dots, two bottom wedges — never more
        #expect(c.badges.filter { $0.corner == .topLeft }.count == 1)
        #expect(c.badges.filter { $0.corner == .topRight }.count == 2)
        #expect(c.badges.filter { $0.corner == .bottomRight }.count == 2)
    }

    // MARK: - Reminder mark (top-left, beside the "!")

    @Test func testReminderMarkAppearsAloneInTheTopLeft() {
        let c = IconBadges.compose(IconState(reminderUnseen: true))
        #expect(c.reminder)
        #expect(!(c.alert))
        #expect(c.badges == [.reminder])
        #expect(!(c.isEmpty))
    }

    @Test func testReminderMarkPairsWithTheAlertAndIsDrawnAfterIt() {
        let c = IconBadges.compose(IconState(alertSteady: true, reminderUnseen: true))
        #expect((c.badges) == ([.alert, .reminder]), "the ! keeps the corner; the informational dot sits beside it")
    }

    @Test func testReminderMarkIsAnOutlineShapeInMonochrome() {
        // the "!" is the filled mark in this corner, so the dot must differ by shape
        #expect(!(IconBadge.reminder.monoFilled))
        #expect(IconBadge.reminder.corner == .topLeft)
    }

    @Test func testNoReminderMarkWithoutAnUnseenFiring() {
        let c = IconBadges.compose(IconState())
        #expect(!(c.reminder))
        #expect(c.isEmpty)
    }

    // MARK: - VPN light (bottom-left)

    @Test func testVPNLightShowsWhileATunnelIsUp() {
        let c = IconBadges.compose(IconState(vpn: .up))
        #expect(c.vpn == .up)
        #expect(c.badges == [.vpn])
        #expect(IconBadge.vpn.corner == .bottomLeft)
        #expect(!(c.isEmpty))
    }

    @Test func testVPNLightSharesItsCornerWithTheTorrentArrows() {
        let c = IconBadges.compose(IconState(vpn: .up, torrentDown: true))
        #expect(c.vpn == .up)
        #expect(c.torrent == .down)
    }

    @Test func testNoVPNLightWithoutAConnection() {
        #expect((IconBadges.compose(IconState()).vpn) == nil)
    }

    @Test func testVPNLightStaysFilledInMonochrome() {
        // the bottom-left corner has no second dot to tell it apart from
        #expect(IconBadge.vpn.monoFilled)
    }

    @Test func testStalledTunnelTakesTheSameCornerAsALiveOne() {
        let c = IconBadges.compose(IconState(vpn: .stalled))
        #expect(c.vpn == .stalled)
        #expect(c.badges == [.vpnStalled])
        #expect(IconBadge.vpnStalled.corner == .bottomLeft)
        #expect(!(c.isEmpty))
    }

    @Test func testStalledTunnelBecomesARingInMonochrome() {
        // orange has nothing to say in a monochrome bar, so the shape carries it
        #expect(!(IconBadge.vpnStalled.monoFilled))
        #expect(IconBadge.vpn.monoFilled)
    }

    @Test func testTheVPNLightIsNeverBothAtOnce() {
        // one value, not two flags: the light says exactly one thing per frame
        #expect(IconBadges.compose(IconState(vpn: .stalled)).badges.count == 1)
        #expect(IconBadges.compose(IconState(vpn: .up)).badges.count == 1)
    }

    @Test func testReminderMarkDoesNotBlinkWithTheAlert() {
        // the "!" is on its dark blink phase; the reminder dot is steady
        let c = IconBadges.compose(IconState(alertBlinking: true, blinkOn: false,
                                             reminderUnseen: true))
        #expect(!(c.alert))
        #expect(c.reminder)
    }
    @Test func testOutputMixerHasAnIndependentNeutralSpeaker() {
        let composition = IconBadges.compose(IconState(outputMix: true, vpn: .up, torrentDown: true))
        #expect(composition.outputMix)
        #expect(composition.badges.contains(.outputMix))
        #expect(composition.vpn == .up)
        #expect(composition.torrent == .down)
        #expect(!(composition.isEmpty))
        #expect(!(IconBadge.outputMix.monoFilled))
        #expect(!(IconBadges.compose(IconState()).outputMix))
        #expect(IconBadges.compose(IconState()).isEmpty)
    }

    @Test func testInputAndOutputMixerIndicatorsAreIndependentInBothPalettes() {
        for colored in [true, false] {
            for input in [true, false] {
                for output in [true, false] {
                    let composition = IconBadges.compose(IconState(outputMix: output, inputMix: input, colored: colored))
                    #expect(composition.inputMix == input)
                    #expect(composition.outputMix == output)
                    #expect(composition.badges.contains(.inputMix) == input)
                    #expect(composition.badges.contains(.outputMix) == output)
                    #expect(composition.isEmpty == (!input && !output))
                }
            }
        }
        #expect(IconBadge.inputMix.corner == .centerRight)
        #expect(IconBadge.outputMix.corner == .centerRight)
        #expect(!(IconBadge.inputMix.monoFilled))
    }

}
