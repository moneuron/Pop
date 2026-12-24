import AppKit
import CoreServices
import SwiftUI
import PopCore

struct PanelView: View {
    private let standaloneSettings: Bool

    init(standaloneSettings: Bool = false) {
        self.standaloneSettings = standaloneSettings
    }

    @EnvironmentObject private var model: AppModel
    @AppStorage(TodosController.visibleRowsKey) private var todosVisibleRows = TodosController.defaultVisibleRows
    @AppStorage(SettingsKey.todoRemindBanner) private var todoRemindBanner = true
    @AppStorage(SettingsKey.todoRemindSound) private var todoRemindSound = true
    @AppStorage(SettingsKey.todoRemindMark) private var todoRemindMark = true
    @AppStorage(SettingsKey.todoImportantOnTop) private var todoImportantOnTop = false
    @AppStorage(SettingsKey.todoArchiveCompleted) private var todoArchiveCompleted = true
    @AppStorage(SettingsKey.firstWeekday) private var firstWeekday = FirstWeekday.auto
    @AppStorage(VPNController.visibleRowsKey) private var vpnVisibleRows = VPNController.defaultVisibleRows
    @AppStorage(SettingsKey.menuBarIconOnly) private var menuBarIconOnly = false
    @AppStorage(SettingsKey.coloredIndicators) private var coloredIndicators = true
    @AppStorage(SettingsKey.vpnMenuBarMark) private var vpnMenuBarMark = true
    @AppStorage(SettingsKey.vpnHoldOff) private var vpnHoldOff = true
    @AppStorage(SettingsKey.showWindowsInDock) private var showWindowsInDock = true
    @AppStorage(Theme.themeKey) private var themeRaw = "auto"
    @AppStorage(AppIcon.styleKey) private var appIconStyle = "dark"
    @AppStorage(KeepAwakeController.keepDisplayKey) private var awakeKeepDisplay = true
    @AppStorage(Sounds.enabledKey) private var appSoundsOn = true
    @AppStorage(TorrentController.downloadDirKey) private var torrentDownloadDir = ""
    @AppStorage(TorrentController.stopAtRatio1Key) private var torrentStopAtRatio1 = false
    @AppStorage(TorrentController.rateDownKey) private var torrentRateDown = 0
    @AppStorage(TorrentController.rateUpKey) private var torrentRateUp = 0
    @AppStorage(TorrentController.rateUnitKey) private var torrentRateUnitRaw = RateUnit.kb.rawValue
    @AppStorage(TorrentController.showWhenEmptyKey) private var torrentShowWhenEmpty = true

