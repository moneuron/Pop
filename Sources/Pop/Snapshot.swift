import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PopCore

/// Dev mode: `--snapshot <out.png> [--theme light|dark] [--demo] [--window-settings] [--torrent-addsheet]`
/// renders the panel or a window offscreen to a PNG and exits.
@MainActor
enum Snapshot {
    /// true during an offscreen render: ImageRenderer can't handle ScrollView.
    static var active = false

    static var settingsSectionForRender: String {
        guard active else { return "general" }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--settings-section"), args.count > i + 1 { return args[i + 1] }
        if args.contains("--permissions") { return "permissions" }
        if args.contains("--about") { return "about" }
        return "general"
    }

    static var settingsQueryForRender: String {
        guard active else { return "" }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--settings-query"), args.count > i + 1 { return args[i + 1] }
        return ""
    }

    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--snapshot"), args.count > i + 1 else { return }
        let url = URL(fileURLWithPath: args[i + 1])
        active = true

        if let ti = args.firstIndex(of: "--theme"), args.count > ti + 1 {
            UserDefaults.standard.set(args[ti + 1], forKey: Theme.themeKey)
            Theme.systemDark = args[ti + 1] != "light"
        }

        UserDefaults.standard.removeObject(forKey: ModuleActivation.inactiveKey)

        let onlyModule: String? = args.firstIndex(of: "--only").flatMap {
            args.count > $0 + 1 ? args[$0 + 1] : nil
        }
        if let onlyModule {
            for id in ModuleCatalog.allIDs {
                ModuleActivation.set(id, active: id == onlyModule)
            }
        }

        let wantsDemo = args.contains("--demo")
        let wantsTorrents = args.contains("--torrents")
            || args.contains("--torrents-collapsed")
            || args.contains("--torrents-empty")
            || args.contains("--torrents-firstrun")
            || args.contains("--torrents-states")
            || args.contains("--torrents-remove")
        if wantsTorrents {
            for id in ModuleCatalog.allIDs {
                ModuleActivation.set(id, active: id == "torrent")
            }
            UserDefaults.standard.set(args.contains("--torrents-collapsed"), forKey: "torrentCollapsed")
            UserDefaults.standard.set(true, forKey: TorrentController.showWhenEmptyKey)
            UserDefaults.standard.set(!args.contains("--torrents-firstrun"), forKey: "torrentDefaultHandlerPrompted")
        }

        let model = AppModel(preview: wantsDemo)
        if wantsTorrents, !args.contains("--torrents-empty") {
            model.torrent.loadDemo(demoTorrents(includeMissing: args.contains("--torrents-states")))
            if args.contains("--torrents-remove") {
                TorrentView.stagedRemove = ("1", "2#1")
                model.torrent.toggleExpanded("2")
            }
        }
        if args.contains("--tasks") {
            for item in model.todos.list.items { model.todos.delete(item.id) }
            for text in ["Review launch checklist", "Bundle rqbit helper", "Verify closed-lid sudoers"] {
                model.todos.add(text: text)
            }
            let ids = model.todos.list.items.map(\.id)
            if let first = ids.first { model.todos.toggle(first) }
            if ids.count >= 3 {
                model.todos.setNote(ids[1], to: "Confirm ad-hoc signing and loopback auth")
                model.todos.setImportant(ids[2], true)
                var when = DateComponents()
                when.year = 2026; when.month = 7; when.day = 28; when.hour = 15; when.minute = 0
                if let date = Calendar.current.date(from: when) {
                    model.todos.setReminder(ids[2], at: date, repeatDays: [])
                }
            }
        }
        if args.contains("--awake") {
            model.keepAwake.activate(KeepAwakeController.options[1])
        }

        let content: AnyView
        if args.contains("--window-settings") || args.contains("--settings")
            || args.contains("--about") || args.contains("--permissions") {
            content = AnyView(PanelView(standaloneSettings: true).environmentObject(model))
        } else if args.contains("--torrent-addsheet") {
            content = AnyView(TorrentAddSheet(source: .link("magnet:?xt=urn:btih:demo"), torrent: model.torrent) {})
        } else {
            content = AnyView(PanelView().environmentObject(model))
        }

        let renderer = ImageRenderer(content: content)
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
        missing.optimisticPaused = true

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
