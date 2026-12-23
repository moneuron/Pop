import AppKit
import SwiftUI
import HopCore

/// Dev mode: `Hop --snapshot out.png` renders the panel to a PNG and exits.
/// Lets us look at the design without clicking the menu bar.
@MainActor
enum Snapshot {
    /// true during a dev render: ImageRenderer can't handle ScrollView,
    /// standalone screens are drawn without scrolling
    static var active = false

    /// `--onboarding-summary [N]` renders the wizard's summary screen, as if
    /// "skip" was pressed on step N (default: the first module screen).
    static var wantsOnboardingSummary: Bool {
        active && CommandLine.arguments.contains("--onboarding-summary")
    }

    static var onboardingSummaryReturnIndex: Int {
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--onboarding-summary"), args.count > i + 1,
           let n = Int(args[i + 1]) { return n }
        return 3
    }

    /// Which settings page a render opens on: "--settings-section <id>", plus
    /// the two shorthands the screenshot script has always used. Snapshots only —
    /// the live app opens on "general" unless something asks for a page.
    static var settingsSectionForRender: String {
        guard active else { return "general" }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--settings-section"), args.count > i + 1 { return args[i + 1] }
        if args.contains("--news") { return "updates" }
        if args.contains("--permissions") { return "permissions" }
        return "general"
    }

    /// Which program the automation page's picker shows in a render:
    /// "--automation-agent <AgentClient raw value>". Snapshots only — the live
    /// page remembers the user's last choice.
    static var automationAgentForRender: String? {
        guard active else { return nil }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--automation-agent"), args.count > i + 1 { return args[i + 1] }
        return nil
    }

    /// What the settings window's own search field holds in a render:
    /// "--settings-query <text>". Snapshots only — the live window opens with
    /// the field empty.
    static var settingsQueryForRender: String {
        guard active else { return "" }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--settings-query"), args.count > i + 1 { return args[i + 1] }
        return ""
    }

