import Foundation
import Testing
@testable import HopCore

@Suite(.serialized)
final class PanelTabsTests {

    // MARK: - migrate

    @Test func testMigrateBuildsFourTabLayout() {
        let model = PanelTabsModel.migrate(moduleOrder: ["timer", "awake", "clipboard"])

        #expect(model.tabs.count == 4)
        #expect(model.tabs[0].icon == "house")
        #expect(model.tabs[0].moduleKeys == ["timer", "awake", "clipboard"])
        #expect(model.tabs[1].icon == "display")
        #expect((model.tabs[1].moduleKeys) == (["system", "speedtest", "torrent", "network"]), "everything that reports shares the second space")
        #expect(model.tabs[2].icon == "clock")
        #expect(model.tabs[2].moduleKeys == ["tracker", "todos"])
        #expect(model.tabs[3].icon == "tray")
        #expect((model.tabs[3].moduleKeys) == (["archive", "uninstall", "color"]), "what works on files shares the fourth space")
        #expect((model.inactive) == ([]), "a fresh migrate has an empty inactive bucket")
    }

    // MARK: - inactive bucket

    // Models saved before the `inactive` field existed must keep decoding, with
    // an empty bucket — otherwise an update wipes everyone's spaces to migrate.
    @Test func testDecodeOldJSONWithoutInactiveFieldYieldsEmptyBucket() {
        let json = """
        {"tabs":[
            {"id":"11111111-1111-1111-1111-111111111111","icon":"house","moduleKeys":["timer"]},
            {"id":"22222222-2222-2222-2222-222222222222","icon":"gauge","moduleKeys":["system"]}
        ]}
        """

        let model = PanelTabsModel.decode(json)

        #expect((model) != nil)
        #expect(model?.inactive == [])
        #expect(model?.tabs.count == 2)
    }

    @Test func testEncodedDecodeRoundTripsWithHiddenModules() {
        var model = PanelTabsModel.migrate(moduleOrder: ["timer", "awake"])
        model.setHidden("awake", hidden: true)

        let decoded = PanelTabsModel.decode(model.encoded())

        #expect(decoded == model)
        #expect(decoded?.hidden == ["awake"])
    }

    // The uniqueness invariant now spans tabs AND the inactive bucket.
    @Test func testDecodeRejectsModuleInBothATabAndInactive() {
        let json = """
        {"tabs":[
            {"id":"11111111-1111-1111-1111-111111111111","icon":"house","moduleKeys":["timer"]}
        ],"inactive":["timer"]}
        """

        #expect((PanelTabsModel.decode(json)) == nil)
    }

    @Test func testHidingLeavesTheModuleWhereItSits() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer", "awake"])
        var model = PanelTabsModel(tabs: [first])

        model.setHidden("awake", hidden: true)

