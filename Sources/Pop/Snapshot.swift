import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PopCore

/// Dev mode: `--snapshot <out.png> [--theme light|dark] [--panel-active|--panel-empty|--panel-states|--settings|--todocard|--torrent-addsheet|--keylock-overlay] [--revoke-row]`
/// renders any Pop surface offscreen to a PNG and exits.
@MainActor
enum Snapshot {
    /// true during an offscreen render: ImageRenderer can't handle ScrollView or NSViewRepresentable.
    static var active = false

    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--snapshot"), args.count > i + 1 else { return }
        let url = URL(fileURLWithPath: args[i + 1])
        active = true

        let themeArg: String = {
            if let ti = args.firstIndex(of: "--theme"), args.count > ti + 1 { return args[ti + 1] }
            return "dark"
        }()
        let isDark = themeArg != "light"
        UserDefaults.standard.set(isDark ? "dark" : "light", forKey: Theme.themeKey)
        Theme.systemDark = isDark

        UserDefaults.standard.removeObject(forKey: ModuleActivation.inactiveKey)
        UserDefaults.standard.set(true, forKey: TorrentController.showWhenEmptyKey)
        UserDefaults.standard.set(false, forKey: "torrentCollapsed")
        UserDefaults.standard.set(true, forKey: KeepAwakeController.keepDisplayKey)

        let model = AppModel(preview: false)
        // Clear any persisted todos from the cli sandbox before seeding
        for item in model.todos.list.items { model.todos.delete(item.id) }

        let content: AnyView
        if args.contains("--settings") || args.contains("--window-settings") {
            content = AnyView(SettingsWindowView().environmentObject(model))
        } else if args.contains("--todocard") {
            content = AnyView(demoTaskCard())
        } else if args.contains("--torrent-addsheet") {
            content = AnyView(TorrentAddSheet(source: .link("magnet:?xt=urn:btih:demo"), torrent: model.torrent) {})
        } else if args.contains("--keylock-overlay") {
            model.keyboardLock.setSnapshotState(locked: true, remaining: 272, chordProgress: 0.62)
            content = AnyView(
                KeyboardLockOverlay(lock: model.keyboardLock)
                    .frame(width: 720, height: 480)
            )
        } else if args.contains("--panel-empty") {
            configureEmpty(model)
            content = AnyView(PanelView().environmentObject(model))
        } else if args.contains("--panel-states") {
            configureStates(model)
            content = AnyView(PanelView().environmentObject(model))
        } else {
            // Default / --panel-active / --demo
            configureActive(model)
            content = AnyView(PanelView().environmentObject(model))
        }

        let themed = content
            .environment(\.colorScheme, isDark ? .dark : .light)
            .environment(\.themeDark, isDark)

        let appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        var renderedImage: NSImage?
        if let appearance {
            appearance.performAsCurrentDrawingAppearance {
                let renderer = ImageRenderer(content: themed)
                renderer.scale = 2
                renderedImage = renderer.nsImage
            }
        } else {
            let renderer = ImageRenderer(content: themed)
            renderer.scale = 2
            renderedImage = renderer.nsImage
        }