    static func runIfRequested() {
        let args = CommandLine.arguments

        // Render the status bar icons in all states — a visual check of the
        // corner-badge system (both colour and monochrome).
        if let i = args.firstIndex(of: "--menubar-icons"), args.count > i + 1 {
            active = true // suppress the dev "D" so the badges are seen clean
            let variants: [(String, IconState)] = [
                ("idle", IconState()),
                ("output-mixer", IconState(outputMix: true)),
                ("input-mixer", IconState(inputMix: true)),
                ("both-mixers", IconState(outputMix: true, inputMix: true)),
                ("both-mixers+all", IconState(engine: .running, tracking: true, noSleep: true, lid: true,
                    alertSteady: true, reminderUnseen: true, outputMix: true, inputMix: true, vpn: .up, torrentDown: true, torrentUp: true)),
                ("app-audio+vpn", IconState(outputMix: true, vpn: .up)),
                ("app-audio+torrent", IconState(outputMix: true, torrentDown: true)),
                ("engine", IconState(engine: .running)),
                ("task", IconState(tracking: true)),
                ("engine+task", IconState(engine: .running, tracking: true)),
                ("no-sleep", IconState(noSleep: true)),
                ("lid", IconState(lid: true)),
                ("no-sleep+lid", IconState(noSleep: true, lid: true)),
                ("alert", IconState(alertSteady: true)),
                ("vpn", IconState(vpn: .up)),
                ("vpn-stalled", IconState(vpn: .stalled)),
                ("no-sleep+vpn", IconState(noSleep: true, vpn: .up)),
                ("reminder+vpn", IconState(reminderUnseen: true, vpn: .up)),
                ("torrent-down", IconState(torrentDown: true)),
                ("vpn+torrent-down", IconState(vpn: .up, torrentDown: true)),
                ("vpn+torrent-both", IconState(vpn: .up, torrentDown: true, torrentUp: true)),
                ("vpn-stalled+torrent-both", IconState(vpn: .stalled, torrentDown: true, torrentUp: true)),
                ("torrent-both", IconState(torrentDown: true, torrentUp: true)),
                ("no-sleep+lid+engine", IconState(engine: .running, noSleep: true, lid: true)),
                ("worst", IconState(engine: .running, tracking: true, noSleep: true, lid: true,
                                    alertSteady: true, torrentDown: true, torrentUp: true)),
                ("worst+vpn", IconState(engine: .running, tracking: true, noSleep: true, lid: true,
                                        alertSteady: true, vpn: .up,
                                        torrentDown: true, torrentUp: true)),
            ]
            let iconDark = !args.contains("--menubar-icons-light")
            let markDev = args.contains("--menubar-dev-mark")
            let labelInk = iconDark ? NSColor.white : NSColor.black
            let rowH: CGFloat = 26
            // optional version stamp (short commit hash + timestamp) in a bottom
            // strip, so a saved sheet always says which build produced it. Passed in
            // via HOP_MENUBAR_LABEL — computed by the caller, since the binary has no
            // baked-in git hash.
            let stamp = ProcessInfo.processInfo.environment["HOP_MENUBAR_LABEL"]
            let stampH: CGFloat = stamp == nil ? 0 : 14
            // two columns: coloured (dark bar) on the left, monochrome on the right
            let canvas = NSImage(size: NSSize(width: 340, height: CGFloat(variants.count) * rowH + stampH))
            canvas.lockFocus()
            NSColor(white: iconDark ? 0.1 : 0.94, alpha: 1).setFill()
            NSRect(origin: .zero, size: canvas.size).fill()
            if let stamp {
                NSAttributedString(string: stamp, attributes: [
                    .font: NSFont.monospacedSystemFont(ofSize: 8, weight: .regular),
                    .foregroundColor: labelInk.withAlphaComponent(0.4),
                ]).draw(at: NSPoint(x: 8, y: 3))
            }
            for (index, v) in variants.enumerated() {
                let y = canvas.size.height - CGFloat(index + 1) * rowH + 4
                var colored = v.1; colored.colored = true
                var mono = v.1; mono.colored = false
                MenuBarIcon.compose(IconBadges.compose(colored), dark: iconDark, markDev: markDev)
                    .draw(at: NSPoint(x: 8, y: y), from: .zero, operation: .sourceOver, fraction: 1)
                MenuBarIcon.compose(IconBadges.compose(mono), dark: iconDark, markDev: markDev)
                    .draw(at: NSPoint(x: 200, y: y), from: .zero, operation: .sourceOver, fraction: 1)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedSystemFont(ofSize: 9, weight: .regular),
                    .foregroundColor: labelInk.withAlphaComponent(0.6),
                ]
                NSAttributedString(string: v.0, attributes: attrs)
                    .draw(at: NSPoint(x: MenuBarIcon.canvasSize(for: IconComposition(outputMix: true, inputMix: true)).width + 16, y: y + 3))
            }
            canvas.unlockFocus()
            if let tiff = canvas.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: args[i + 1]))
            }
            exit(0)
        }

        // `Hop --icons-check` names every tab symbol this system cannot draw.
        if args.contains("--icons-check") {
            let missing = IconCatalog.missing()
            print(missing.isEmpty
                  ? "icons: every tab symbol resolves"
                  : "icons missing:\n" + missing.joined(separator: "\n"))
            exit(missing.isEmpty ? 0 : 1)
        }

        if args.contains("--l10n-check") {
            let missing = L10n.missingKeys()
            let hanging = L10n.hangingWords()
            print(missing.isEmpty ? "l10n: all translations present" : "l10n missing:\n" + missing.joined(separator: "\n"))
            let chords = L10n.brokenChords()
            let strays = L10n.strayMarks()
            let backwards = L10n.backwardsLines()
            let places = L10n.mismatchedSubstitutions()
            print(hanging.isEmpty ? "l10n: no word hangs at the end of a line"
                                  : "l10n hanging words:\n" + hanging.joined(separator: "\n"))
            print(chords.isEmpty ? "l10n: every key chord holds together"
                                 : "l10n broken chords:\n" + chords.joined(separator: "\n"))
            print(strays.isEmpty ? "l10n: every invisible mark belongs and has work to do"
                                 : "l10n stray marks:\n" + strays.joined(separator: "\n"))
            print(backwards.isEmpty ? "l10n: every right-to-left line opens right to left"
                                    : "l10n backwards lines:\n" + backwards.joined(separator: "\n"))
            print(places.isEmpty ? "l10n: every translation carries the same substitutions"
                                 : "l10n substitutions:\n" + places.joined(separator: "\n"))
            exit(missing.isEmpty && hanging.isEmpty && chords.isEmpty && strays.isEmpty
                 && backwards.isEmpty && places.isEmpty ? 0 : 1)
        }

        guard let i = args.firstIndex(of: "--snapshot"), args.count > i + 1 else { return }
        let url = URL(fileURLWithPath: args[i + 1])
        active = true

        // language and theme for checking localization/layout: --lang de --theme light
        if let li = args.firstIndex(of: "--lang"), args.count > li + 1 {
            UserDefaults.standard.set(args[li + 1], forKey: SettingsKey.appLanguage)
        }
        if let ti = args.firstIndex(of: "--theme"), args.count > ti + 1 {
            UserDefaults.standard.set(args[ti + 1], forKey: Theme.themeKey)
            Theme.systemDark = args[ti + 1] != "light"
        }

        // The screenshot locale — drives every localized demo string below
        // (clipboard long text, tracker/to-do demo content). English by default.
        let demoLang = args.firstIndex(of: "--lang").flatMap { i in
            args.count > i + 1 ? args[i + 1] : nil
        } ?? "en"

        // Clean module layout per render: snapshots share the dev bundle's
        // UserDefaults, and visibility is membership now (the inactive bucket).
        // Clear the persisted spaces + the one-shot migration flags + the legacy
        // toggles so `loadTabs` migrates fresh from the keys THIS run sets
        // (below, e.g. --torrents), instead of decoding a prior render's layout.
        for key in [SettingsKey.panelTabs, SettingsKey.moduleVisibilityMigrated,
                    SettingsKey.trackerTabSeeded, SettingsKey.todosSeeded,
                    SettingsKey.canonicalLayoutSeeded, SettingsKey.optInModulesSeeded,
                    SettingsKey.optInModulesSeeded170,
                    "moduleOrder",
                    "showTimerModule", "showAwakeModule", "showClipboardModule",
                    "showConvertModule", "showWindowsModule", "showSpeedtestModule",
                    "showSystemModule", "showTrackerModule", "showTorrentModule"] {
            UserDefaults.standard.removeObject(forKey: key)
        }

        let moduleKeys = [
            "awake": "showAwakeModule",
            "torrent": "showTorrentModule",
        ]

        let onlyModule: String? = args.firstIndex(of: "--only").flatMap {
            args.count > $0 + 1 ? args[$0 + 1] : nil
        }
        if let onlyModule {
            for (id, key) in moduleKeys where id != onlyModule {
                UserDefaults.standard.set(false, forKey: key)
            }
        }

        let wantsOverview = args.contains("--overview")
        let wantsKeyboard = args.contains("--keyboard")

        // --torrents: isolate the torrent module (hide the others) so its state
        // renders on its own. Variants: --torrents-collapsed folds the list to the
        // header, --torrents-empty renders the empty add-card (no rows injected),
        // --torrents-firstrun forces the one-time default-handler banner back on,
        // --torrents-states adds the files-removed and re-checking rows (design review; the plain
        // --torrents render stays clean for the landing screenshots).
        let wantsTorrents = args.contains("--torrents")
            || args.contains("--torrents-collapsed")
            || args.contains("--torrents-empty")
            || args.contains("--torrents-firstrun")
            || args.contains("--torrents-states")
            || args.contains("--torrents-remove")
        if wantsTorrents {
            for key in ["showTimerModule", "showAwakeModule", "showClipboardModule",
                        "showConvertModule", "showWindowsModule", "showSpeedtestModule"] {
                UserDefaults.standard.set(false, forKey: key)
            }
            UserDefaults.standard.set(true, forKey: "showTorrentModule")
            UserDefaults.standard.set("torrent", forKey: "moduleOrder")
            // Reset the persisted keys explicitly — snapshot runs share the dev
            // bundle's UserDefaults, so a prior variant must not leak in.
            UserDefaults.standard.set(args.contains("--torrents-collapsed"), forKey: "torrentCollapsed")
            UserDefaults.standard.set(true, forKey: TorrentController.showWhenEmptyKey)
            // Default to "already prompted" (banner hidden) so the plain empty/list
            // renders stay clean; --torrents-firstrun flips it back to unprompted.
            UserDefaults.standard.set(!args.contains("--torrents-firstrun"), forKey: "torrentDefaultHandlerPrompted")
        }

        let model = AppModel()
        if wantsTorrents, !args.contains("--torrents-empty") {
            model.torrent.loadDemo(demoTorrents(includeMissing: args.contains("--torrents-states")))
            if args.contains("--torrents-remove") {
                TorrentView.stagedRemove = ("1", "2#1")
                model.torrent.toggleExpanded("2")
            }
        }
        if args.contains("--tasks") {
            for item in model.todos.list.items { model.todos.delete(item.id) }
            let content = demoTasks(lang: demoLang)
            for text in content.todos { model.todos.add(text: text) }
            let todoIDs = model.todos.list.items.map(\.id)
            if let first = todoIDs.first { model.todos.toggle(first) }
            if todoIDs.count >= 3 {
                model.todos.setNote(todoIDs[1], to: content.tasks.first ?? "")
                model.todos.setImportant(todoIDs[2], true)
                var when = DateComponents()
                when.year = 2026; when.month = 7; when.day = 28
                when.hour = 15; when.minute = 0
                if let date = Calendar.current.date(from: when) {
                    model.todos.setReminder(todoIDs[2], at: date, repeatDays: [])
                }
            }
        }
        if args.contains("--awake") {
            model.keepAwake.activate(KeepAwakeController.options[1]) // 30 minutes
        }
        if wantsKeyboard || onlyModule != nil || wantsOverview {
            var keep: Set<String> = []
            if wantsOverview {
                keep = ["awake", "vpn", "keyboard", "todos", "torrent"]
            }
            if wantsKeyboard { keep.insert("keyboard") }
            if let onlyModule { keep.insert(onlyModule) }
            for key in ["awake", "vpn", "keyboard", "todos", "torrent"] {
                if keep.contains(key) {
                    PanelView.activateStoredModule(key)
                } else {
                    PanelView.deactivateStoredModule(key)
                }
            }
        }

        var initial = PanelView.InitialScreen.firstSpace
        if let onlyModule {
            initial = .spaceContaining(onlyModule)
        } else if wantsKeyboard {
            initial = .spaceContaining("keyboard")
        }
        if args.contains("--tasks") {
            initial = .spaceContaining("todos")
        }
        if wantsTorrents {
            initial = .spaceContaining("torrent")
        }
        let content: AnyView
        if args.contains("--window-settings") || args.contains("--settings")
            || args.contains("--about") || args.contains("--permissions") {
            content = AnyView(PanelView(standaloneSettings: true).environmentObject(model))
        } else if args.contains("--torrent-addsheet") {
            content = AnyView(TorrentAddSheet(source: .link("magnet:?xt=urn:btih:demo"), torrent: model.torrent) {})
        } else if args.contains("--palette") {
            let paletteModel = CommandPaletteModel()
            paletteModel.reload(lang: L10n.current)
            if let i = args.firstIndex(of: "--palette-query"), args.count > i + 1 {
                paletteModel.query = args[i + 1]
            }
            content = AnyView(CommandPaletteView(model: paletteModel, lang: L10n.current,
                                                 choose: { _ in }, preview: true)
                .frame(width: 560, height: 400))
        } else if args.contains("--onboarding") {
            UserDefaults.standard.set(OnboardStep.sequenceVersion, forKey: "onboardingSequenceVersion")
            if let i = args.firstIndex(of: "--onboarding-step"), args.count > i + 1,
               let step = Int(args[i + 1]) {
                UserDefaults.standard.set(step, forKey: SettingsKey.onboardingStep)
            }
            var height: CGFloat = 700
            if let i = args.firstIndex(of: "--height"), args.count > i + 1,
               let h = Double(args[i + 1]) {
                height = h
            }
            if args.contains("--onboarding-summary") {
                for module in ModuleCatalog.modules { PanelView.activateStoredModule(module.id) }
                if let i = args.firstIndex(of: "--onboarding-off"), args.count > i + 1 {
                    PanelView.deactivateStoredModule(args[i + 1])
                }
            }
            content = AnyView(
                OnboardingView(updater: model.updater, finish: {})
                    .frame(width: 880, height: height)
                    .background(Theme.panelBackground)
            )
        } else {
            content = AnyView(PanelView(initial: initial).environmentObject(model))
        }
        // Same direction the real windows get, so `--lang ar` renders a
        // right-to-left panel instead of Arabic text in a left-to-right shell.
        let renderer = ImageRenderer(content: content.hopLayoutDirection())
        renderer.scale = 2

        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:])
        else {
            fputs("snapshot render failed\n", stderr)
            exit(1)
        }
        try? png.write(to: url)
        exit(0)
    }

    /// Localized tracker + to-do demo content for the `--tasks` snapshot (three
    /// tasks, three to-dos) — one of the sanctioned per-locale screenshot string
    /// sites. Covers ALL fifteen app locales: these flat-list modules are flagship
    /// 1.4.0 surfaces shown in per-locale marketing screenshots, so an English
    /// fallback here would be visible. English stays the defensive default. The
    /// staged totals/active/done state is applied by the caller, not here.
    /// A believable recognition result for the marketing shot: a few lines of a
    /// receipt-like text, in the screenshot's own language.
    static func demoRecognizedText(lang: String) -> String {
        switch lang {
        case "ru":
            return "конференция «дизайн-системы»\n12 сентября, 10:00\nул. Рочдельская, 15, стр. 17\nбилет №A-2416 · место 12"
        case "de":
            return "konferenz «design-systeme»\n12. september, 10:00\nrochdelskaja 15, haus 17\nticket nr. A-2416 · platz 12"
        case "fr":
            return "conférence « design systems »\n12 septembre, 10:00\n15 rue Rochdelskaïa, bât. 17\nbillet n° A-2416 · place 12"
        case "es":
            return "conferencia «design systems»\n12 de septiembre, 10:00\ncalle Rochdelskaya 15, edificio 17\nentrada n.º A-2416 · asiento 12"
        case "pt":
            return "conferência «design systems»\n12 de setembro, 10:00\nrua Rochdelskaya 15, bloco 17\ningresso n.º A-2416 · assento 12"
        case "zh":
            return "「设计系统」大会\n9 月 12 日 10:00\n罗奇杰利斯卡娅街 15 号 17 栋\n票号 A-2416 · 座位 12"
        case "ja":
            return "カンファレンス「デザインシステム」\n9月12日 10:00\nロチデリスカヤ通り15号館17\nチケット番号 A-2416 ・ 座席 12"
        default:
            return "«design systems» conference\nseptember 12, 10:00\n15 Rochdelskaya st., bldg 17\nticket no. A-2416 · seat 12"
        }
    }

    static func demoTasks(lang: String) -> (tasks: [String], todos: [String]) {
        switch lang {
        case "ru":
            return (["написать пост к запуску", "разобрать пул-реквесты", "набросать строки трекера"],
                    ["выкатить плоский трекер", "синхронизировать доки и тесты", "взять билеты на офсайт"])
        case "de":
            return (["launch-post schreiben", "pull requests prüfen", "tracker-zeilen skizzieren"],
                    ["flachen tracker ausliefern", "docs und tests abgleichen", "flüge fürs offsite buchen"])
        case "fr":
            return (["écrire le post de lancement", "relire les pull requests", "esquisser les lignes du tracker"],
                    ["livrer le tracker à plat", "synchroniser docs et tests", "réserver les vols pour l'offsite"])
        case "es":
            return (["escribir el post de lanzamiento", "revisar los pull requests", "bocetar las filas del tracker"],
                    ["lanzar el tracker plano", "sincronizar docs y tests", "reservar vuelos para el offsite"])
        case "pt":
            return (["escrever o post de lançamento", "revisar os pull requests", "esboçar as linhas do tracker"],
                    ["lançar o tracker plano", "sincronizar docs e testes", "reservar voos para o offsite"])
        case "zh":
            return (["写发布贴文", "审查合并请求", "勾画跟踪器行"],
                    ["发布扁平跟踪器", "同步文档和测试", "预订团建机票"])
        case "ja":
            return (["ローンチ投稿を書く", "プルリクをレビュー", "トラッカーの行を下描き"],
                    ["フラットなトラッカーを出す", "ドキュメントとテストを同期", "オフサイトの航空券を予約"])
        case "it":
            return (["scrivere il post di lancio", "revisionare le pull request", "abbozzare le righe del tracker"],
                    ["rilasciare il tracker piatto", "sincronizzare docs e test", "prenotare i voli per l'offsite"])
        case "nl":
            return (["lanceringspost schrijven", "pull requests beoordelen", "trackerrijen schetsen"],
                    ["de platte tracker uitbrengen", "docs en tests synchroniseren", "vluchten voor de offsite boeken"])
        default:
            return (["write launch post", "review pull requests", "sketch tracker rows"],
                    ["ship the flat tracker", "sync docs and tests", "book flights for the offsite"])
        }
    }

    /// Staged torrents for the `--torrents` list snapshot, covering the mixed
    /// states a review pass needs to see side by side:
    /// (a) downloading, with a LONG name to show the row's middle-truncation;
    /// (b) paused (engine-reported `.paused`) — resume glyph, 0/0 speeds, no eta;
    /// (c) done — green ✓, the reveal-in-Finder action, and the ↑ seed line;
    /// (d) files-removed (only with `includeMissing`, i.e. --torrents-states) —
    ///     payload deleted from disk under the download: the folder-badge glyph,
    ///     the red "files removed" line, and the resume glyph.
    private static func demoTorrents(includeMissing: Bool) -> [TorrentController.TorrentItem] {
        let isoFile = TorrentFile(
            index: 0, name: "ubuntu-24.04.1-desktop-amd64-verylongdescriptivereleasename.iso",
            lengthBytes: 4_825_000_000, selected: true)
        var downloading = TorrentController.TorrentItem(
            id: "1", infoHash: "aa11",
            name: "Ubuntu 24.04.1 LTS Desktop amd64 (very long descriptive release name).iso",
            files: [isoFile], outputFolder: "/tmp",
            stats: TorrentStats(
                state: .live, progressBytes: 3_136_250_000, totalBytes: 4_825_000_000,
                uploadedBytes: 40_000_000, downloadBps: 4_200_000, uploadBps: 128_000,
                peersLive: 22, peersSeen: 88, etaSeconds: 130, finished: false,
                fileProgressBytes: [3_136_250_000]))

        downloading.sourceFile = TorrentSourceFile(
            url: URL(fileURLWithPath: "/tmp/hop-snapshot.torrent"), data: Data("demo".utf8))

        let iso2 = TorrentFile(index: 0, name: "debian-13.6.0-live-amd64.iso", lengthBytes: 1_400_000_000, selected: true)
        let sums = TorrentFile(index: 1, name: "SHA256SUMS", lengthBytes: 320_000, selected: true)
        let paused = TorrentController.TorrentItem(
            id: "2", infoHash: "bb22", name: "debian-13.6.0-live-amd64",
            files: [iso2, sums], outputFolder: "/tmp",
            stats: TorrentStats(
                state: .paused, progressBytes: 630_144_000, totalBytes: 1_400_320_000,
                uploadedBytes: 12_000_000, downloadBps: 0, uploadBps: 0,
                peersLive: 0, peersSeen: 74, etaSeconds: nil, finished: false,
                fileProgressBytes: [630_000_000, 144_000]))

        let iso = TorrentFile(index: 0, name: "ubuntu-24.04.iso", lengthBytes: 5_100_000_000, selected: true)
        let done = TorrentController.TorrentItem(
            id: "3", infoHash: "cc33", name: "ubuntu-24.04-desktop-amd64",
            files: [iso], outputFolder: "/tmp",
            stats: TorrentStats(
                state: .live, progressBytes: 5_100_000_000, totalBytes: 5_100_000_000,
                uploadedBytes: 5_100_000_000, downloadBps: 0, uploadBps: 256_000,
                peersLive: 5, peersSeen: 210, etaSeconds: nil, finished: true,
                fileProgressBytes: [5_100_000_000]))

        var missing = TorrentController.TorrentItem(
            id: "4", infoHash: "dd44", name: "fedora-workstation-42-live",
            files: [TorrentFile(index: 0, name: "Fedora-Workstation-Live-x86_64-42.iso", lengthBytes: 2_000_000_000, selected: true),
                    TorrentFile(index: 1, name: "Fedora-Workstation-42-CHECKSUM", lengthBytes: 2_100, selected: true)],
            outputFolder: "/tmp",
            stats: TorrentStats(
                state: .live, progressBytes: 1_500_000_000, totalBytes: 4_100_000_000,
                uploadedBytes: 8_000_000, downloadBps: 0, uploadBps: 0,
                peersLive: 0, peersSeen: 40, etaSeconds: nil, finished: false,
                fileProgressBytes: [1_500_000_000, 0]))
        missing.filesMissing = true
        missing.optimisticPaused = true   // the probe pauses it the instant it fires

        let checking = TorrentController.TorrentItem(
            id: "5", infoHash: "ee55", name: "archlinux-2026.09.01-x86_64.iso",
            files: [TorrentFile(index: 0, name: "archlinux-2026.09.01-x86_64.iso", lengthBytes: 1_300_000_000, selected: true)],
            outputFolder: "/tmp",
            stats: TorrentStats(
                state: .initializing, progressBytes: 0, totalBytes: 1_300_000_000,
                uploadedBytes: 0, downloadBps: 0, uploadBps: 0,
                peersLive: 0, peersSeen: 0, etaSeconds: nil, finished: false,
                fileProgressBytes: [], checkedBytes: 585_000_000))

        return includeMissing ? [downloading, paused, done, missing, checking] : [downloading, paused, done]
    }

    /// Demo file list for the `--torrent-addsheet` snapshot: a multi-file
    /// pack (long ISO names + small extras), sizes mixed, two files
    /// deselected — so the checklist, the select-all/none chips, and the
    /// free-space math all render without an engine round trip. Content is
    /// deliberately open-source: torrents ARE the official channel for
    /// Linux images, and nothing here can read as a pirated release.
    static func demoAddSheetPending() -> (pending: TorrentController.PendingAdd, selected: Set<Int>) {
        let files = [
            TorrentFile(index: 0, name: "ubuntu-24.04.1-desktop-amd64.iso", lengthBytes: 6_100_000_000, selected: true),
            TorrentFile(index: 1, name: "kubuntu-24.04.1-desktop-amd64.iso", lengthBytes: 4_400_000_000, selected: true),
            TorrentFile(index: 2, name: "xubuntu-24.04.1-desktop-amd64.iso", lengthBytes: 4_100_000_000, selected: true),
            TorrentFile(index: 3, name: "ubuntu-24.04.1-live-server-amd64.iso", lengthBytes: 2_700_000_000, selected: false),
            TorrentFile(index: 4, name: "SHA256SUMS", lengthBytes: 1_300, selected: false),
            TorrentFile(index: 5, name: "README.txt", lengthBytes: 4_200, selected: true),
        ]
        let pending = TorrentController.PendingAdd(
            source: .link("magnet:?xt=urn:btih:demo"),
            name: "ubuntu-24.04.1-family-amd64",
            files: files)
        let selected = Set(files.filter { $0.selected }.map { $0.index })
        return (pending, selected)
    }
}