        #expect(model.tabs[0].moduleKeys == ["timer", "awake"])
        #expect(model.isHidden("awake"))
        #expect(!(model.isHidden("timer")))
    }

    @Test func testShowingAgainIsTheExactOpposite() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        var model = PanelTabsModel(tabs: [first])
        let before = model

        model.setHidden("timer", hidden: true)
        model.setHidden("timer", hidden: false)

        #expect(model == before)
    }

    // Reactivation: moving an inactive module onto a tab lifts it out of the bucket.
    @Test func testMoveModuleLiftsItOutOfInactive() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        var model = PanelTabsModel(tabs: [first], inactive: ["awake"])

        model.move(module: "awake", toTab: first.id)

        #expect(model.tabs[0].moduleKeys == ["timer", "awake"])
        #expect(model.inactive == [])
    }

    @Test func testMovingAHiddenModuleKeepsItHidden() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer", "awake"])
        let second = PanelTab(icon: "star", moduleKeys: [])
        var model = PanelTabsModel(tabs: [first, second])
        model.setHidden("awake", hidden: true)

        model.move(module: "awake", toTab: second.id)

        #expect(model.tabs[1].moduleKeys == ["awake"])
        #expect(model.isHidden("awake"), "the eye is the only thing that shows a module")
    }

    // A deactivated module must NOT be re-added to a tab by ensure — it is known.
    @Test func testEnsureDoesNotReactivateInactiveModule() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        var model = PanelTabsModel(tabs: [first], inactive: ["awake"])

        model.ensure(modules: ["timer", "awake", "clipboard"])

        #expect(model.tabs[0].moduleKeys == ["timer", "clipboard"])
        #expect((model.inactive) == (["awake"]), "awake stays inactive; only the unknown key lands on a tab")
    }

    // MARK: - addTab

    @Test func testAddTabAppendsEmptyTabAndReturnsItsID() {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "house", moduleKeys: ["timer"])])

        let newID = model.addTab(icon: "star")

        #expect((newID) != nil)
        #expect(model.tabs.count == 2)
        #expect(model.tabs.last?.id == newID)
        #expect(model.tabs.last?.icon == "star")
        #expect(model.tabs.last?.moduleKeys == [])
    }

    @Test func testAddTabReturnsNilAtCapAndLeavesModelUnchanged() {
        var model = PanelTabsModel(tabs: (0..<PanelTabsModel.maxTabs).map { PanelTab(icon: "tab\($0)", moduleKeys: []) })
        let before = model

        let result = model.addTab(icon: "extra")

        #expect((result) == nil)
        #expect(model == before)
    }

    // MARK: - deleteTab

    @Test func testDeleteTabAppendsItsModulesToTheSpaceOnItsLeft() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        let third = PanelTab(icon: "star", moduleKeys: ["clipboard"])
        var model = PanelTabsModel(tabs: [first, second, third])

        model.deleteTab(third.id)

        #expect(model.tabs.map(\.id) == [first.id, second.id])
        #expect((model.tabs[1].moduleKeys) == (["system", "clipboard"]), "the neighbour, not the first space")
        #expect(model.tabs[0].moduleKeys == ["timer"])
    }

    /// The modules keep the visibility they had: a space that goes away is not
    /// a reason to hide what was on it.
    @Test func testDeleteTabHidesNothing() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system", "clipboard"])
        var model = PanelTabsModel(tabs: [first, second], hidden: ["clipboard"])

        model.deleteTab(second.id)

        #expect(model.tabs[0].moduleKeys == ["timer", "system", "clipboard"])
        #expect(model.hidden == ["clipboard"])
    }

    @Test func testDeleteFirstTabParksItsModulesOnWhatIsNowTheFirst() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        var model = PanelTabsModel(tabs: [first, second])

        model.deleteTab(first.id)

        #expect(model.tabs.map(\.id) == [second.id])
        #expect(model.tabs[0].moduleKeys == ["system", "timer"])
        #expect(model.hidden == [])
    }

    @Test func testDeleteTabIsNoOpOnLastRemainingTab() {
        let only = PanelTab(icon: "house", moduleKeys: ["timer"])
        var model = PanelTabsModel(tabs: [only])

        model.deleteTab(only.id)

        #expect(model.tabs == [only])
    }

    @Test func testDeleteTabIsNoOpForUnknownID() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        var model = PanelTabsModel(tabs: [first, second])
        let before = model

        model.deleteTab(UUID())

        #expect(model == before)
    }

    // MARK: - moveTab

    @Test func testMoveTabReordersTabs() {
        let a = PanelTab(icon: "a", moduleKeys: [])
        let b = PanelTab(icon: "b", moduleKeys: [])
        let c = PanelTab(icon: "c", moduleKeys: [])
        var model = PanelTabsModel(tabs: [a, b, c])

        model.moveTab(from: 0, to: 2)

        #expect(model.tabs.map(\.id) == [b.id, c.id, a.id])
    }

    @Test func testMoveTabIsNoOpForOutOfRangeIndices() {
        let a = PanelTab(icon: "a", moduleKeys: [])
        let b = PanelTab(icon: "b", moduleKeys: [])
        var model = PanelTabsModel(tabs: [a, b])
        let before = model

        model.moveTab(from: -1, to: 1)
        model.moveTab(from: 0, to: 5)

        #expect(model == before)
    }

    // MARK: - setIcon

    @Test func testSetIconUpdatesMatchingTab() {
        let tab = PanelTab(icon: "house", moduleKeys: [])
        var model = PanelTabsModel(tabs: [tab])

        model.setIcon("star", tabID: tab.id)

        #expect(model.tabs[0].icon == "star")
    }

    @Test func testSetIconIsNoOpForUnknownTabID() {
        let tab = PanelTab(icon: "house", moduleKeys: [])
        var model = PanelTabsModel(tabs: [tab])

        model.setIcon("star", tabID: UUID())

        #expect(model.tabs[0].icon == "house")
    }

    // MARK: - move(module:)

    @Test func testMoveModuleRemovesFromSourceAndAppendsToTarget() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer", "awake"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        var model = PanelTabsModel(tabs: [first, second])

        model.move(module: "awake", toTab: second.id)

        #expect(model.tabs[0].moduleKeys == ["timer"])
        #expect(model.tabs[1].moduleKeys == ["system", "awake"])
    }

    @Test func testMoveModuleIsNoOpForUnknownModule() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        var model = PanelTabsModel(tabs: [first, second])
        let before = model

        model.move(module: "nonexistent", toTab: second.id)

        #expect(model == before)
    }

    @Test func testMoveModuleIsNoOpForUnknownTab() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        var model = PanelTabsModel(tabs: [first])
        let before = model

        model.move(module: "timer", toTab: UUID())

        #expect(model == before)
    }

    @Test func testMoveModuleAlreadyInDestinationTabLeavesSingleOccurrence() {
        let first = PanelTab(icon: "house", moduleKeys: ["awake"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["timer", "system"])
        var model = PanelTabsModel(tabs: [first, second])

        model.move(module: "timer", toTab: second.id)

        #expect(model.tabs[0].moduleKeys == ["awake"])
        #expect(model.tabs[1].moduleKeys == ["system", "timer"])
    }

    // MARK: - reorder

    @Test func testReorderMovesModuleWithinTab() {
        let tab = PanelTab(icon: "house", moduleKeys: ["timer", "awake", "clipboard"])
        var model = PanelTabsModel(tabs: [tab])

        model.reorder(module: "timer", inTab: tab.id, to: 2)

        #expect(model.tabs[0].moduleKeys == ["awake", "clipboard", "timer"])
    }

    @Test func testReorderClampsTargetIndexToValidBounds() {
        let tab = PanelTab(icon: "house", moduleKeys: ["timer", "awake", "clipboard"])
        var model = PanelTabsModel(tabs: [tab])

        model.reorder(module: "clipboard", inTab: tab.id, to: -5)
        #expect(model.tabs[0].moduleKeys == ["clipboard", "timer", "awake"])

        model.reorder(module: "clipboard", inTab: tab.id, to: 999)
        #expect(model.tabs[0].moduleKeys == ["timer", "awake", "clipboard"])
    }

    @Test func testReorderIsNoOpForUnknownModuleOrTab() {
        let tab = PanelTab(icon: "house", moduleKeys: ["timer"])
        var model = PanelTabsModel(tabs: [tab])
        let before = model

        model.reorder(module: "nonexistent", inTab: tab.id, to: 0)
        model.reorder(module: "timer", inTab: UUID(), to: 0)

        #expect(model == before)
    }

    // MARK: - ensure

    @Test func testEnsureAppendsOnlyMissingKeysToFirstTab() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        var model = PanelTabsModel(tabs: [first, second])

        model.ensure(modules: ["timer", "system", "clipboard"])

        #expect(model.tabs[0].moduleKeys == ["timer", "clipboard"])
        #expect(model.tabs[1].moduleKeys == ["system"])
    }

    // The public init permits an empty model; ensure must not crash on tabs[0].
    @Test func testEnsureIsNoOpOnEmptyModel() {
        var model = PanelTabsModel(tabs: [])

        model.ensure(modules: ["timer", "system"])

        #expect(model.tabs.isEmpty)
        #expect(model.inactive == [])
    }

    // MARK: - applyDrop (settings-table drop resolver)

    @Test func testApplyDropMovesModuleToTabAtIndex() {
        let a = PanelTab(icon: "a", moduleKeys: ["timer", "awake"])
        let b = PanelTab(icon: "b", moduleKeys: ["system", "clipboard"])
        var model = PanelTabsModel(tabs: [a, b])

        model.applyDrop(module: "timer", toTab: b.id, at: 1)

        #expect(model.tabs[0].moduleKeys == ["awake"])
        #expect(model.tabs[1].moduleKeys == ["system", "timer", "clipboard"])
    }

    @Test func testApplyDropKeepsAHiddenModuleHidden() {
        let a = PanelTab(icon: "a", moduleKeys: ["timer", "awake"])
        let b = PanelTab(icon: "b", moduleKeys: ["clipboard", "convert"])
        var model = PanelTabsModel(tabs: [a, b])
        model.setHidden("timer", hidden: true)

        model.applyDrop(module: "timer", toTab: b.id, at: 1)

        #expect(model.tabs[0].moduleKeys == ["awake"])
        #expect(model.tabs[1].moduleKeys == ["clipboard", "timer", "convert"])
        #expect(model.isHidden("timer"))
    }

    @Test func testApplyDropAtFirstIndex() {
        let a = PanelTab(icon: "a", moduleKeys: ["timer"])
        let b = PanelTab(icon: "b", moduleKeys: ["system", "clipboard"])
        var model = PanelTabsModel(tabs: [a, b])

        model.applyDrop(module: "timer", toTab: b.id, at: 0)

        #expect(model.tabs[1].moduleKeys == ["timer", "system", "clipboard"])
    }

    @Test func testApplyDropAtLastIndexClamps() {
        let a = PanelTab(icon: "a", moduleKeys: ["timer"])
        let b = PanelTab(icon: "b", moduleKeys: ["system", "clipboard"])
        var model = PanelTabsModel(tabs: [a, b])

        model.applyDrop(module: "timer", toTab: b.id, at: 999)

        #expect(model.tabs[1].moduleKeys == ["system", "clipboard", "timer"])
    }

    // "awake" sits at index 1; dropping it back at index 1 (its own slot,
    // computed excluding itself) is a remove-then-insert that changes nothing.
    @Test func testApplyDropOntoOwnSlotIsNoOp() {
        let a = PanelTab(icon: "a", moduleKeys: ["timer", "awake", "clipboard"])
        var model = PanelTabsModel(tabs: [a])
        let before = model

        model.applyDrop(module: "awake", toTab: a.id, at: 1)

        #expect(model == before)
    }

    // MARK: - tabID(containing:)

    @Test func testTabIDContainingFindsOwningTab() {
        let first = PanelTab(icon: "house", moduleKeys: ["timer"])
        let second = PanelTab(icon: "gauge", moduleKeys: ["system"])
        let model = PanelTabsModel(tabs: [first, second])

        #expect(model.tabID(containing: "system") == second.id)
        #expect((model.tabID(containing: "nonexistent")) == nil)
    }

    // MARK: - encode/decode

    @Test func testEncodedDecodeRoundTrips() {
        let model = PanelTabsModel.migrate(moduleOrder: ["timer", "awake", "clipboard"])

        let raw = model.encoded()
        let decoded = PanelTabsModel.decode(raw)

        #expect(decoded == model)
    }

    @Test func testDecodeGarbageReturnsNil() {
        #expect((PanelTabsModel.decode("not json at all")) == nil)
        #expect((PanelTabsModel.decode("")) == nil)
    }

    // A model exactly at the cap (maxTabs) must decode; one tab over must not.
    @Test func testDecodeAcceptsMaxTabs() {
        let json = """
        {"tabs":[
            {"id":"11111111-1111-1111-1111-111111111111","icon":"a","moduleKeys":["m1"]},
            {"id":"22222222-2222-2222-2222-222222222222","icon":"b","moduleKeys":["m2"]},
            {"id":"33333333-3333-3333-3333-333333333333","icon":"c","moduleKeys":["m3"]},
            {"id":"44444444-4444-4444-4444-444444444444","icon":"d","moduleKeys":["m4"]}
        ]}
        """

        #expect((PanelTabsModel.decode(json)) != nil)
    }

    // Storage is UserDefaults, which a user can hand-edit, so well-formed
    // JSON that breaks the model's own invariants must not decode either.
    // Five tabs is now over the cap (maxTabs = 4) and must be rejected.
    @Test func testDecodeRejectsTooManyTabs() {
        let json = """
        {"tabs":[
            {"id":"11111111-1111-1111-1111-111111111111","icon":"a","moduleKeys":["m1"]},
            {"id":"22222222-2222-2222-2222-222222222222","icon":"b","moduleKeys":["m2"]},
            {"id":"33333333-3333-3333-3333-333333333333","icon":"c","moduleKeys":["m3"]},
            {"id":"44444444-4444-4444-4444-444444444444","icon":"d","moduleKeys":["m4"]},
            {"id":"55555555-5555-5555-5555-555555555555","icon":"e","moduleKeys":["m5"]}
        ]}
        """

        #expect((PanelTabsModel.decode(json)) == nil)
    }

    @Test func testDecodeRejectsDuplicateModuleKeyAcrossTabs() {
        let json = """
        {"tabs":[
            {"id":"11111111-1111-1111-1111-111111111111","icon":"house","moduleKeys":["timer"]},
            {"id":"22222222-2222-2222-2222-222222222222","icon":"gauge","moduleKeys":["timer"]}
        ]}
        """

        #expect((PanelTabsModel.decode(json)) == nil)
    }

    // MARK: - canonicalized (1.3.x → 1.4.0 layout, no opt-in)

    // The default upgrade: a 1.3.x board (post-`ensure`, so the new modules sit
    // active on the first tab) converges on the three canonical spaces, with the
    // tracker + to-dos VISIBLE together on the third — no banner, no opt-in.
    @Test func testCanonicalizedDefaultStateGivesFourSpacesWithToolsLast() {
        let model = PanelTabsModel(tabs: [
            PanelTab(icon: "house", moduleKeys: ["timer", "awake", "clipboard", "system", "tracker", "todos"])
        ])

        let c = model.canonicalized()

        #expect(c.tabs.count == 4)
        #expect(c.tabs[0].icon == "house")
        #expect(c.tabs[0].moduleKeys == ["timer", "awake", "clipboard"])
        #expect(c.tabs[1].icon == "display")
        #expect(c.tabs[1].moduleKeys == ["system", "speedtest", "torrent", "network"])
        #expect(c.tabs[2].icon == "clock")
        #expect(c.tabs[2].moduleKeys == ["tracker", "todos"])
        #expect(c.tabs[3].icon == "tray")
        #expect(c.tabs[3].moduleKeys == ["archive", "uninstall", "color"])
        #expect(c.inactive == [])
    }

    // The monitor a 1.3.x user had turned OFF stays inactive after the update; no
    // "display" space is created for it. The new tracker + to-dos still appear
    // together, visible, on the clock space (now the last one).
    @Test func testCanonicalizedKeepsInactiveMonitorHiddenAndStillShowsTrackerTodos() {
        let model = PanelTabsModel(
            tabs: [PanelTab(icon: "house", moduleKeys: ["timer", "clipboard", "tracker", "todos"])],
            inactive: ["system"]
        )

        let c = model.canonicalized()

        #expect((c.inactive) == (["system"]), "the monitor the user had off stays off")
        #expect(!(c.tabs.contains { $0.moduleKeys.contains("system") }), "no monitor row is created")
        // The reporting space still exists for the speed test and the torrents.
        #expect(c.tabs.count == 4)
        #expect(c.tabs[1].moduleKeys == ["speedtest", "torrent", "network"])
        #expect(c.tabs[2].icon == "clock")
        #expect((c.tabs[2].moduleKeys) == (["tracker", "todos"]), "the new modules are visible together")
        #expect(c.tabs.last?.icon == "tray")
    }

    // Canonicalization only rearranges what is ON a space — the inactive bucket
    // (its members AND their order) is returned untouched.
    @Test func testCanonicalizedLeavesInactiveBucketUntouched() {
        let model = PanelTabsModel(
            tabs: [PanelTab(icon: "house", moduleKeys: ["timer", "tracker", "todos"])],
            inactive: ["torrent", "convert"]
        )

        let c = model.canonicalized()

        #expect(c.inactive == ["torrent", "convert"])
    }

    // A user's own extra space dissolves: its active modules fold into space 1 in
    // first-seen order, scanning the existing spaces front to back.
    @Test func testCanonicalizedFoldsExtraSpacesIntoFirstInFirstSeenOrder() {
        let model = PanelTabsModel(tabs: [
            PanelTab(icon: "house", moduleKeys: ["timer"]),
            PanelTab(icon: "display", moduleKeys: ["system"]),
            PanelTab(icon: "clock", moduleKeys: ["tracker", "todos"]),
            PanelTab(icon: "star", moduleKeys: ["awake", "clipboard"])
        ])

        let c = model.canonicalized()

        #expect(c.tabs.count == 4)
        #expect(c.tabs[0].icon == "house")
        #expect(c.tabs[0].moduleKeys == ["timer", "awake", "clipboard"])
        #expect(c.tabs[1].moduleKeys == ["system", "speedtest", "torrent", "network"])
        #expect(c.tabs[2].moduleKeys == ["tracker", "todos"])
        #expect(c.tabs[3].moduleKeys == ["archive", "uninstall", "color"])
    }

    // Both time-management modules inactive → no clock space at all (their off
    // state is preserved), only the primary and, if active, the monitor space.
    @Test func testCanonicalizedDropsClockSpaceWhenTrackerAndTodosBothInactive() {
        let model = PanelTabsModel(
            tabs: [PanelTab(icon: "house", moduleKeys: ["timer", "system"])],
            inactive: ["tracker", "todos"]
        )

        let c = model.canonicalized()

        #expect(c.tabs.count == 3)
        #expect(c.tabs[0].moduleKeys == ["timer"])
        #expect(c.tabs[1].moduleKeys == ["system", "speedtest", "torrent", "network"])
        #expect(c.tabs[2].moduleKeys == ["archive", "uninstall", "color"])
        #expect(!(c.tabs.contains { $0.moduleKeys.contains("tracker") || $0.moduleKeys.contains("todos") }))
        #expect(c.inactive == ["tracker", "todos"])
    }

    // Fresh install unchanged: a freshly migrated model already has the canonical
    // shape, so canonicalizing it changes nothing structural, and a second pass is
    // stable (idempotent).
    @Test func testCanonicalizedIsIdempotentOnFreshMigrate() {
        let fresh = PanelTabsModel.migrate(moduleOrder: ["timer", "awake", "clipboard"])

        let once = fresh.canonicalized()
        #expect(once.tabs.map(\.icon) == fresh.tabs.map(\.icon))
        #expect(once.tabs.map(\.moduleKeys) == fresh.tabs.map(\.moduleKeys))
        #expect(once.inactive == fresh.inactive)

        let twice = once.canonicalized()
        #expect(twice.tabs.map(\.moduleKeys) == once.tabs.map(\.moduleKeys))
    }

    // Defensive: a caller-built empty model has no first-tab icon to keep, so
    // canonicalization is a no-op rather than a crash.
    @Test func testCanonicalizedIsNoOpOnEmptyModel() {
        let model = PanelTabsModel(tabs: [])

        #expect(model.canonicalized() == model)
    }

    // MARK: - Forgetting a module that no longer exists

    @Test func testRemovingAModuleTakesItOffItsTab() {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "a", moduleKeys: ["timer", "apps:x"])])
        model.remove(module: "apps:x")
        #expect(model.tabs[0].moduleKeys == ["timer"])
        #expect(model.inactive.isEmpty, "a deleted module is gone, not hidden")
    }

    @Test func testRemovingAHiddenModuleEmptiesItOutOfTheBucket() {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "a", moduleKeys: ["timer"])],
                                   inactive: ["apps:x"])
        model.remove(module: "apps:x")
        #expect(model.inactive.isEmpty)
        #expect(model.tabs[0].moduleKeys == ["timer"])
    }

    @Test func testRemovingAnUnknownModuleChangesNothing() {
        let original = PanelTabsModel(tabs: [PanelTab(icon: "a", moduleKeys: ["timer"])])
        var model = original
        model.remove(module: "apps:missing")
        #expect(model == original)
    }

    @Test func testAModuleTheModelHasNeverSeenIsNotPlacedUntilItIsIntroduced() {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "a", moduleKeys: ["timer"]),
                                          PanelTab(icon: "b", moduleKeys: [])])
        let second = model.tabs[1].id
        model.move(module: "apps:new", toTab: second)
        #expect(model.tabs[1].moduleKeys.isEmpty, "placing an unknown module is a no-op")

        model.ensure(modules: ["apps:new"])
        model.move(module: "apps:new", toTab: second)
        #expect(model.tabs[1].moduleKeys == ["apps:new"])
        #expect((model.tabs[0].moduleKeys) == (["timer"]), "and it leaves the first tab as it was")
    }

    // MARK: - hidden

    @Test func testInactiveBucketBecomesHiddenOnTheFirstSpace() {
        var model = PanelTabsModel(
            tabs: [PanelTab(icon: "house", moduleKeys: ["timer", "awake"])],
            inactive: ["color", "ocr"]
        )
        model.liftInactiveIntoHidden()

        #expect(model.inactive.isEmpty)
        #expect(model.tabs[0].moduleKeys == ["timer", "awake", "color", "ocr"])
        #expect(model.hidden == ["color", "ocr"])
        #expect(!(model.isHidden("timer")))
    }

    @Test func testHidingKeepsTheModuleOnItsSpace() {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "house", moduleKeys: ["timer"])])
        model.setHidden("timer", hidden: true)

        #expect(model.tabs[0].moduleKeys == ["timer"])
        #expect(model.isHidden("timer"))

        model.setHidden("timer", hidden: false)
        #expect(!(model.isHidden("timer")))
    }

    @Test func testHiddenSurvivesEncoding() throws {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "house", moduleKeys: ["timer", "color"])])
        model.setHidden("color", hidden: true)

        let restored = try #require(PanelTabsModel.decode(model.encoded()))
        #expect(restored.hidden == ["color"])
    }

    @Test func testModelsSavedBeforeHiddenExistedStillDecode() throws {
        let raw = """
        {"tabs":[{"id":"\(UUID().uuidString)","icon":"house","moduleKeys":["timer"]}],"inactive":["color"]}
        """
        let model = try #require(PanelTabsModel.decode(raw))

        #expect(model.hidden.isEmpty)
        #expect(model.inactive == ["color"])
    }

    @Test func testHiddenModulesMustExistSomewhereInTheModel() {
        let raw = """
        {"tabs":[{"id":"\(UUID().uuidString)","icon":"house","moduleKeys":["timer"]}],"hidden":["ocr"]}
        """
        #expect((PanelTabsModel.decode(raw)) == nil, "a hidden module that sits nowhere is not a valid model")
    }

    @Test func testRemovingAModuleForgetsThatItWasHidden() {
        var model = PanelTabsModel(tabs: [PanelTab(icon: "house", moduleKeys: ["apps:one"])])
        model.setHidden("apps:one", hidden: true)
        model.remove(module: "apps:one")

        #expect(model.hidden.isEmpty)
    }
}

