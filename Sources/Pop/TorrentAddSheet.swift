import AppKit
import SwiftUI
import PopCore

/// Native macOS file-selection sheet shown when adding a .torrent or magnet link.
struct TorrentAddSheet: View {
    let source: TorrentController.AddSource
    let torrent: TorrentController
    let onClose: () -> Void

    @AppStorage(SettingsKey.appLanguage) private var languageRaw = "auto"
    @State private var pending: TorrentController.PendingAdd?
    @State private var failed = false
    @State private var submitError: String?
    @State private var submitting = false
    @State private var selected: Set<Int> = []
    @State private var destPath: String
    private let defaultDirPath: String

    init(source: TorrentController.AddSource, torrent: TorrentController, onClose: @escaping () -> Void) {
        self.source = source
        self.torrent = torrent
        self.onClose = onClose
        let configured = UserDefaults.standard.string(forKey: TorrentController.downloadDirKey) ?? ""
        let def = configured.isEmpty
            ? FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0].path
            : configured
        self.defaultDirPath = def
        _destPath = State(initialValue: def)
        if Snapshot.active {
            let demo = Snapshot.demoAddSheetPending()
            _pending = State(initialValue: demo.pending)
            _selected = State(initialValue: demo.selected)
        }
    }

    private var lang: AppLanguage { L10n.resolve(languageRaw) }
    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    // MARK: - Derived numbers

    private var selectedFiles: [TorrentFile] {
        (pending?.files ?? []).map {
            TorrentFile(index: $0.index, name: $0.name, lengthBytes: $0.lengthBytes,
                        selected: selected.contains($0.index))
        }
    }
    private var requiredBytes: Int64 { DiskSpace.required(for: selectedFiles) }
    private var availableBytes: Int64 {
        if Snapshot.active { return 128_000_000_000 }
        let values = try? URL(fileURLWithPath: destPath)
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return Int64(values?.volumeAvailableCapacityForImportantUsage ?? 0)
    }
    private var fits: Bool { DiskSpace.fits(requiredBytes: requiredBytes, availableBytes: availableBytes) }
    private var canDownload: Bool {
        guard let pending, !pending.files.isEmpty else { return false }
        return !selected.isEmpty && fits && !submitting
    }

    private var defaultDirLabel: String {
        let systemDownloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
        if defaultDirPath == systemDownloads { return t(.convDestDownloads) }
        return Substitutions.isolate(
            URL(fileURLWithPath: defaultDirPath).lastPathComponent,
            or: t(.convDestDownloads)
        )
    }

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            if let pending {
                VStack(alignment: .leading, spacing: 8) {
                    summaryRow(pending)
                    fileList(pending)
                }
                NativeHairline()
                VStack(alignment: .leading, spacing: 6) {
                    destinationRow
                    freeSpaceLine
                }
                if let submitError {
                    PopInlineBanner(tone: .error, message: submitError, onDismiss: {
                        self.submitError = nil
                    })
                }
            } else if failed {
                errorState
            } else {
                fetchingState
            }
            buttons
        }
        .padding(16)
        .frame(width: 440)
        .background(Theme.panelBackground)
        .task(id: source) {
            if Snapshot.active { return }
            do {
                let resolved = try await torrent.fetchFiles(source: source)
                pending = resolved
                selected = Set(resolved.files.map { $0.index })
            } catch {
                failed = true
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Theme.accentSoft)
                    .frame(width: 32, height: 32)
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(headerTitle)
                    .font(Theme.font(.title, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    private var headerTitle: String {
        Substitutions.isolate(pending?.name ?? "", or: t(.torrentLabel))
    }

    private var errorState: some View {
        PopInlineBanner(tone: .error, message: t(.torrentReadFailed))
            .padding(.vertical, 16)
    }

    private var fetchingState: some View {
        HStack(spacing: 10) {
            Spacer()
            PopSpinner(size: 13, color: Theme.accent)
            Text(t(.torrentFetching))
                .font(Theme.font(.body))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
        }
        .padding(.vertical, 32)
    }

    private func summaryRow(_ pending: TorrentController.PendingAdd) -> some View {
        HStack(spacing: 8) {
            Text(filesSummary(pending))
                .font(Theme.digits(.caption, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 8)
            SettingChip(t(.torrentAll), active: selected.count == pending.files.count) {
                selected = Set(pending.files.map { $0.index })
            }
            SettingChip(t(.torrentNone), active: selected.isEmpty) {
                selected = []
            }
        }
    }

    private func filesSummary(_ pending: TorrentController.PendingAdd) -> String {
        L10n.fill(.torrentFilesSummary, lang, ["\(selected.count)", "\(pending.files.count)"])
            + " · " + L10n.isolate(SizeFormatting.sizeText(requiredBytes))
    }

    private func fileList(_ pending: TorrentController.PendingAdd) -> some View {
        Group {
            if Snapshot.active {
                fileRows(pending)
            } else {
                ScrollView(showsIndicators: false) {
                    fileRows(pending)
                }
                .frame(maxHeight: 280)
            }
        }
    }

    private func fileRows(_ pending: TorrentController.PendingAdd) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(pending.files.enumerated()), id: \.element.index) { idx, file in
                if idx > 0 {
                    NativeHairline()
                        .padding(.horizontal, 10)
                }
                HStack(spacing: 10) {
                    Theme.MiniSwitch(isOn: binding(file.index))
                    Text(shortName(file.name))
                        .font(Theme.font(.callout))
                        .foregroundStyle(selected.contains(file.index) ? Theme.textPrimary : Theme.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    Text(SizeFormatting.sizeText(file.lengthBytes))
                        .font(Theme.digits(.caption))
                        .foregroundStyle(Theme.textTertiary)
                        .fixedSize()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
        }
        .background(Theme.cardBg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.divider, lineWidth: 1))
    }

    private var destinationRow: some View {
        HStack(spacing: 8) {
            Text(t(.convDestLabel))
                .font(Theme.font(.body))
                .foregroundStyle(Theme.textPrimary)
            Spacer(minLength: 8)
            SettingChip(defaultDirLabel, active: destPath == defaultDirPath) {
                destPath = defaultDirPath
            }
            SettingChip(destPath == defaultDirPath
                ? "Choose…"
                : Substitutions.isolate(
                    URL(fileURLWithPath: destPath).lastPathComponent, or: "Choose…"),
                active: destPath != defaultDirPath) {
                chooseFolder()
            }
        }
    }

    private var freeSpaceLine: some View {
        HStack {
            Text(freeSpaceText)
                .font(Theme.digits(.caption))
                .foregroundStyle(fits ? Theme.textTertiary : Theme.error)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    private var freeSpaceText: String {
        L10n.fill(.torrentNeedsFree, lang,
                  [SizeFormatting.sizeText(requiredBytes), SizeFormatting.sizeText(availableBytes)])
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            Button(action: onClose) {
                Text(t(.quitCancel))
                    .font(Theme.font(.body, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Theme.chipBg, in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(t(.quitCancel))
            .hoverDim()

            if pending != nil {
                Button(action: download) {
                    HStack(spacing: 6) {
                        if submitting {
                            PopSpinner(size: 11, color: Theme.onAccent)
                        }
                        Text(t(.torrentDownload))
                            .font(Theme.font(.body, weight: .semibold))
                            .foregroundStyle(canDownload || submitting ? Theme.onAccent : Theme.disabledForeground)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(canDownload || submitting ? Theme.accent : Theme.disabledSurface,
                                in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.torrentDownload))
                .hoverDim()
                .disabled(!canDownload)
            }
        }
    }

    // MARK: - Actions

    private func download() {
        guard canDownload, let pending else { return }
        submitting = true
        submitError = nil
        let indices = selected
        let folder = URL(fileURLWithPath: destPath)
        Task {
            do {
                try await torrent.confirmAdd(pending, selectedIndices: indices, outputFolder: folder)
                onClose()
            } catch {
                submitting = false
                submitError = t(.torrentReadFailed)
            }
        }
    }

    private func chooseFolder() {
        if let url = FilePicker.open(.folders).first { destPath = url.path }
    }

    private func binding(_ index: Int) -> Binding<Bool> {
        Binding(
            get: { selected.contains(index) },
            set: { on in
                if on { selected.insert(index) } else { selected.remove(index) }
            }
        )
    }

    private func shortName(_ name: String) -> String {
        let last = name.split(whereSeparator: { $0 == "/" }).last.map(String.init) ?? name
        return Substitutions.isolate(last, or: Substitutions.isolate(name))
    }
}