    @ObservedObject private var permissions = AccessibilityWatch.shared
    @State private var launchAtLogin = false
    @State private var settingsSection = Snapshot.settingsSectionForRender
    @State private var settingsQuery = Snapshot.settingsQueryForRender
    @State private var todosEditing = false
    @State private var confirmModuleOff: String?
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
        if standaloneSettings {
            settingsScreen
                .id(model.themeVersion)
                .frame(width: Snapshot.active ? 940 : nil)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.panelBackground)
                .overlay { moduleOffConfirmLayer }
                .onAppear { consumeSettingsSectionRequest() }
                .onChange(of: model.settingsSectionRequest) { _, _ in consumeSettingsSectionRequest() }
                .onReceive(NotificationCenter.default.publisher(for: ModuleActivation.didChange)) { _ in
                    activationVersion &+= 1
                }
        } else {
            panelBody
                .overlay { moduleOffConfirmLayer }
                .onReceive(NotificationCenter.default.publisher(for: ModuleActivation.didChange)) { _ in
                    activationVersion &+= 1
                }
        }
    }

    private func consumeSettingsSectionRequest() {
        guard let request = model.settingsSectionRequest else { return }
        settingsSection = request
        model.settingsSectionRequest = nil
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
        VStack(spacing: 12) {
            permissionBanner
            header
        }
        .onAppear {
            permissions.refresh()
            if permissions.alert == .stale { model.keyboardLock.remeasure() }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(width: panelWidth)
    }

    @ViewBuilder private var permissionBanner: some View {
        if permissions.showsBanner {
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.accentYellow)
                Text(t(.permNoAccess))
                    .font(Theme.font(.caption))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button {
                    PermissionRepair.askByHand(.accessibility)
                } label: {
                    HoverLabel(text: t(.permGrant), size: 10, color: Theme.accentYellow)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.permGrant))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.rowBg, in: RoundedRectangle(cornerRadius: 9))
            .transition(.opacity)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Spacer()
            headerIcon("gearshape", help: t(.settingsTitle)) {
                model.openSettingsWindow?()
            }
            headerIcon("power", help: t(.menuQuit)) {
                model.requestQuit?()
            }
        }
        .frame(height: 24)
    }

    private func headerIcon(_ symbol: String, help: String = "",
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textTertiary)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverHighlight()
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
            .frame(height: max(0, min(contentHeight, maxPanelHeight - chromeHeight)),
                   alignment: .top)
            .scrollDisabled(chromeHeight + contentHeight <= maxPanelHeight)
        }
    }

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
        return VStack(spacing: 16) {
            if modules.isEmpty {
                Text(t(.tabEmptyHint))
                    .font(Theme.font(.callout))
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
            } else {
                ForEach(Array(modules.enumerated()), id: \.element) { index, key in
                    if index == 0 {
                        moduleBlock(key)
                    } else {
                        VStack(spacing: 16) {
                            Rectangle()
                                .fill(Theme.divider)
                                .frame(height: 1)
                            moduleBlock(key)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 18)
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
        let total = min(chromeHeight + contentHeight, maxPanelHeight)
        model.panelContentSizeChanged?(CGSize(width: panelWidth, height: total))
    }

    // MARK: - Modules

    @ViewBuilder private func moduleBlock(_ key: String) -> some View {
        moduleContent(key)
            .help(moduleHint(key))
            .contextMenu {
                Button {
                    requestModuleOff(key)
                } label: {
                    Label(t(.moduleDisable).capitalizedFirst, systemImage: "power")
                }
            }
    }

    @ViewBuilder private func moduleContent(_ key: String) -> some View {
        switch key {
        case "awake": keepAwakeSection
        case "torrent":
            TorrentView(torrent: model.torrent, lang: lang)
                .id(model.themeVersion)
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
        default: EmptyView()
        }
    }

    private func moduleIsActive(_ key: String) -> Bool {
        _ = activationVersion
        return ModuleActivation.isOn(key)
    }

    private var moduleActivity: ModuleShutdown.Activity {
        let now = Date()
        let downloading = model.torrent.torrents.filter {
            !($0.optimisticPaused ?? ($0.pausedByPolicy || $0.stats?.state == .paused))
        }
        return ModuleShutdown.Activity(
            keepAwakeActive: model.keepAwake.hasModuleWork,
            activeDownloads: downloading.count,
            armedReminders: model.todos.list.items.filter {
                (RemindSchedule.effectiveFiring($0).map { $0 > now }) ?? false
            }.count)
    }

    private func requestModuleOff(_ key: String) {
        if ModuleShutdown.needsConfirmation(module: key, activity: moduleActivity) {
            confirmModuleOff = key
        } else {
            ModuleActivation.set(key, active: false)
        }
    }

    private func turnModuleOff(_ key: String) {
        stopModuleWork(key)
        ModuleActivation.set(key, active: false)
        confirmModuleOff = nil
    }

    private func stopModuleWork(_ key: String) {
        switch key {
        case "awake": model.keepAwake.stopForModuleOff()
        case "torrent":
            for torrent in model.torrent.torrents { model.torrent.pause(id: torrent.id) }
            model.torrent.stopEngine()
        default: break
        }
    }

    private func moduleOffMessage(_ key: String) -> String? {
        switch ModuleShutdown.consequence(module: key, activity: moduleActivity) {
        case .countdownStops: return t(.moduleOffCountdown)
        case .sleepAllowedAgain: return t(.moduleOffAwake)
        case .openStretchFiled: return t(.moduleOffTracker)
        case .downloadsPause: return t(.moduleOffTorrent)
        case .jobFinishesInItsWindow: return t(.moduleOffJob)
        case .remindersGoQuiet: return t(.moduleOffReminders)
        case nil: return nil
        }
    }

    @ViewBuilder private var moduleOffConfirmLayer: some View {
        if let key = confirmModuleOff, let message = moduleOffMessage(key) {
            ZStack {
                Color.black.opacity(0.32)
                    .ignoresSafeArea()
                    .onTapGesture { confirmModuleOff = nil }
                VStack(alignment: .leading, spacing: 12) {
                    Text(message)
                        .font(Theme.font(.callout))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 12) {
                        Spacer()
                        Button {
                            confirmModuleOff = nil
                        } label: {
                            HoverLabel(text: t(.quitCancel), size: 11, color: Theme.textSecondary)
                        }
                        .buttonStyle(.plain)
                        Button {
                            turnModuleOff(key)
                        } label: {
                            HoverLabel(text: t(.moduleTurnOff), size: 11, weight: .semibold, color: Theme.accentRed)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .frame(maxWidth: 280)
                .background(Theme.background, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.divider, lineWidth: 1))
            }
        }
    }

    private func moduleHint(_ key: String) -> String {
        guard let purpose = ModulePresentation.purposeKey(key) else { return "" }
        return "\(moduleTitle(key)): \(t(purpose))"
    }

    private func moduleTitle(_ key: String) -> String {
        switch key {
        case "awake": return t(.awakeOff)
        case "torrent": return t(.torrentLabel)
        case "vpn": return t(.vpnLabel)
        case "keyboard": return t(.keylockLabel)
        case "todos": return t(.todosLabel)
        default: return key
        }
    }

    // MARK: - Keep awake

    private var keepAwakeSection: some View {
        let awake = model.keepAwake
        return VStack(spacing: 12) {
            HStack(spacing: 6) {
                Button {
                    if awake.isActive {
                        awake.deactivate()
                    } else if let longest = KeepAwakeController.options.last {
                        awake.activate(longest)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: awake.isActive ? "moon.fill" : "moon")
                            .font(.system(size: 12))
                        Text(awake.isActive ? awakeRemaining : t(.awakeOff))
                            .font(Theme.mono(awakeRemaining == "∞" && awake.isActive ? 16 : 11,
                                             weight: awakeRemaining == "∞" && awake.isActive
                                                 ? .medium
                                                 : (awake.isActive ? .semibold : .medium)))
                            .lineLimit(1)
                            .fixedSize()
                    }
                    .foregroundStyle(awake.isActive ? Theme.editing : Theme.textSecondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 4)
                HStack(spacing: 5) {
                    ForEach(KeepAwakeController.options, id: \.label) { option in
                        awakeChip(option)
                    }
                }
                Button {
                    awake.toggleLid()
                } label: {
                    lidGlyph(
                        closed: false,
                        color: awake.lidShown
                            ? Theme.editing
                            : (awake.isActive ? Theme.textSecondary : Theme.textTertiary)
                    )
                    .frame(width: 24, height: 20)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hoverHighlight(4)
                .help(t(awake.pendingLidTarget.map { $0 ? L10nKey.awakeLidEnabling : .awakeLidDisabling } ?? .awakeLid))
                .accessibilityIdentifier("pop.awake.lid")
                .accessibilityValue(t(awake.pendingLidTarget.map { $0 ? L10nKey.awakeLidEnabling : .awakeLidDisabling } ?? .awakeLid))
                .padding(.leading, 1)
            }
        }
    }

    private func lidGlyph(closed: Bool, color: Color) -> some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let stroke = StrokeStyle(lineWidth: 1.4, lineCap: .round)
            let baseY = h * 0.82
            if closed {
                var base = Path()
                base.move(to: CGPoint(x: 2, y: baseY))
                base.addLine(to: CGPoint(x: w - 2, y: baseY))
                ctx.stroke(base, with: .color(color), style: stroke)
                var lid = Path()
                lid.move(to: CGPoint(x: 2, y: baseY - 3.2))
                lid.addLine(to: CGPoint(x: w - 2, y: baseY - 3.2))
                ctx.stroke(lid, with: .color(color), style: stroke)
                return
            }
            let hinge = CGPoint(x: w * 0.24, y: baseY)
            var base = Path()
            base.move(to: hinge)
            base.addLine(to: CGPoint(x: w - 1.5, y: baseY))
            ctx.stroke(base, with: .color(color), style: stroke)
            let screenLength = baseY - 1.5
            let top = CGPoint(x: hinge.x - screenLength * 0.31,
                              y: hinge.y - screenLength * 0.95)
            var screen = Path()
            screen.move(to: hinge)
            screen.addLine(to: top)
            ctx.stroke(screen, with: .color(color), style: stroke)
            let arcStart = CGPoint(x: w * 0.38, y: h * 0.18)
            let arcEnd = CGPoint(x: w * 0.76, y: h * 0.60)
            let control = CGPoint(x: w * 0.82, y: h * 0.16)
            var arc = Path()
            arc.move(to: arcStart)
            arc.addQuadCurve(to: arcEnd, control: control)
            ctx.stroke(arc, with: .color(color),
                       style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
            var head = Path()
            head.move(to: CGPoint(x: arcEnd.x - 2.6, y: arcEnd.y - 2.4))
            head.addLine(to: arcEnd)
            head.addLine(to: CGPoint(x: arcEnd.x + 2.6, y: arcEnd.y - 2.4))
            ctx.stroke(head, with: .color(color),
                       style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
        }
        .frame(width: 20, height: 14)
    }

    private var awakeRemaining: String {
        guard model.keepAwake.isActive else { return "" }
        guard let remaining = model.keepAwake.remaining else { return "∞" }
        let minutes = max(1, Int((remaining / 60).rounded(.up)))
        if minutes >= 60 {
            return "\(minutes / 60)\(t(.unitHour))\(String(format: "%02d", minutes % 60))\(t(.unitMin))"
        }
        return "\(minutes)\(t(.unitMin))"
    }

    private func awakeOptionLabel(_ option: KeepAwakeController.Option) -> String {
        guard let seconds = option.seconds else { return "∞" }
        if seconds >= 3600 { return "\(Int(seconds) / 3600)\(t(.unitHour))" }
        return "\(Int(seconds) / 60)"
    }

    private func awakeDurationText(_ option: KeepAwakeController.Option) -> String {
        guard let seconds = option.seconds else { return "∞" }
        if seconds >= 3600 { return "\(Int(seconds) / 3600) \(t(.unitHour))" }
        return "\(Int(seconds) / 60) \(t(.unitMin))"
    }

    private func awakeChip(_ option: KeepAwakeController.Option) -> some View {
        let isActive = model.keepAwake.isActive && model.keepAwake.selected == option
        let isInfinity = option.seconds == nil
        return Button {
            model.keepAwake.toggle(option)
        } label: {
            Text(awakeOptionLabel(option))
                .font(Theme.mono(isInfinity ? 15 : 11, weight: .medium))
                .foregroundStyle(isActive ? Theme.textPrimary : Theme.textSecondary)
                .lineLimit(1)
                .offset(y: isInfinity ? -1 : 0)
                .frame(minWidth: 18)
                .padding(.horizontal, 3)
                .frame(height: 22)
                .overlay(
                    RoundedRectangle(cornerRadius: 3)
                        .stroke(isActive ? Theme.controlStroke : .clear, lineWidth: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isInfinity
              ? t(.tipAwakeForever)
              : t(.tipAwakeFor).replacingOccurrences(of: "{n}", with: awakeDurationText(option)))
    }

    // MARK: - Settings

    private var settingsScreen: some View {
        HStack(alignment: .top, spacing: 0) {
            SettingsSidebar(lang: lang, selection: $settingsSection,
                            query: $settingsQuery)

            Rectangle()
                .fill(Theme.divider)
                .frame(width: 1)

            SnapshotAwareScroll {
                settingsPage
                    .padding(24)
                    .frame(maxWidth: 680, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder private var settingsPage: some View {
        switch SettingsSelection(id: settingsSection) {
        case .general:
            page("gearshape", t(.aboutTabGeneral)) { generalBasics }
        case .menuBar:
            page("menubar.rectangle", t(.barTitle)) { MenuBarSettingsView(lang: lang) }
        case .permissions:
            page("lock.shield", t(.permTab)) {
                PermissionsView(lang: lang,
                                removeLidRule: { model.keepAwake.removeLidRule() })
            }
        case .about:
            page("info.circle", t(.aboutTitle)) { aboutPage }
        case .module(let key):
            modulePage(key)
        }
    }

    private func page<Content: View>(_ icon: String, _ title: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            pageHeader(icon: icon, title: title, subtitle: nil)
            content()
        }
    }

    @ViewBuilder private func moduleSettings(_ key: String) -> some View {
        switch key {
        case "awake": awakeSettings
        case "todos": todosSettings
        case "vpn": vpnSettings
        case "torrent": torrentSettings
        default: EmptyView()
        }
    }

    @ViewBuilder private func modulePage(_ key: String) -> some View {
        let switchable = ModulePresentation.titleKey(key) != nil
        let on = !switchable || moduleIsActive(key)
        VStack(alignment: .leading, spacing: 10) {
            pageHeader(icon: ModulePresentation.icon(key),
                       title: moduleTitle(key),
                       subtitle: ModulePresentation.purposeKey(key).map { t($0) })

            SettingsCard {
                if switchable {
                    switchSetting(t(.moduleEnable), isOn: Binding(
                        get: { moduleIsActive(key) },
                        set: { enable in
                            if enable { ModuleActivation.set(key, active: true) }
                            else { requestModuleOff(key) }
                        }))
                }
                if on, ModuleCatalog.hasSettings(key) {
                    if switchable { SettingsRule() }
                    moduleSettings(key)
                }
            }

            let how = ModulePresentation.howKeys(key)
            if !how.isEmpty {
                Rectangle()
                    .fill(Theme.divider)
                    .frame(height: 1)
                    .padding(.top, 14)
                settingsSectionHeader(t(.moduleHowTitle))
                    .padding(.top, 6)
                DocView(text: key == "awake" ? L10n.awakeHelp(lang) : how.map { t($0) }.joined(separator: "\n\n"))
                    .padding(.top, 6)
            }
        }
    }

    private func pageHeader(icon: String, title: String, subtitle: String?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Theme.chipBg))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(Theme.mono(15, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    if let subtitle {
                        Text(subtitle)
                            .font(Theme.font(.caption))
                            .foregroundStyle(Theme.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            Rectangle()
                .fill(Theme.divider)
                .frame(height: 1)
        }
        .padding(.bottom, 6)
    }

    private var generalBasics: some View {
        VStack(alignment: .leading, spacing: 10) {
            SettingsCard {
                HStack {
                    Text(t(.themeLabel))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    themeIcon("auto", "circle.lefthalf.filled", t(.themeAuto))
                    themeIcon("dark", "moon", t(.themeDark))
                    themeIcon("light", "sun.max", t(.themeLight))
                }

                SettingsRule()
                HStack {
                    Text(t(.launchAtLogin))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    Theme.MiniSwitch(isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, on in
                            setLaunchAtLogin(on)
                        }
                }
                .onAppear {
                    if let known = LaunchAtLogin.shared.known { launchAtLogin = known }
                    Task {
                        if let actual = await LaunchAtLogin.shared.read(), actual != launchAtLogin { launchAtLogin = actual }
                    }
                }

                SettingsRule()
                soundsSettings
            }

            SettingsGroupLabel(title: t(.groupAppearance))
                .padding(.top, 8)
            SettingsCard {
                HStack {
                    Text(t(.appIconLabel))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer()
                    appIconChip(dark: false)
                    appIconChip(dark: true)
                }

                SettingsRule()
                switchSetting(t(.menuBarIconOnly), isOn: $menuBarIconOnly)
                SettingsRule()
                SettingsSwitchRow(t(.coloredIndicators), note: t(.coloredIndicatorsNote),
                                  isOn: $coloredIndicators)
                .disabled(menuBarIconOnly)
                .opacity(menuBarIconOnly ? 0.45 : 1)

                SettingsRule()
                SettingsSwitchRow(t(.windowsInDock), note: t(.windowsInDockNote),
                                  isOn: $showWindowsInDock)
            }
        }
    }

    private var soundsSettings: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text(t(.muteAllLabel))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 12)
                Theme.MiniSwitch(isOn: $appSoundsOn)
            }
            SettingsNote(text: t(.muteAllNote))
                .padding(.trailing, SettingsNoteLayout.controlReserve)
        }
    }

    private var todosSettings: some View {
        VStack(spacing: 14) {
            visibleRowsSetting(stored: $todosVisibleRows)
            switchSetting(t(.settingsImportantOnTop), isOn: $todoImportantOnTop)
            switchSetting(t(.settingsArchiveCompleted), isOn: $todoArchiveCompleted)
            switchSetting(t(.settingsRemindBanner), isOn: $todoRemindBanner)
            switchSetting(t(.settingsRemindSound), isOn: $todoRemindSound)
            switchSetting(t(.settingsRemindMark), isOn: $todoRemindMark)
            firstWeekdaySetting
        }
    }

    private var vpnSettings: some View {
        VStack(spacing: 14) {
            HStack {
                Text(t(.clipVisibleRows))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                NumericField(value: $vpnVisibleRows, range: 1...10)
            }
            switchSetting(t(.settingsVpnMark), isOn: $vpnMenuBarMark)
            switchSetting(t(.settingsVpnHoldOff), isOn: $vpnHoldOff)
            SettingsNote(text: t(.settingsVpnHoldOffNote))
        }
    }

    private var torrentRateUnit: RateUnit { RateUnit(rawValue: torrentRateUnitRaw) ?? .kb }

    private var torrentSettings: some View {
        VStack(spacing: 14) {
            HStack {
                Text(t(.torrentFolderLabel))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                SettingChip(t(.convDestDownloads), active: torrentDownloadDir.isEmpty) {
                    torrentDownloadDir = ""
                }
                Button {
                    chooseTorrentFolder()
                } label: {
                    Text(torrentDownloadDir.isEmpty
                        ? "…"
                        : Substitutions.isolate(
                            URL(fileURLWithPath: torrentDownloadDir).lastPathComponent, or: "…"))
                        .font(Theme.font(.caption))
                        .foregroundStyle(torrentDownloadDir.isEmpty ? Theme.textTertiary : Theme.textPrimary)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            torrentDownloadDir.isEmpty ? .clear : Theme.chipBg,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5)
                                .stroke(torrentDownloadDir.isEmpty ? Theme.divider : Theme.controlStroke, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.torrentFolderLabel))
                .hoverHighlight(5)
            }

            HStack {
                Text(t(.torrentStopRatio))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Theme.MiniSwitch(isOn: $torrentStopAtRatio1)
            }

            HStack {
                Text(t(.torrentRateLabel))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Image(systemName: "arrow.down")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                RateLimitField(kb: $torrentRateDown, unit: torrentRateUnit)
                Image(systemName: "arrow.up")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
                RateLimitField(kb: $torrentRateUp, unit: torrentRateUnit)
                SettingChip(t(.unitKBs), active: torrentRateUnit == .kb) {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    torrentRateUnitRaw = RateUnit.kb.rawValue
                }
                SettingChip(t(.unitMBs), active: torrentRateUnit == .mb) {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    torrentRateUnitRaw = RateUnit.mb.rawValue
                }
            }
            HStack {
                Spacer(minLength: 0)
                Text(t(.torrentRateHint))
                    .font(Theme.font(.micro))
                    .foregroundStyle(Theme.textTertiary)
            }

            HStack {
                Text(t(.torrentShowWhenEmpty))
                    .font(Theme.font(.body))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Theme.MiniSwitch(isOn: $torrentShowWhenEmpty)
            }

            DefaultHandlerCard(
                label: t(.torrentMakeDefault),
                isDefault: { Self.popOpensTorrents },
                claim: { makePopDefaultForTorrent() },
                doneLabel: t(.defaultHandlerDone))
        }
    }

    static var popOpensTorrents: Bool {
        let ours = Bundle.storageIdentifier
        let file = LSCopyDefaultRoleHandlerForContentType(
            "org.bittorrent.torrent" as CFString, .all)?.takeRetainedValue() as String?
        let scheme = URL(string: "magnet:?xt=urn:btih:0")
            .flatMap { NSWorkspace.shared.urlForApplication(toOpen: $0) }
            .flatMap { Bundle(url: $0)?.bundleIdentifier }
        return file?.caseInsensitiveCompare(ours) == .orderedSame
            && scheme?.caseInsensitiveCompare(ours) == .orderedSame
    }

    private func makePopDefaultForTorrent() {
        let bundleID = Bundle.storageIdentifier
        LSSetDefaultRoleHandlerForContentType(
            "org.bittorrent.torrent" as CFString, .all, bundleID as CFString)
        LSSetDefaultHandlerForURLScheme("magnet" as CFString, bundleID as CFString)
    }

    private func chooseTorrentFolder() {
        if let url = FilePicker.open(.folders).first { torrentDownloadDir = url.path }
    }

    private var awakeSettings: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    Text(t(.awakeKeepDisplay))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 12)
                    Theme.MiniSwitch(isOn: $awakeKeepDisplay)
                        .onChange(of: awakeKeepDisplay) { _, _ in
                            model.keepAwake.refreshForSettingsChange()
                        }
                }
                SettingsNote(text: t(.awakeKeepDisplayNote))
                    .padding(.trailing, SettingsNoteLayout.controlReserve)
            }
        }
    }

    private var aboutPage: some View {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        return VStack(alignment: .leading, spacing: 14) {
            SettingsCard(spacing: 10) {
                HStack(spacing: 12) {
                    Image(nsImage: AppIcon.preview(dark: AppIcon.isDark))
                        .resizable()
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pop")
                            .font(Theme.font(.display, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text("\(t(.versionLabel)) \(version)")
                            .font(Theme.font(.callout))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Text(t(.aboutHowBody))
                    .font(Theme.font(.callout))
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var firstWeekdaySetting: some View {
        HStack {
            Text(t(.settingsFirstWeekday))
                .font(Theme.font(.body))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Menu {
                Button(t(.settingsAuto)) { firstWeekday = .auto }
                Divider()
                Button(FirstWeekday.name(for: 2)) { firstWeekday = .monday }
                Button(FirstWeekday.name(for: 1)) { firstWeekday = .sunday }
            } label: {
                Text(firstWeekday == .auto
                     ? "\(t(.settingsAuto)) · \(FirstWeekday.name(for: FirstWeekday.auto.weekdayNumber))"
                     : firstWeekday.label)
                    .font(Theme.font(.callout))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    private func settingsSectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(Theme.font(.title, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
        }
    }

    private func switchSetting(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(Theme.font(.body))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Theme.MiniSwitch(isOn: isOn)
        }
        .help(title)
    }

    private func visibleRowsSetting(stored: Binding<Int>) -> some View {
        HStack {
            Text(t(.visibleRowsLabel))
                .font(Theme.font(.body))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            VisibleRowsField(stored: stored)
        }
    }

    private func themeIcon(_ raw: String, _ symbol: String, _ label: String) -> some View {
        SettingChip(active: themeRaw == raw, action: {
            themeRaw = raw
            model.refreshTheme?()
        }) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(minWidth: 15)
        }
        .help(label)
    }

    private func appIconChip(dark: Bool) -> some View {
        let active = (appIconStyle != "light") == dark
        return Button {
            appIconStyle = dark ? "dark" : "light"
            AppIcon.apply()
        } label: {
            Image(nsImage: AppIcon.preview(dark: dark))
                .padding(3)
                .overlay(
                    RoundedRectangle(cornerRadius: 9)
                        .stroke(active ? Theme.textPrimary : Theme.divider, lineWidth: active ? 1.5 : 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverDim()
    }

    private func setLaunchAtLogin(_ on: Bool) {
        Task {
            if let actual = await LaunchAtLogin.shared.set(on), actual != on { launchAtLogin = actual }
        }
    }
}
