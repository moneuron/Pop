import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PopCore

/// Section 5: Torrents — drag-and-drop or Add button for magnet / .torrent,
/// TorrentAddSheet file selection, pause/resume/remove (keep files vs Trash),
/// clear empty, loading, active (progress bar, speed, ETA, file picker toggle),
/// and error states. No unsolicited default-app nag banner.
struct TorrentView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var torrent: TorrentController
    let lang: AppLanguage

    @AppStorage("torrentCollapsed") private var torrentCollapsed = false

    static var stagedRemove: (torrent: String?, file: String?) = (nil, nil)
    @State private var confirmingRemove: String? = TorrentView.stagedRemove.torrent
    @State private var confirmingFileRemove: String? = TorrentView.stagedRemove.file
    @State private var dropTargeted = false

    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }
    private var doneCount: Int { torrent.torrents.filter { $0.stats?.finished ?? false }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader

            if torrent.engineStarting || torrent.fetchingMetadata {
                loadingBanner
            }

            if let error = torrent.engineError {
                PopInlineBanner(tone: .error, message: error, onDismiss: {
                    torrent.clearError()
                })
            }

            if !torrent.torrents.isEmpty {
                if !torrentCollapsed {
                    VStack(spacing: 8) {
                        ForEach(torrent.torrents) { row($0) }
                    }
                }
            } else {
                emptyZone
            }
        }
        .snapshotAwareDrop(of: [.fileURL], isTargeted: $dropTargeted) { providers in
            handleDrop(providers)
        }
    }

    // MARK: - Section Header

    private var sectionHeader: some View {
        PopSectionHeader(t(.torrentLabel)) {
            if !torrent.torrents.isEmpty {
                HStack(spacing: 8) {
                    Text(doneCount > 0 ? "\(doneCount)/\(torrent.torrents.count)" : "\(torrent.torrents.count)")
                        .font(Theme.digits(.caption, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)

                    Button {
                        torrentCollapsed.toggle()
                    } label: {
                        Image(systemName: torrentCollapsed ? "chevron.forward" : "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Theme.textTertiary)
                            .frame(width: 20, height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hoverHighlight(5)
                    .help(t(torrentCollapsed ? .tipExpandList : .tipCollapseList))

                    Button(action: addTapped) {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                            Text(t(.torrentAdd))
                                .font(Theme.font(.caption, weight: .medium))
                                .foregroundStyle(Theme.textPrimary)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hoverDim()
                    .help(t(.torrentAddHint))
                }
            }
        }
    }

    // MARK: - Loading state

    private var loadingBanner: some View {
        HStack(spacing: 8) {
            PopSpinner(size: 11, color: Theme.accent)
            Text(t(torrent.fetchingMetadata ? .torrentFetching : .torrentStartingEngine))
                .font(Theme.font(.caption, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Theme.rowBg, in: RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Empty state

    private var emptyZone: some View {
        Button(action: addTapped) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(dropTargeted ? Theme.accentSoft : Theme.fieldBg)
                        .frame(width: 28, height: 28)
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(dropTargeted ? Theme.accent : Theme.textSecondary)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(t(.torrentEmptyTitle))
                        .font(Theme.font(.callout, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(t(.torrentEmptySubtitle))
                        .font(Theme.font(.micro))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Theme.rowBg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(
                    dropTargeted ? Theme.accent : Theme.divider,
                    style: StrokeStyle(lineWidth: 1, dash: dropTargeted ? [] : [4, 3])
                )
        )
        .hoverHighlight(8)
        .help(t(.torrentAddHint))
    }

    // MARK: - Active torrent card

    private func row(_ item: TorrentController.TorrentItem) -> some View {
        let stats = item.stats
        let fraction = min(max(stats?.fraction ?? 0, 0), 1)
        let pct = Int(fraction * 100)
        let finished = stats?.finished ?? false
        let paused = item.optimisticPaused ?? (item.pausedByPolicy || stats?.state == .paused)
        let errored = stats?.state == .error
        let downloadingNow = !paused && !finished && !errored && !item.filesMissing
            && stats?.state == .live

        return VStack(alignment: .leading, spacing: 6) {
            if confirmingRemove == item.id {
                removeConfirm(item)
            } else {
                // Line 1: icon + name + actions
                HStack(spacing: 6) {
                    Image(systemName: statusSymbol(item: item, errored: errored, finished: finished, paused: paused))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(statusColor(item: item, errored: errored, finished: finished, downloadingNow: downloadingNow))

                    Text(shortName(item.name))
                        .font(Theme.font(.callout, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Spacer(minLength: 4)

                    HStack(spacing: 2) {
                        if item.files.count > 1 {
                            rowIcon(torrent.expandedIds.contains(item.id) ? "chevron.up" : "chevron.down",
                                    help: t(torrent.expandedIds.contains(item.id) ? .tipCollapse : .tipExpand)) {
                                torrent.toggleExpanded(item.id)
                            }
                        }
                        rowPlayPause(paused: paused) {
                            paused ? torrent.resume(id: item.id) : torrent.pause(id: item.id)
                        }
                        if finished {
                            rowIcon("folder", help: t(.tipOpenFolder)) {
                                model.closePanel?()
                                torrent.revealInFinder(id: item.id)
                            }
                        }
                        rowIcon("xmark", help: t(.torrentRemoveHelp)) {
                            confirmingRemove = item.id
                        }
                    }
                }

                // Progress bar
                progressBar(
                    fraction: stats?.state == .initializing ? (stats?.checkingFraction ?? 0) : fraction,
                    errored: errored || item.filesMissing,
                    paused: paused,
                    finished: finished
                )

                // Line 2: stats / ETA / error
                secondLine(item: item, pct: pct, finished: finished, paused: paused, errored: errored, stats: stats)

                // Expanded multi-file selector
                if torrent.expandedIds.contains(item.id), item.files.count > 1 {
                    fileList(item)
                }
            }
        }
        .padding(10)
        .background(Theme.cardBg, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.divider, lineWidth: 1))
        .contentShape(Rectangle())
        .menuTargetOutline(8)
        .contextMenu {
            Button(t(paused ? .torrentResume : .torrentPause).capitalizedFirst) {
                paused ? torrent.resume(id: item.id) : torrent.pause(id: item.id)
            }
            if finished {
                Button(t(.tipOpenFolder).capitalizedFirst) {
                    model.closePanel?()
                    torrent.revealInFinder(id: item.id)
                }
            }
            if item.files.count > 1 {
                Button(t(torrent.expandedIds.contains(item.id) ? .tipCollapse : .tipExpand).capitalizedFirst) {
                    torrent.toggleExpanded(item.id)
                }
            }
            Divider()
            Button(t(.torrentRemoveHelp).capitalizedFirst + "…") {
                confirmingRemove = item.id
            }
        }
    }

    private func statusSymbol(item: TorrentController.TorrentItem, errored: Bool, finished: Bool, paused: Bool) -> String {
        if item.filesMissing { return "folder.badge.questionmark" }
        if errored { return "exclamationmark.triangle.fill" }
        if finished { return "checkmark.circle.fill" }
        if paused { return "pause.circle" }
        return "arrow.down.circle.fill"
    }

    private func statusColor(item: TorrentController.TorrentItem, errored: Bool, finished: Bool, downloadingNow: Bool) -> Color {
        if item.filesMissing || errored { return Theme.error }
        if downloadingNow { return Theme.accent }
        if finished { return Theme.textSecondary }
        return Theme.textTertiary
    }

    private func progressBar(fraction: Double, errored: Bool, paused: Bool, finished: Bool) -> some View {
        let fill: Color = errored
            ? Theme.error
            : (paused ? Theme.textTertiary.opacity(0.45) : (finished ? Theme.accent.opacity(0.6) : Theme.accent))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.fieldBg)
                    .frame(height: 3.5)
                Capsule()
                    .fill(fill)
                    .frame(width: max(fraction > 0 ? 4 : 0, geo.size.width * CGFloat(min(max(fraction, 0), 1))),
                           height: 3.5)
            }
        }
        .frame(height: 4)
    }

    // MARK: - Expanded File List

    private func fileList(_ item: TorrentController.TorrentItem) -> some View {
        let progress = item.stats?.fileProgressBytes ?? []
        let listed = item.files.filter { !$0.removed }
        let selectedCount = listed.filter { $0.selected }.count
        return VStack(spacing: 4) {
            NativeHairline()
                .padding(.vertical, 2)
            HStack(spacing: 10) {
                Text("\(selectedCount)/\(listed.count)")
                    .font(Theme.digits(.micro, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                Spacer(minLength: 0)
                Button { torrent.setAllFilesSelected(id: item.id, selected: true) } label: {
                    HoverLabel(text: t(.torrentAll), size: 10, color: Theme.textSecondary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.torrentAll))
                Button { torrent.setAllFilesSelected(id: item.id, selected: false) } label: {
                    HoverLabel(text: t(.torrentNone), size: 10, color: Theme.textSecondary)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.torrentNone))
            }
            .padding(.bottom, 2)

            ForEach(listed, id: \.index) { file in
                if confirmingFileRemove == "\(item.id)#\(file.index)" {
                    removeChoice(deleteHelp: t(.torrentFileDeleteHelp), keepHelp: t(.torrentFileKeepHelp),
                                 size: 10, onCancel: { confirmingFileRemove = nil }) { deleteData in
                        confirmingFileRemove = nil
                        torrent.removeFile(id: item.id, fileIndex: file.index, deleteData: deleteData)
                    }
                } else {
                    fileRow(item, file, progress: progress)
                }
            }
        }
        .padding(.top, 2)
    }

    private func fileRow(_ item: TorrentController.TorrentItem,
                         _ file: TorrentFile, progress: [Int64]) -> some View {
        let bytes = file.index < progress.count ? progress[file.index] : 0
        let done = file.lengthBytes > 0 && bytes >= file.lengthBytes
        let pct = file.lengthBytes > 0 ? Int(Double(bytes) / Double(file.lengthBytes) * 100) : 0
        return HStack(spacing: 8) {
            Theme.MiniSwitch(isOn: Binding(
                get: { file.selected },
                set: { on in torrent.setFileSelected(id: item.id, fileIndex: file.index, on: on) }
            ))
            Text(shortName(file.name))
                .font(Theme.font(.caption))
                .foregroundStyle(file.selected ? Theme.textPrimary : Theme.textTertiary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 6)
            Group {
                if !file.selected {
                    Text(bytes > 0
                         ? "\(SizeFormatting.sizeText(bytes)) / \(SizeFormatting.sizeText(file.lengthBytes))"
                         : SizeFormatting.sizeText(file.lengthBytes))
                        .foregroundStyle(Theme.textTertiary)
                } else if done {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Theme.accent)
                } else {
                    Text("\(pct)%")
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .font(Theme.digits(.micro, weight: .medium))
            .fixedSize()
            Button { confirmingFileRemove = "\(item.id)#\(file.index)" } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverHighlight(4)
            .help(t(.torrentFileRemoveHelp))
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .menuTargetOutline(4, depth: 1)
        .contextMenu {
            Button(t(.torrentFileRemoveHelp).capitalizedFirst + "…") {
                confirmingFileRemove = "\(item.id)#\(file.index)"
            }
        }
    }

    @ViewBuilder
    private func secondLine(item: TorrentController.TorrentItem, pct: Int, finished: Bool,
                            paused: Bool, errored: Bool, stats: TorrentStats?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            if item.filesMissing {
                Text(t(.torrentFilesRemoved))
                    .font(Theme.font(.micro, weight: .medium))
                    .foregroundStyle(Theme.error)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else if errored {
                Text(t(.torrentDownloadError))
                    .font(Theme.font(.micro, weight: .medium))
                    .foregroundStyle(Theme.error)
                    .lineLimit(1)
            } else if stats?.state == .initializing, let stats, stats.checkedBytes > 0 {
                Text("\(t(.torrentVerifying)) · \(Int(stats.checkingFraction * 100))%")
                    .font(Theme.digits(.micro, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            } else if finished {
                Text(t(.torrentComplete))
                    .font(Theme.font(.micro, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(doneTail(stats: stats, paused: paused))
                    .font(Theme.digits(.micro))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            } else if paused {
                Text(pausedTail(item: item, pct: pct, stats: stats))
                    .font(Theme.digits(.micro))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            } else {
                Text(downloadingTail(item: item, pct: pct, stats: stats))
                    .font(Theme.digits(.micro))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
    }

    private func downloadingTail(item: TorrentController.TorrentItem, pct: Int, stats: TorrentStats?) -> String {
        var parts: [String] = ["\(pct)%"]
        let selected = item.files.filter { $0.selected }
        if selected.count > 1 {
            let progress = stats?.fileProgressBytes ?? []
            let done = selected.filter { $0.index < progress.count && progress[$0.index] >= $0.lengthBytes }.count
            parts.append("\(done)/\(selected.count)")
        }
        if let s = stats, s.totalBytes > 0 {
            parts.append("\(SizeFormatting.sizeText(s.progressBytes)) / \(SizeFormatting.sizeText(s.totalBytes))")
        }
        parts.append("↓ \(rate(stats?.downloadBps ?? 0))")
        parts.append(etaText(stats?.etaSeconds))
        return parts.joined(separator: " · ")
    }

    private func pausedTail(item: TorrentController.TorrentItem, pct: Int, stats: TorrentStats?) -> String {
        var parts: [String] = [t(.torrentPausedLabel), "\(pct)%"]
        if let s = stats, s.totalBytes > 0 {
            parts.append("\(SizeFormatting.sizeText(s.progressBytes)) / \(SizeFormatting.sizeText(s.totalBytes))")
        }
        return parts.joined(separator: " · ")
    }

    private func doneTail(stats: TorrentStats?, paused: Bool) -> String {
        var parts: [String] = []
        if let s = stats, s.totalBytes > 0 { parts.append(SizeFormatting.sizeText(s.totalBytes)) }
        if paused {
            parts.append(t(.torrentPausedLabel))
        } else {
            parts.append("↑ \(rate(stats?.uploadBps ?? 0))")
        }
        return "· " + parts.joined(separator: " · ")
    }

    private func removeConfirm(_ item: TorrentController.TorrentItem) -> some View {
        TorrentRemovalMenu(lang: lang, sourceAvailable: item.sourceFile != nil,
                           choose: { remove(item, choice: $0) },
                           cancel: { confirmingRemove = nil })
    }

    private func remove(_ item: TorrentController.TorrentItem, choice: TorrentController.RemovalChoice) {
        do {
            try torrent.remove(id: item.id, choice: choice)
            confirmingRemove = nil
        } catch {
            let alert = NSAlert()
            alert.messageText = t(.torrentSourceDeleteFailed).capitalizedFirst
            alert.informativeText = error.localizedDescription
            alert.alertStyle = .warning
            alert.runModal()
        }
    }

    private func removeChoice(deleteHelp: String, keepHelp: String, size: CGFloat,
                              onCancel: @escaping () -> Void,
                              choose: @escaping (_ deleteData: Bool) -> Void) -> some View {
        HStack(spacing: 10) {
            Button { choose(true) } label: {
                HoverLabel(text: t(.torrentRemoveDelete), size: size, color: Theme.error)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(deleteHelp)
            .layoutPriority(1)
            Spacer(minLength: 4)
            Button(action: onCancel) {
                HoverLabel(text: t(.quitCancel), size: size, color: Theme.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(t(.quitCancel))
            .layoutPriority(1)
            Button { choose(false) } label: {
                HoverLabel(text: t(.torrentRemoveTorrent), size: size, color: Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(keepHelp)
            .layoutPriority(1)
        }
    }

    // MARK: - Actions

    private func addTapped() {
        if let s = NSPasteboard.general.string(forType: .string),
           s.lowercased().hasPrefix("magnet:") {
            add(source: .link(s))
        } else {
            openTorrentPicker()
        }
    }

    private func openTorrentPicker() {
        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first
        guard let url = FilePicker.open(types: UTType(filenameExtension: "torrent").map { [$0] } ?? [],
                                        startIn: downloads).first,
              let data = try? Data(contentsOf: url) else { return }
        add(source: .file(data, url: url))
    }

    private func add(source: TorrentController.AddSource) {
        model.openTorrentAddSheet?(source)
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        Task {
            for provider in providers {
                guard let url = await loadFileURL(provider),
                      url.pathExtension.lowercased() == "torrent",
                      let data = try? Data(contentsOf: url) else { continue }
                add(source: .file(data, url: url))
            }
        }
        return true
    }

    private func loadFileURL(_ provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else if let url = item as? URL {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    // MARK: - Helpers

    private func rowIcon(_ symbol: String, help: String = "",
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverHighlight(5)
        .help(help)
    }

    private func rowPlayPause(paused: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Group {
                if paused {
                    PlayGlyph(color: Theme.textPrimary, box: 10)
                } else {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(t(paused ? .torrentResume : .torrentPause))
        .hoverHighlight(5)
    }

    private func shortName(_ name: String) -> String {
        let last = name.split(whereSeparator: { $0 == "/" }).last.map(String.init) ?? name
        return Substitutions.isolate(last, or: Substitutions.isolate(name))
    }

    private func rate(_ bps: Int64) -> String {
        let b = Double(max(0, bps))
        if b >= 1_000_000 { return String(format: "%.1f %@", b / 1_000_000, t(.unitMBs)) }
        if b >= 1000 { return String(format: "%.0f %@", b / 1000, t(.unitKBs)) }
        return "\(Int(b)) \(t(.unitBs))"
    }

    private func etaText(_ seconds: Int?) -> String {
        guard let s = seconds, s > 0 else { return "—" }
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        if h > 0 { return "\(h)\(t(.unitHour)) \(m)\(t(.unitMin))" }
        if m > 0 { return "\(m)\(t(.unitMin)) \(sec)\(t(.unitSec))" }
        return "\(sec)\(t(.unitSec))"
    }
}

struct TorrentRemovalMenu: View {
    let lang: AppLanguage
    let sourceAvailable: Bool
    let choose: (TorrentController.RemovalChoice) -> Void
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            choice(.torrentShortList, help: .torrentRemoveKeepHelp, .list)
            choice(.torrentShortSource, help: sourceAvailable ? .torrentRemoveSource : .torrentSourceUnavailable, .sourceFile)
                .disabled(!sourceAvailable)
                .opacity(sourceAvailable ? 1 : 0.45)
            choice(.torrentShortAll, help: .torrentRemoveDeleteHelp, .all)
            Spacer(minLength: 4)
            Button(action: cancel) {
                HoverLabel(text: L10n.t(.quitCancel, lang), size: 11, color: Theme.textTertiary)
                    .lineLimit(1)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private func choice(_ title: L10nKey, help: L10nKey,
                        _ value: TorrentController.RemovalChoice) -> some View {
        Button { choose(value) } label: {
            HoverLabel(text: L10n.t(title, lang), size: 11, color: Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(L10n.t(help, lang))
    }
}