/// A list that scrolls in the app and simply stands still in a snapshot.
///
/// ImageRenderer hands a ScrollView an unbounded height, the ScrollView reports
/// nothing back, and the picture comes out empty — which is how a window full of
/// rows rendered as a title on black. In a snapshot the rows are laid out
/// directly instead, and the render is given a height by its caller.
struct SnapshotAwareScroll<Content: View>: View {
    var maxHeight: CGFloat?
    @ViewBuilder var content: () -> Content

    var body: some View {
        if Snapshot.active {
            VStack(alignment: .leading, spacing: 0) { content() }
        } else if let maxHeight {
            ScrollView(showsIndicators: true) { content() }.frame(maxHeight: maxHeight)
        } else {
            ScrollView(showsIndicators: true) { content() }
        }
    }
}

// ImageRenderer can't render onDrop (it paints a yellow fill + 🚫),
// so snapshots simply drop the modifier.
import UniformTypeIdentifiers
extension View {
    @ViewBuilder
    func snapshotAwareDrop(
        of types: [UTType],
        isTargeted: Binding<Bool>?,
        perform action: @escaping ([NSItemProvider]) -> Bool
    ) -> some View {
        if Snapshot.active {
            self
        } else {
            self.onDrop(of: types, isTargeted: isTargeted, perform: action)
        }
    }
}