// MARK: - Position memory (stage 2)

@Suite(.serialized)
final class PanelTabsPlacementMemoryTests {

    private func makeModel() -> PanelTabsModel {
        PanelTabsModel(tabs: [
            PanelTab(icon: "house", moduleKeys: ["clipboard"]),
            PanelTab(icon: "clock", moduleKeys: ["todos"]),
        ], inactive: ["tracker"])
    }

    @Test func testRemoveCapturesPlacement() {
        var model = makeModel()
        model.remove(module: "todos")
        #expect(model.lastPlacement["todos"] == ModulePlacement(tabID: model.tabs[1].id, index: 0))
    }

    @Test func testRestorePutsModuleBackAtRememberedIndex() {
        var model = PanelTabsModel(tabs: [
            PanelTab(icon: "house", moduleKeys: ["clipboard"]),
            PanelTab(icon: "clock", moduleKeys: ["todos", "tracker"]),
        ])
        model.remove(module: "todos")                   // remembered index 0
        do { let _v = model.restoreToRememberedPlacement(module: "todos"); #expect(_v) }
        #expect(model.tabs[1].moduleKeys == ["todos", "tracker"])
        #expect((model.lastPlacement["todos"]) == nil)
    }

    @Test func testRestoreClampsIntoShrunkSpace() {
        var model = makeModel()
        model.move(module: "tracker", toTab: model.tabs[1].id)
        model.reorder(module: "todos", inTab: model.tabs[1].id, to: 1)  // tracker, todos — index 1
        model.remove(module: "todos")
        model.remove(module: "tracker")                                 // space is now empty
        do { let _v = model.restoreToRememberedPlacement(module: "todos"); #expect(_v) }
        #expect(model.tabs[1].moduleKeys == ["todos"])             // clamped to 0, no crash
    }

    @Test func testRestoreFallsBackToFirstSpaceWhenRememberedSpaceIsGone() {
        var model = makeModel()
        let clockID = model.tabs[1].id
        model.remove(module: "todos")              // remembers clock space
        model.deleteTab(clockID)                   // clock space dissolves
        do { let _v = model.restoreToRememberedPlacement(module: "todos"); #expect(_v) }
        #expect(model.tabs[0].moduleKeys.contains("todos"))
    }

    @Test func testRestoreWithoutMemoryReturnsFalse() {
        var model = makeModel()
        do { let _v = !(model.restoreToRememberedPlacement(module: "color")); #expect(_v) }
    }

    @Test func testExplicitMoveClearsMemory() {
        var model = makeModel()
        model.remove(module: "todos")
        model.inactive.append("todos")   // back in the catalog, off the spatial view
        model.move(module: "todos", toTab: model.tabs[0].id)
        #expect((model.lastPlacement["todos"]) == nil)
    }

    @Test func testMemoryRoundTripsThroughEncoding() {
        var model = makeModel()
        model.remove(module: "todos")
        let decoded = PanelTabsModel.decode(model.encoded())
        #expect(decoded?.lastPlacement == model.lastPlacement)
    }

    @Test func testLegacyEncodingWithoutMemoryDecodes() throws {
        // Models saved before lastPlacement existed must still load.
        var model = makeModel()
        model.remove(module: "todos")
        var object = try #require(JSONSerialization.jsonObject(with: Data(model.encoded().utf8)) as? [String: Any])
        #expect((object.removeValue(forKey: "lastPlacement")) != nil)
        let stripped = try #require(String(data: JSONSerialization.data(withJSONObject: object), encoding: .utf8))
        #expect((PanelTabsModel.decode(stripped)) != nil)
    }
}

// MARK: - Visible-coordinate drops and tap-to-add (stage 3)

@Suite(.serialized)
final class PanelTabsVisibleDropTests {

    private func makeModel() -> PanelTabsModel {
        PanelTabsModel(tabs: [PanelTab(icon: "house", moduleKeys: ["a", "b", "c", "d"])])
    }

    @Test func testVisibleKeysSkipHidden() {
        var model = makeModel()
        model.setHidden("b", hidden: true)
        #expect(model.visibleKeys(inTab: model.tabs[0].id) == ["a", "c", "d"])
    }

    @Test func testDropAtVisibleEndLandsBeforeTrailingHidden() {
        var model = makeModel()
        model.setHidden("d", hidden: true)   // a b c [d-hidden]
        model.move(module: "x", toTab: model.tabs[0].id)  // pretend x was placed then remove for the drop test
        model.remove(module: "x")
        model.inactive.append("x")
        model.applyDropAtVisibleIndex(module: "x", toTab: model.tabs[0].id, visibleIndex: 3)
        #expect(model.tabs[0].moduleKeys == ["a", "b", "c", "x", "d"])
    }

    @Test func testDropAtVisibleIndexZeroSkipsLeadingHidden() {
        var model = makeModel()
        model.setHidden("a", hidden: true)   // [a-hidden] b c d
        model.inactive.append("x")
        model.applyDropAtVisibleIndex(module: "x", toTab: model.tabs[0].id, visibleIndex: 0)
        #expect(model.tabs[0].moduleKeys == ["a", "x", "b", "c", "d"])
    }

    @Test func testDropBetweenVisibleKeysAccountsForInterleavedHidden() {
        var model = makeModel()
        model.setHidden("b", hidden: true)   // a [b-hidden] c d — visible: a c d
        model.inactive.append("x")
        // Drop at visible index 1 = between a and c in visible terms
        model.applyDropAtVisibleIndex(module: "x", toTab: model.tabs[0].id, visibleIndex: 1)
        #expect(model.tabs[0].moduleKeys == ["a", "b", "x", "c", "d"])
    }

    @Test func testDropRepositionWithinSameColumn() {
        var model = makeModel()
        model.applyDropAtVisibleIndex(module: "a", toTab: model.tabs[0].id, visibleIndex: 2)
        // removing "a" first: b c d, insert at visible index 2 → b c a d
        #expect(model.tabs[0].moduleKeys == ["b", "c", "a", "d"])
    }

    @Test func testPlaceRestoringMemoryUsesMemoryWhenPresent() {
        var model = makeModel()
        model.remove(module: "b")   // memory: tab0 index 1
        do { let _v = model.placeRestoringMemory(module: "b"); #expect(_v) }
        #expect(model.tabs[0].moduleKeys == ["a", "b", "c", "d"])
    }

    @Test func testPlaceRestoringMemoryAppendsToFirstSpaceWithoutMemory() {
        var model = makeModel()
        model.inactive.append("x")
        do { let _v = model.placeRestoringMemory(module: "x"); #expect(_v) }
        #expect(model.tabs[0].moduleKeys.last == "x")
    }

    @Test func testPlaceRestoringMemoryIsFalseWhenAlreadyPlaced() {
        var model = makeModel()
        do { let _v = !(model.placeRestoringMemory(module: "a")); #expect(_v) }
    }
}