        guard let image = renderedImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:])
        else {
            fputs("snapshot render failed\n", stderr)
            exit(1)
        }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? png.write(to: url)
        exit(0)
    }

    // MARK: - Scenario Seeders

    private static func configureActive(_ model: AppModel) {
        // 1. Awake: 2h active, display stays on, closed-lid mode active
        UserDefaults.standard.set(true, forKey: KeepAwakeController.keepDisplayKey)
        model.keepAwake.setSnapshotState(
            active: true,
            selected: KeepAwakeController.options[3], // 2h
            remaining: 1 * 3600 + 48 * 60,
            lidApplied: true
        )

        // 2. VPN: 1 connected + 1 stalled + 1 disconnected
        let vpns = [
            VPNConfiguration(id: "vpn-1", name: "Mullvad (Netherlands)",
                             bundleIdentifier: "net.mullvad.vpn", appName: "Mullvad", state: .connected),
            VPNConfiguration(id: "vpn-2", name: "WireGuard (Office)",
                             bundleIdentifier: nil, appName: nil, state: .connected),
            VPNConfiguration(id: "vpn-3", name: "Work IKEv2",
                             bundleIdentifier: nil, appName: nil, state: .disconnected),
        ]
        model.vpn.setSnapshotState(configurations: vpns, stalled: ["vpn-2"])

        // 3. Keyboard lock: active countdown with Unlock button
        model.keyboardLock.setSnapshotState(locked: true, remaining: 272)

        // 4. To-dos: active with reminder + note + star, normal active, completed
        model.todos.add(text: "Ship Pop 1.0 release notes")
        model.todos.add(text: "Verify closed-lid sudoers rule")
        model.todos.add(text: "Clean up legacy icons")
        let ids = model.todos.list.items.map(\.id)
        if ids.count >= 3 {
            model.todos.setImportant(ids[0], true)
            model.todos.setNote(ids[0], to: "Confirm notarization and README screenshots")
            var when = Calendar.current.dateComponents([.year, .month, .day], from: Date())
            when.hour = 15; when.minute = 30
            if let date = Calendar.current.date(from: when) {
                let future = date > Date() ? date : Calendar.current.date(byAdding: .day, value: 1, to: date)!
                model.todos.setReminder(ids[0], at: future, repeatDays: [2, 4, 6])
            }
            model.todos.toggle(ids[2])
        }

        // 5. Torrents: downloading + paused (multi-file)
        model.torrent.setSnapshotState(torrents: demoActiveTorrents())
    }

    private static func configureEmpty(_ model: AppModel) {
        UserDefaults.standard.set(true, forKey: KeepAwakeController.keepDisplayKey)
        model.keepAwake.setSnapshotState(active: false, lidApplied: false)
        model.vpn.setSnapshotState(configurations: [])
        model.keyboardLock.setSnapshotState(locked: false)
        model.torrent.setSnapshotState(torrents: [])
    }

    private static func configureStates(_ model: AppModel) {
        // 1. Awake: lid changing + error
        UserDefaults.standard.set(false, forKey: KeepAwakeController.keepDisplayKey)
        model.keepAwake.setSnapshotState(
            active: true,
            selected: KeepAwakeController.options[6], // ∞
            remaining: nil,
            lidApplied: false,
            lidChanging: true,
            pendingLidTarget: true,
            lidError: L10n.t(.awakeLidFailed, .en)
        )

        // 2. VPN: toggling/connecting + error
        let vpns = [
            VPNConfiguration(id: "vpn-1", name: "Mullvad (Stockholm)",
                             bundleIdentifier: "net.mullvad.vpn", appName: "Mullvad", state: .connecting),
            VPNConfiguration(id: "vpn-2", name: "Office IKEv2",
                             bundleIdentifier: nil, appName: nil, state: .disconnected),
        ]
        model.vpn.setSnapshotState(
            configurations: vpns,
            targets: ["vpn-1": true],
            lastError: L10n.t(.vpnToggleFailed, .en)
        )

        // 3. Keyboard lock: Accessibility required notice + loading pill
        model.keyboardLock.setSnapshotState(
            locked: false,
            locking: 300,
            needsAccessibility: true,
            error: nil
        )

        // 4. To-dos: single task
        model.todos.add(text: "Grant Accessibility for keyboard lock")

        // 5. Torrents: starting engine + error + missing-files row
        model.torrent.setSnapshotState(
            torrents: demoErrorTorrents(),
            engineStarting: true,
            engineError: L10n.t(.torrentEngineFailed, .en)
        )
    }

    private static func demoTaskCard() -> some View {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = 15
        components.minute = 30
        let reminderDate = Calendar.current.date(from: components) ?? Date().addingTimeInterval(3600)
        let draft = TaskCardDraft(
            text: "Ship Pop 1.0 release notes",
            note: "Confirm ad-hoc signing, bundled rqbit helper, and light/dark UI snapshots before tagging.",
            important: true,
            reminder: ReminderDraft(date: reminderDate, repeatDays: [2, 4, 6])
        )
        return VStack(spacing: 0) {
            TaskCardView(
                draft: .constant(draft),
                lang: .en,
                onCommit: {},
                deletion: CardDeletion(needsConfirm: false, delete: {})
            )
        }
        .padding(16)
        .frame(width: 368)
        .background(Theme.panelBackground)
    }

    private static func demoActiveTorrents() -> [TorrentController.TorrentItem] {
        let isoFile = TorrentFile(
            index: 0, name: "ubuntu-24.04.1-desktop-amd64.iso",
            lengthBytes: 4_825_000_000, selected: true)
        var downloading = TorrentController.TorrentItem(
            id: "1", infoHash: "aa11",
            name: "ubuntu-24.04.1-desktop-amd64.iso",
            files: [isoFile], outputFolder: "/tmp",
            stats: TorrentStats(
                state: .live, progressBytes: 3_136_250_000, totalBytes: 4_825_000_000,
                uploadedBytes: 40_000_000, downloadBps: 4_200_000, uploadBps: 128_000,
                peersLive: 22, peersSeen: 88, etaSeconds: 130, finished: false,
                fileProgressBytes: [3_136_250_000]))
        downloading.sourceFile = TorrentSourceFile(
            url: URL(fileURLWithPath: "/tmp/pop-snapshot.torrent"), data: Data("demo".utf8))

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

        return [downloading, paused]
    }

    private static func demoErrorTorrents() -> [TorrentController.TorrentItem] {
        var missing = TorrentController.TorrentItem(
            id: "4", infoHash: "dd44", name: "fedora-workstation-42-live.iso",
            files: [TorrentFile(index: 0, name: "Fedora-Workstation-Live-x86_64-42.iso", lengthBytes: 2_000_000_000, selected: true)],
            outputFolder: "/tmp",
            stats: TorrentStats(
                state: .live, progressBytes: 1_500_000_000, totalBytes: 2_000_000_000,
                uploadedBytes: 8_000_000, downloadBps: 0, uploadBps: 0,
                peersLive: 0, peersSeen: 40, etaSeconds: nil, finished: false,
                fileProgressBytes: [1_500_000_000]))
        missing.filesMissing = true
        missing.optimisticPaused = true
        return [missing]
    }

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
