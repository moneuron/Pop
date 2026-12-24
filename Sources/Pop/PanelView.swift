import AppKit
import SwiftUI
import PopCore

struct PanelView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage(KeepAwakeController.keepDisplayKey) private var awakeKeepDisplay = true
    @AppStorage(TorrentController.showWhenEmptyKey) private var torrentShowWhenEmpty = true

    @State private var todosEditing = false
    @State private var chromeHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 0
    @State private var activationVersion = 0

    private let lang: AppLanguage = .en
    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    static let defaultModuleOrder = ModuleCatalog.defaultModuleOrder

    static func storedModuleOrder() -> [String] {
        ModuleCatalog.allIDs
    }

    static func storedModuleIsInactive(_ key: String) -> Bool {
        !ModuleActivation.isOn(key)
    }

    static func activateStoredModule(_ key: String) {
        ModuleActivation.set(key, active: true)
    }

    static func deactivateStoredModule(_ key: String) {
        ModuleActivation.set(key, active: false)
    }

    var body: some View {
        panelBody
            .onReceive(NotificationCenter.default.publisher(for: ModuleActivation.didChange)) { _ in
                activationVersion &+= 1
            }
    }

    // MARK: - Panel shell & sizing

    private var maxPanelHeight: CGFloat {
        PanelHeightLimit.ceiling(
            screenVisibleHeight: model.panelScreenVisibleHeight ?? NSScreen.main?.visibleFrame.height)
    }

    private var panelWidth: CGFloat {
        let screenLimit = NSScreen.screens.map { $0.visibleFrame.width - 32 }.min() ?? 800
        return min(screenLimit, 368)
    }

    private var panelBody: some View {
        VStack(spacing: 0) {
            chrome
                .background(chromeHeightReader)
            NativeHairline()
            panelScrollRegion
        }
        .frame(width: panelWidth)
        .background(Theme.panelBackground)
        .simultaneousGesture(TapGesture().onEnded {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                model.panelFocusChanged?()
            }
        })
        .onChange(of: todosEditing) { _, _ in syncKeyboardCapture() }
        .onDisappear {
            model.panelKeyboardCaptured = false
        }
    }

    private var chrome: some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                PopLogoMark()
                Text("Pop")
                    .font(Theme.font(.title, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
            }
            Spacer(minLength: 8)
            headerIcon("gearshape", help: t(.settingsTitle).capitalizedFirst) {
                model.openSettingsWindow?()
            }
            headerIcon("power", help: t(.menuQuit).capitalizedFirst) {
                model.requestQuit?()
            }
        }
        .frame(height: 24)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(width: panelWidth)
    }

    /// Pop's geometric lowercase "p" mark: vertical capsule stem + slightly detached Signal Coral bowl dot.
    private struct PopLogoMark: View {
        var body: some View {
            HStack(alignment: .top, spacing: 1.5) {
                Capsule()
                    .fill(Theme.textPrimary)
                    .frame(width: 2.8, height: 13.5)
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 7.2, height: 7.2)
            }
            .frame(height: 14, alignment: .center)
            .accessibilityHidden(true)
        }
    }

    private func headerIcon(_ symbol: String, help: String = "",
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverHighlight(6)
        .help(help)
    }

    @ViewBuilder private var panelScrollRegion: some View {
        if contentHeight == 0 || Snapshot.active {
            panelContent
                .background(contentHeightReader)
        } else {
            ScrollView(showsIndicators: false) {
                panelContent
                    .background(contentHeightReader)
            }
            .frame(height: max(0, min(contentHeight, maxPanelHeight - chromeHeight - 1)),
                   alignment: .top)
            .scrollDisabled(chromeHeight + 1 + contentHeight <= maxPanelHeight)
        }
    }

    /// Exact vertical order: 1. Awake -> 2. VPN -> 3. Keyboard Lock -> 4. To-Do -> 5. Torrents
    private var visibleModules: [String] {
        _ = activationVersion
        let hidden = ModuleActivation.inactiveModules()
        return ModuleCatalog.allIDs.filter { key in
            ModuleVisibility.isVisible(
                module: key,
                hidden: hidden,
                torrentCount: model.torrent.torrents.count,
                showTorrentWhenEmpty: torrentShowWhenEmpty)
        }
    }

    private var panelContent: some View {
        let modules = visibleModules
        return VStack(spacing: 0) {
            ForEach(Array(modules.enumerated()), id: \.element) { index, key in
                if index > 0 {
                    NativeHairline()
                        .padding(.horizontal, 16)
                }
                moduleContent(key)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
            }
        }
        .padding(.bottom, 4)
        .frame(width: panelWidth)
    }

    private var chromeHeightReader: some View {
        GeometryReader { geo in
            Color.clear
                .onAppear { updateChromeHeight(geo.size.height) }
                .onChange(of: geo.size.height) { _, h in updateChromeHeight(h) }
        }
    }

    private var contentHeightReader: some View {
        GeometryReader { geo in
            Color.clear
                .onAppear { updateContentHeight(geo.size.height) }
                .onChange(of: geo.size.height) { _, h in updateContentHeight(h) }
        }
    }

    private func syncKeyboardCapture() {
        let captured = todosEditing
        model.panelKeyboardCaptured = captured
        if !captured { model.panelFocusChanged?() }
    }

    private func updateChromeHeight(_ height: CGFloat) {
        let rounded = ceil(height)
        guard rounded > 0, abs(rounded - chromeHeight) > 0.5 else { return }
        DispatchQueue.main.async {
            chromeHeight = rounded
            reportPanelHeight()
        }
    }

    private func updateContentHeight(_ height: CGFloat) {
        let rounded = ceil(height)
        guard rounded > 0, abs(rounded - contentHeight) > 0.5 else { return }
        DispatchQueue.main.async {
            contentHeight = rounded
            reportPanelHeight()
        }
    }

    private func reportPanelHeight() {
        guard contentHeight > 0 else { return }
        let total = min(chromeHeight + 1 + contentHeight, maxPanelHeight)
        model.panelContentSizeChanged?(CGSize(width: panelWidth, height: total))
    }

    // MARK: - Modules

    @ViewBuilder private func moduleContent(_ key: String) -> some View {
        switch key {
        case "awake":
            keepAwakeSection
        case "vpn":
            VPNView(vpn: model.vpn, lang: lang)
                .id(model.themeVersion)
        case "keyboard":
            KeyboardLockView(lock: model.keyboardLock, lang: lang,
                             closePanel: { model.closePanel?() })
                .id(model.themeVersion)
        case "todos":
            TodosView(todos: model.todos, lang: lang,
                      onEditingChanged: { todosEditing = $0 })
                .id(model.themeVersion)
        case "torrent":
            TorrentView(torrent: model.torrent, lang: lang)
                .id(model.themeVersion)
        default:
            EmptyView()
        }
    }

    // MARK: - 1. Awake

    private var keepAwakeSection: some View {
        let awake = model.keepAwake
        return VStack(alignment: .leading, spacing: 8) {
            PopSectionHeader(t(.awakeOff)) {
                if awake.isActive {
                    Button {
                        awake.deactivate()
                    } label: {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Theme.accent)
                                .frame(width: 6, height: 6)
                            Text(awakeRemaining)
                                .font(Theme.digits(.caption, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Theme.accentSoft, in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .hoverDim()
                    .help(t(.menuDisableAwake))
                } else {
                    Text(t(.statusOff))
                        .font(Theme.font(.caption))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            // Preset pills: 15m, 30m, 1h, 2h, 4h, 8h, ∞
            HStack(spacing: 4) {
                ForEach(KeepAwakeController.options, id: \.label) { option in
                    let isActive = awake.isActive && awake.selected == option
                    let isInfinity = option.seconds == nil
                    PopPresetPill(
                        label: awakeOptionLabel(option),
                        active: isActive,
                        isInfinity: isInfinity,
                        helpText: isInfinity
                            ? t(.tipAwakeForever)
                            : t(.tipAwakeFor).replacingOccurrences(of: "{n}", with: awakeDurationText(option))
                    ) {
                        awake.toggle(option)
                    }
                }
            }

            // Display stays on toggle directly in Awake section
            HStack(spacing: 8) {
                Text(t(.awakeKeepDisplay))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 8)
                Theme.MiniSwitch(isOn: $awakeKeepDisplay)
                    .onChange(of: awakeKeepDisplay) { _, _ in
                        awake.refreshForSettingsChange()
                    }
            }
            .frame(minHeight: 22)

            // Closed-lid mode toggle with active, changing/loading, and error states
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Text(t(.awakeLid))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    if awake.lidChanging {
                        HStack(spacing: 4) {
                            PopSpinner(size: 10, color: Theme.accent)
                            Text(t(awake.pendingLidTarget == true ? .awakeLidEnabling : .awakeLidDisabling))
                                .font(Theme.font(.micro, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)
                                .lineLimit(1)
                        }
                    } else if awake.lidApplied {
                        Text(t(.statusActive))
                            .font(Theme.font(.micro, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Theme.accentSoft, in: Capsule())
                    }
                }
                Spacer(minLength: 8)
                Theme.MiniSwitch(isOn: Binding(
                    get: { awake.lidShown },
                    set: { _ in awake.toggleLid() }
                ))
                .opacity(awake.lidChanging ? 0.5 : 1)
                .disabled(awake.lidChanging)
                .accessibilityIdentifier("pop.awake.lid")
                .accessibilityValue(t(awake.pendingLidTarget.map {
                    $0 ? L10nKey.awakeLidEnabling : .awakeLidDisabling
                } ?? .awakeLid))
            }
            .frame(minHeight: 22)

            if let error = awake.lidError {
                PopInlineBanner(tone: .error, message: error, onDismiss: {
                    awake.clearLidError()
                })
            }
        }
    }

    private var awakeRemaining: String {
        guard model.keepAwake.isActive else { return "" }
        guard let remaining = model.keepAwake.remaining else { return "∞" }
        let minutes = max(1, Int((remaining / 60).rounded(.up)))
        if minutes >= 60 {
            let h = minutes / 60
            let m = minutes % 60
            return m == 0
                ? "\(h)\(t(.unitHour))"
                : "\(h)\(t(.unitHour)) \(String(format: "%02d", m))\(t(.unitMin))"
        }
        return "\(minutes)\(t(.unitMin))"
    }

    private func awakeOptionLabel(_ option: KeepAwakeController.Option) -> String {
        guard let seconds = option.seconds else { return "∞" }
        if seconds >= 3600 { return "\(Int(seconds) / 3600)\(t(.unitHour))" }
        return "\(Int(seconds) / 60)\(t(.unitMin))"
    }

    private func awakeDurationText(_ option: KeepAwakeController.Option) -> String {
        guard let seconds = option.seconds else { return "∞" }
        if seconds >= 3600 { return "\(Int(seconds) / 3600) \(t(.unitHour))" }
        return "\(Int(seconds) / 60) \(t(.unitMin))"
    }
}
