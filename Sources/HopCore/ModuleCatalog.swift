import Foundation

public struct SettingsModuleGroup: Equatable, Sendable {
    public let id: String
    public let modules: [String]
}

/// A key combination as Carbon stores it, spelled out so HopCore needs no Carbon import.
public struct ModuleCombo: Equatable, Hashable, Sendable {
    public static let control: UInt32 = 0x1000
    public static let option: UInt32 = 0x0800
    public static let shift: UInt32 = 0x0200
    public static let command: UInt32 = 0x0100

    public let keyCode: UInt32
    public let modifiers: UInt32

    public init(keyCode: UInt32, modifiers: UInt32) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }
}

/// One thing a hotkey can do: `defaultCombo` nil means nothing is claimed until the user picks one.
public struct ModuleAction: Equatable, Hashable, Sendable {
    public static let zonePrefix = "zone:"

    public let id: String
    public let storageKey: String
    public let hotKeyID: UInt32
    public let defaultCombo: ModuleCombo?

    public init(id: String, storageKey: String, hotKeyID: UInt32, defaultCombo: ModuleCombo? = nil) {
        self.id = id
        self.storageKey = storageKey
        self.hotKeyID = hotKeyID
        self.defaultCombo = defaultCombo
    }

    /// One of the window-manager's zones, which the whole set can be silenced by.
    public var isWindowZone: Bool { id.hasPrefix(Self.zonePrefix) }

    /// The zone's own name, for the view layer to draw it by.
    public var zoneName: String? {
        isWindowZone ? String(id.dropFirst(Self.zonePrefix.count)) : nil
    }
}

/// One module of the panel, as data: identity, how it ships, and what it can be
/// asked to do. A module has an "open" action only when pressing a key would
/// show something without the panel — a window of its own, or a change on
/// screen: the rest of the modules are read IN the panel, so a key for them
/// would only open the panel a key already opens.
public struct ModuleEntry: Equatable, Hashable, Sendable {
    public let id: String
    public let hiddenOnFirstRun: Bool
    /// The module's letter in the guide address; never reassigned.
    /// SPEC: hop-website/docs/guide-code.md
    public let guideLetter: String
    public let actions: [ModuleAction]

    public init(id: String, hiddenOnFirstRun: Bool = false, guideLetter: String, actions: [ModuleAction]) {
        self.id = id
        self.hiddenOnFirstRun = hiddenOnFirstRun
        self.guideLetter = guideLetter
        self.actions = actions
    }

    /// The action that shows the module, when it has one.
    public var openAction: ModuleAction? { actions.first { $0.id == "open" } }
}

/// SPEC: docs/spec.md — "Settings window", the one list of modules.
public enum ModuleCatalog {
    private static let controlOption = ModuleCombo.control | ModuleCombo.option

    public static let panelAction = ModuleAction(
        id: "panel", storageKey: "hotkey_panel", hotKeyID: 1,
        defaultCombo: ModuleCombo(keyCode: 4, modifiers: controlOption)
    )

    /// The drawing layer's second key: it hands the screen back and takes it
    /// again, so the windows underneath can be worked with without closing the
    /// layer. ⌃⌥P out of the box — the letters of the modules and of the
    /// window zones were all spoken for. It is claimed ONLY while the layer is
    /// up: a key that does nothing on ninety-nine screens out of a hundred has
    /// no business holding a combination away from every other app.
    /// SPEC: docs/spec.md — "Draw over the screen".
    public static let annotatePassAction = ModuleAction(
        id: "pass", storageKey: "hotkey_annotate_pass", hotKeyID: 35,
        defaultCombo: ModuleCombo(keyCode: 35, modifiers: controlOption)
    )

    /// The prompter's keys for the text itself: play or pause, faster,
    /// slower. Like the drawing layer's mode key they are claimed ONLY while
    /// the prompter is open in full, so a closed prompter takes ⌃⌥Space, ⌃⌥=
    /// and ⌃⌥− from no one. SPEC: docs/spec.md — "Prompter".
    public static let prompterPlayAction = ModuleAction(
        id: "play", storageKey: "hotkey_prompter_play", hotKeyID: 41,
        defaultCombo: ModuleCombo(keyCode: 49, modifiers: controlOption)
    )
    public static let prompterFasterAction = ModuleAction(
        id: "faster", storageKey: "hotkey_prompter_faster", hotKeyID: 42,
        defaultCombo: ModuleCombo(keyCode: 24, modifiers: controlOption)
    )
    public static let prompterSlowerAction = ModuleAction(
        id: "slower", storageKey: "hotkey_prompter_slower", hotKeyID: 43,
        defaultCombo: ModuleCombo(keyCode: 27, modifiers: controlOption)
    )
    public static let prompterExpandedActions: Set<ModuleAction> = [
        prompterPlayAction, prompterFasterAction, prompterSlowerAction,
    ]

    public static let modules: [ModuleEntry] = [
        ModuleEntry(id: "awake", guideLetter: "a", actions: [
            ModuleAction(id: "open", storageKey: "hotkey_awake", hotKeyID: 3,
                         defaultCombo: ModuleCombo(keyCode: 0, modifiers: controlOption)),
        ]),
        ModuleEntry(id: "vpn", hiddenOnFirstRun: true, guideLetter: "n", actions: []),
        ModuleEntry(id: "keyboard", guideLetter: "k", actions: [
            ModuleAction(id: "open", storageKey: "hotkey_keyboardLock", hotKeyID: 6,
                         defaultCombo: ModuleCombo(keyCode: 40, modifiers: controlOption)),
        ]),
        ModuleEntry(id: "todos", guideLetter: "l", actions: []),
        ModuleEntry(id: "torrent", guideLetter: "d", actions: []),
    ]

    public static let zoneActions: [ModuleAction] = []

    public static let defaultModuleOrder = "awake,vpn,keyboard,todos,torrent"

    public static let modulesWithSettings: Set<String> = [
        "awake", "todos", "vpn", "torrent",
    ]

    public static func hasSettings(_ id: String) -> Bool {
        modulesWithSettings.contains(id)
    }

    public static let needsScreenRecording: Set<String> = []

    /// The onboarding's screens, each carrying the name of the string that
    /// titles it. "apps" is not a module until a grid exists, so it rides along
    /// as an id the catalog does not carry.
    /// SPEC: docs/spec.md — "Onboarding".
    public struct OnboardingGroup: Equatable, Sendable {
        public let titleID: String
        public let modules: [String]

        public init(titleID: String, modules: [String]) {
            self.titleID = titleID
            self.modules = modules
        }
    }

    public static let onboardingGroups: [OnboardingGroup] = [
        OnboardingGroup(titleID: "onbGroupTime", modules: ["todos"]),
        OnboardingGroup(titleID: "onbGroupMac", modules: ["awake", "keyboard"]),
        OnboardingGroup(titleID: "onbGroupNetwork", modules: ["vpn", "torrent"]),
    ]

    public static func settingsGroups(in order: [String]) -> [SettingsModuleGroup] {
        let groups: [SettingsModuleGroup] = [
            .init(id: "time", modules: ["todos"]),
            .init(id: "system", modules: ["awake", "keyboard"]),
            .init(id: "network", modules: ["vpn", "torrent"]),
        ]
        return groups.map { group in
            SettingsModuleGroup(id: group.id, modules: group.modules.sorted {
                (order.firstIndex(of: $0) ?? order.count) < (order.firstIndex(of: $1) ?? order.count)
            })
        }
    }

    public static func module(_ id: String) -> ModuleEntry? {
        modules.first { $0.id == id }
    }

    /// The "open" action of one module, or nil when no such module exists.
    public static func open(_ id: String) -> ModuleAction? {
        module(id)?.openAction
    }

    /// Every action the app can register, the panel's own included.
    public static var allActions: [ModuleAction] {
        [panelAction] + modules.flatMap(\.actions)
    }

    public static var allIDs: [String] { modules.map(\.id) }

    /// The `?m=` code the guide address takes: one letter per module the user
    /// still sees, in catalog order. SPEC: hop-website/docs/guide-code.md
    public static func guideCode(shown: Set<String>) -> String {
        modules.filter { shown.contains($0.id) }.map(\.guideLetter).joined()
    }
}
