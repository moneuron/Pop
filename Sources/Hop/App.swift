import AppKit
import Combine
import SwiftUI
import HopCore
import OSLog

/// What asked Hop to quit, for the line `applicationShouldTerminate` logs.
@MainActor
enum QuitCause {
    static var current = "not from Hop"
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let launchLog = Logger(subsystem: "com.antonshakirov.hop", category: "Launch")
    lazy var model = AppModel()
    private let reminders = ReminderScheduler()
    private var todosWatcher: FileWatcher?
    private var reminderTicker: Timer?
    private var safeStatusItem: NSStatusItem?
    private var safeUpdater: UpdateChecker?
    private var safeStatusSink: AnyCancellable?
    private var statusController: StatusItemController?
    private var onboardingWindow: NSWindow?
    private var settingsWindow: NSWindow?
    private var palette: CommandPaletteController?
    private var paletteKeyMonitor: Any?
    private var torrentAddWindow: NSWindow?
    private var quitWindow: NSWindow?
    private var dockWindowSink: Any?
    private var iconRefresh: DispatchWorkItem?

    // MARK: - Dock presence

    private var dockWindows: [NSWindow] {
        [settingsWindow, torrentAddWindow, onboardingWindow].compactMap { $0 }
    }

    private var wantsDockIcon: Bool {
        UserDefaults.standard.object(forKey: SettingsKey.showWindowsInDock) as? Bool ?? true
    }

    private func enterDockMode() {
        guard !Snapshot.active, wantsDockIcon,
              NSApp.activationPolicy() != .regular else { return }
        NSApp.setActivationPolicy(.regular)
    }

    private func leaveDockModeIfIdle() {
        guard !Snapshot.active, NSApp.activationPolicy() != .accessory,
              !dockWindows.contains(where: \.isVisible) else { return }
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication,
                                       hasVisibleWindows: Bool) -> Bool {
        guard let window = dockWindows.first(where: \.isMiniaturized)
                ?? dockWindows.first(where: \.isVisible)
                ?? dockWindows.first else { return false }
        window.deminiaturize(nil)
        enterDockMode()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        return false
    }

    private func startReminders() {
        guard !Snapshot.active else { return }
        let todos = model.todos
        todos.onRemindersChanged = { [weak self] list in self?.reminders.reschedule(list) }
        reminders.install(todos: todos)
        todos.reconcile()

        let ticker = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in
            Task { @MainActor in todos.reconcile() }
        }
        ticker.tolerance = 10
        reminderTicker = ticker

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in todos.reconcile() }
        }
    }

    private func startTodosWatcher() {
        guard !Snapshot.active else { return }
        let todos = model.todos
        let watcher = FileWatcher(url: todos.storeDirectory.appendingPathComponent("todos.json")) {
            Task { @MainActor in todos.reloadFromDisk() }
        }
        watcher.start()
        todosWatcher = watcher
    }

    private func observeDockWindowClosing() {
        dockWindowSink = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let closing = note.object as? NSWindow else { return }
            MainActor.assumeIsolated {
                guard let self, self.dockWindows.contains(where: { $0 === closing }) else { return }
                DispatchQueue.main.async { [weak self] in self?.leaveDockModeIfIdle() }
            }
        }
    }

    private static func dropOwnHTTPCache() {
        let done = "httpCacheDropped"
        guard !UserDefaults.standard.bool(forKey: done) else { return }
        UserDefaults.standard.set(true, forKey: done)
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        guard let ours = caches?.appendingPathComponent(Bundle.storageIdentifier) else { return }
        for name in ["Cache.db", "Cache.db-shm", "Cache.db-wal", "fsCachedData"] {
            try? FileManager.default.removeItem(at: ours.appendingPathComponent(name))
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let wizardPending = FirstRun.needsWizard(
            domain: UserDefaults.standard.persistentDomain(forName: Bundle.storageIdentifier) ?? [:])

        NSApp.setActivationPolicy(.accessory)
        PermissionRepair.resetEverythingOnce()
        AccessibilityWatch.shared.refresh()
        UserDefaults.standard.register(defaults: ["NSInitialToolTipDelay": 1000])
        URLCache.shared = URLCache(memoryCapacity: 0, diskCapacity: 0, diskPath: nil)
        Self.dropOwnHTTPCache()
        SoleInstance.claim()

        let crashLoop = LaunchGuard.registerLaunch()
        DispatchQueue.main.asyncAfter(deadline: .now() + LaunchGuard.stableAfter) {
            LaunchGuard.markStable()
        }
        if crashLoop || CommandLine.arguments.contains("--safe-mode") {
            enterSafeMode()
            return
        }

        UserDefaults.standard.register(defaults: [
            KeepAwakeController.keepDisplayKey: true,
        ])
        UserDefaults.standard.register(defaults: SettingsKey.registeredDefaults)

        syncSystemTheme()
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.syncSystemTheme() }
        }

        observeDockWindowClosing()

        statusController = StatusItemController(model: model)
        ModuleActivation.announceChange()
        startReminders()
        startTodosWatcher()

        let hotkeys = HotkeyManager.shared
        hotkeys.setHandler(ModuleCatalog.panelAction) { [weak self] in
            self?.statusController?.togglePanel()
        }
        for (module, handler) in moduleHotkeyHandlers() {
            guard let action = ModuleCatalog.open(module) else { continue }
            hotkeys.setHandler(action, handler)
        }

        palette = CommandPaletteController { [weak self] action in
            guard let self else { return }
            switch action {
            case .settings(let section):
                self.model.settingsSectionRequest = section
                self.showSettingsWindow()
            case .handbook:
                self.model.settingsSectionRequest = SettingsSelection.guide.id
                self.showSettingsWindow()
            case .replayOnboarding:
                NotificationCenter.default.post(name: .init("hop.continueOnboarding"), object: nil)
            }
        }
        paletteKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self,
                  event.keyCode == 40, event.modifierFlags.contains(.command),
                  !event.modifierFlags.contains(.option),
                  !event.modifierFlags.contains(.control),
                  !event.modifierFlags.contains(.shift) else { return event }
            if let editor = event.window?.firstResponder as? NSTextView, editor.hasMarkedText() {
                return event
            }
            self.palette?.toggle()
            return nil
        }

        let model = self.model
        model.updater.installationAllowed = { !model.hasActiveUpdateWork }
        model.updater.prepareRelaunch = { try model.keepAwake.stashForRelaunch() }
        model.updater.cancelRelaunch = { model.keepAwake.cancelRelaunch() }
        model.updater.relaunchReady = { model.keepAwake.validateRelaunch() }
        model.updater.startAutoChecks { critical in
            return UpdateInstallPolicy.canInstall(
                critical: critical,
                timerBusy: false,
                keepAwakeActive: model.keepAwake.isActive,
                panelOpen: model.isPanelOpen?() ?? false,
                converterBusy: false,
                secondsSinceInteraction: model.activity.secondsSinceInteraction(),
                operationsBusy: model.hasActiveUpdateWork,
                keepAwakeEndless: model.keepAwake.isActive && model.keepAwake.until == nil
            )
        }

        model.openSettingsWindow = { [weak self] in
            self?.showSettingsWindow()
        }
        PermissionRepair.openPermissionsPage = { [weak self] in
            guard let self, UserDefaults.standard.bool(forKey: "onboardingDone") else { return }
            self.model.settingsSectionRequest = SettingsSelection.permissions.id
            self.showSettingsWindow()
        }
        model.openTorrentAddSheet = { [weak self] source in
            self?.showTorrentAddWindow(source)
        }
        model.requestQuit = { [weak self] in
            self?.requestQuit()
        }
        model.raiseOpenWindows = { [weak self] in
            guard let self else { return }
            let ours = Set([settingsWindow, torrentAddWindow].compactMap { $0 })
            for window in NSApp.orderedWindows.reversed()
            where ours.contains(window) && window.isVisible {
                window.orderFrontRegardless()
            }
        }
        AppIcon.apply()
        model.refreshTheme = { [weak self] in
            self?.applyAppTheme()
        }

        let defaults = UserDefaults.standard
        if !wizardPending {
            defaults.set(true, forKey: "onboardingDone")
        }
        if HotkeyDefaultSeed.run(defaults: defaults, freshInstall: wizardPending,
                                 actions: ModuleCatalog.allActions) > 0 {
            HotkeyManager.shared.refreshModuleHotkeys()
        }
        DonationBanner.stampForUpdater(defaults, onboardingDone: defaults.bool(forKey: "onboardingDone"), now: Date())

        if !defaults.bool(forKey: "onboardingDone") {
            showOnboarding()
        }
        NotificationCenter.default.addObserver(
            forName: .init("hop.continueOnboarding"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.onboardingWindow == nil else { return }
                self.showOnboarding()
            }
        }

        if let section = AppRelaunch.pendingSettingsSection(),
           defaults.bool(forKey: "onboardingDone") {
            model.settingsSectionRequest = section
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.showSettingsWindow()
            }
        }

        PanelView.retireSatisfiedAnnouncements()
        flushPendingOpens()

        Task {
            if let bin = model.torrent.installer.installedBinaryURL() {
                await TorrentEngineProcess.reapOrphanedEngines(binary: bin)
            }
            await model.torrent.restore()
        }
    }

    private func moduleHotkeyHandlers() -> [String: () -> Void] {
        [
            "awake": { [weak self] in
                guard let awake = self?.model.keepAwake else { return }
                self?.model.activity.note()
                if awake.isActive {
                    awake.deactivate()
                } else if let longest = KeepAwakeController.options.last {
                    awake.activate(longest)
                }
            },
            "keyboard": { [weak self] in
                self?.model.activity.note()
                self?.model.keyboardLock.lock()
            },
        ]
    }

    private func showSettingsWindow() {
        model.activity.note()
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 940, height: 640),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered, defer: false
            )
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = false
            window.isReleasedWhenClosed = false
            let host = NSHostingController(
                rootView: PanelView(standaloneSettings: true)
                    .environmentObject(model)
                    .hopLayoutDirection()
            )
            host.sizingOptions = []
            window.contentViewController = host
            window.contentMinSize = NSSize(width: 820, height: 480)
            window.contentMaxSize = NSSize(width: 1100, height: 100_000)
            NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.model.updater.clearTransientStatus()
                    self?.model.setPanelVisible(false, surface: "settings")
                }
            }
            settingsWindow = window
        }
        guard let window = settingsWindow else { return }
        model.setPanelVisible(true, surface: "settings")
        window.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        if !window.isVisible {
            let screenH = (window.screen ?? NSScreen.main)?.visibleFrame.height ?? 800
            window.setContentSize(NSSize(width: 940, height: min(640, screenH * 0.85)))
            window.center()
        }
        enterDockMode()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func appMenuOpenSettings(at section: SettingsSelection? = nil) {
        guard safeUpdater == nil else { return }
        if let section { model.settingsSectionRequest = section.id }
        showSettingsWindow()
    }

    func appMenuCloseWindows() {
        guard safeUpdater == nil else { return NSApp.terminate(nil) }
        let open = dockWindows.filter { $0.isVisible || $0.isMiniaturized }
        guard !open.isEmpty else { return requestQuit() }
        open.forEach { $0.performClose(nil) }
    }

    func appMenuQuit() {
        guard safeUpdater == nil else { return NSApp.terminate(nil) }
        requestQuit()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let sender = event?.attributeDescriptor(forKeyword: keySenderPIDAttr)?.int32Value ?? 0
        let senderName = NSRunningApplication(processIdentifier: sender)?.localizedName ?? "-"
        let reason = event?.attributeDescriptor(forKeyword: kAEQuitReason)?.typeCodeValue ?? 0
        let reply = terminationReply(event: event, senderBundleIdentifier:
            NSRunningApplication(processIdentifier: sender)?.bundleIdentifier, windows: dockWindows)
        if reply == .terminateCancel {
            Self.launchLog.notice("Dock requested window close; Hop stays running")
            return reply
        }
        Self.launchLog.notice("""
            quitting: \(QuitCause.current, privacy: .public), apple event from \(senderName, privacy: .public) \
            (pid \(sender, privacy: .public)), reason \(reason, privacy: .public), windows open \
            \(self.dockWindows.filter(\.isVisible).count, privacy: .public)
            """)
        return reply
    }

    func terminationReply(event: NSAppleEventDescriptor?,
                          senderBundleIdentifier: String?,
                          windows: [NSWindow] = []) -> NSApplication.TerminateReply {
        let reason = event?.attributeDescriptor(forKeyword: kAEQuitReason)?.typeCodeValue
            ?? event?.paramDescriptor(forKeyword: kAEQuitReason)?.typeCodeValue ?? 0
        guard safeUpdater == nil, senderBundleIdentifier == "com.apple.dock",
              event?.eventClass == AEEventClass(kCoreEventClass),
              event?.eventID == AEEventID(kAEQuitApplication), reason == 0 else {
            return .terminateNow
        }
        windows.filter { $0.isVisible || $0.isMiniaturized }.forEach { $0.performClose(nil) }
        return .terminateCancel
    }

    private func requestQuit() {
        let busy = model.keepAwake.isActive || model.keepAwake.lidShown
        guard busy else {
            QuitCause.current = "quit in Hop"
            NSApp.terminate(nil)
            return
        }
        if quitWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
                styleMask: [.titled, .fullSizeContentView],
                backing: .buffered, defer: false
            )
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            let host = NSHostingController(
                rootView: QuitConfirmView(
                    onQuit: {
                        QuitCause.current = "quit in Hop, confirmed"
                        NSApp.terminate(nil)
                    },
                    onCancel: { [weak self] in self?.quitWindow?.close() }
                )
                .hopLayoutDirection()
            )
            host.sizingOptions = []
            window.contentViewController = host
            window.contentMinSize = NSSize(width: 300, height: 140)
            window.contentMaxSize = NSSize(width: 300, height: 400)
            quitWindow = window
        }
        guard let window = quitWindow else { return }
        window.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        if !window.isVisible {
            window.setContentSize(NSSize(width: 300, height: 160))
            window.center()
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func showTorrentAddWindow(_ source: TorrentController.AddSource) {
        if torrentAddWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 440, height: 480),
                styleMask: [.titled, .closable, .miniaturizable],
                backing: .buffered, defer: false
            )
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = false
            window.isReleasedWhenClosed = false
            window.contentMinSize = NSSize(width: 440, height: 220)
            window.contentMaxSize = NSSize(width: 440, height: 100_000)
            torrentAddWindow = window
        }
        guard let window = torrentAddWindow else { return }
        let host = NSHostingController(
            rootView: TorrentAddSheet(source: source, torrent: model.torrent) { [weak self] in
                self?.torrentAddWindow?.close()
            }
            .environmentObject(model)
            .hopLayoutDirection()
        )
        host.sizingOptions = [.preferredContentSize]
        window.contentViewController = host
        window.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        let screenH = (window.screen ?? NSScreen.main)?.visibleFrame.height ?? 800
        window.contentMaxSize = NSSize(width: 440, height: screenH * 0.85)
        window.center()
        enterDockMode()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func syncSystemTheme() {
        Theme.systemDark = UserDefaults.standard.string(forKey: "AppleInterfaceStyle") == "Dark"
        applyAppTheme()
    }

    func applyAppTheme(refreshIcon: Bool = true) {
        statusController?.applyTheme()
        settingsWindow?.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        onboardingWindow?.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        onboardingWindow?.backgroundColor = NSColor(Theme.background)
        torrentAddWindow?.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        quitWindow?.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        model.themeVersion &+= 1
        guard refreshIcon else { return }
        iconRefresh?.cancel()
        let work = DispatchWorkItem { AppIcon.apply() }
        iconRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    private func showOnboarding() {
        let size = NSSize(width: 880, height: 700)
        let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: size.width, height: size.height)
        let window = NSWindow(
            contentRect: NSRect(x: visible.midX - size.width / 2,
                                y: visible.midY - size.height / 2,
                                width: size.width, height: size.height),
            styleMask: [.titled, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(Theme.background)
        window.isRestorable = false
        window.isMovableByWindowBackground = false
        window.isMovable = true
        window.isReleasedWhenClosed = false
        window.contentViewController = NSHostingController(rootView: OnboardingView(
            updater: model.updater,
            applyTheme: { [weak self] in self?.applyAppTheme(refreshIcon: false) }
        ) { [weak self] in
            self?.onboardingWindow?.close()
            self?.onboardingWindow = nil
            self?.applyAppTheme()
            ModuleActivation.announceChange()
            if !PanelView.storedModuleIsInactive("torrent") {
                self?.model.torrent.prefetchEngineIfNeeded()
            }
        }.hopLayoutDirection())
        window.setContentSize(size)
        window.layoutIfNeeded()
        window.appearance = NSAppearance(named: Theme.isDark ? .darkAqua : .aqua)
        onboardingWindow = window
        enterDockMode()
        NSApp.activate(ignoringOtherApps: true)
        centreOnboarding()
        window.makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak self] in self?.centreOnboarding() }
    }

    private func centreOnboarding() {
        guard let window = onboardingWindow,
              let visible = (window.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
        else { return }
        let frame = window.frame
        window.setFrameOrigin(NSPoint(x: visible.midX - frame.width / 2,
                                      y: visible.midY - frame.height / 2))
    }

    func applicationWillTerminate(_ notification: Notification) {
        LaunchGuard.markStable()
        if statusController != nil { model.torrent.stopEngine() }
    }

    // MARK: - Opening .torrent files and magnet: links (Launch Services)

    private var pendingOpenBatches: [[URL]] = []
    private var appDidFinishLaunching = false

    func application(_ application: NSApplication, open urls: [URL]) {
        if appDidFinishLaunching && safeStatusItem == nil {
            processOpenBatch(urls)
        } else {
            pendingOpenBatches.append(urls)
        }
    }

    private func flushPendingOpens() {
        appDidFinishLaunching = true
        let batches = pendingOpenBatches
        pendingOpenBatches = []
        processOpenBatch(batches.flatMap { $0 })
    }

    private func processOpenBatch(_ urls: [URL]) {
        for url in urls {
            processOpen(url)
        }
    }

    private func processOpen(_ url: URL) {
        let source: TorrentController.AddSource
        if url.isFileURL {
            guard url.pathExtension.lowercased() == "torrent" else { return }
            guard let data = try? Data(contentsOf: url) else {
                let lang = L10n.current
                let alert = NSAlert()
                alert.messageText = L10n.t(.torrentReadFailed, lang).capitalizedFirst
                alert.alertStyle = .warning
                alert.runModal()
                return
            }
            source = .file(data, url: url)
        } else if url.scheme?.lowercased() == "magnet" {
            source = .link(url.absoluteString)
        } else {
            return
        }

        let torrentWasInactive = PanelView.storedModuleIsInactive("torrent")
        PanelView.activateStoredModule("torrent")
        if torrentWasInactive { model.torrent.prefetchEngineIfNeeded() }
        NSApp.activate(ignoringOtherApps: true)

        guard model.torrent.installer.installedBinaryURL() != nil else {
            let lang = L10n.current
            let alert = NSAlert()
            alert.messageText = L10n.t(.torrentLabel, lang).capitalizedFirst
            alert.informativeText = L10n.t(.torrentEnable, lang).capitalizedFirst
            alert.alertStyle = .informational
            alert.runModal()
            return
        }

        model.openTorrentAddSheet?(source)
    }

    private func enterSafeMode() {
        if Bundle.isDevBuild { NSLog("HOP-DIAG safe mode entered") }
        let lang = L10n.current
        let updater = UpdateChecker()
        safeUpdater = updater

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(
            systemSymbolName: "exclamationmark.triangle",
            accessibilityDescription: "Hop"
        )

        let menu = NSMenu()
        menu.applyHopLayoutDirection()
        let title = NSMenuItem(
            title: "Hop — " + L10n.t(.safeModeTitle, lang),
            action: nil, keyEquivalent: ""
        )
        title.isEnabled = false
        menu.addItem(title)
        let hint = NSMenuItem(
            title: L10n.t(.safeModeHint, lang).capitalizedFirst,
            action: nil, keyEquivalent: ""
        )
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())

        let status = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        status.isEnabled = false
        status.isHidden = true
        menu.addItem(status)

        let check = NSMenuItem(
            title: L10n.t(.checkUpdates, lang).capitalizedFirst,
            action: #selector(safeModeCheckUpdates), keyEquivalent: ""
        )
        check.target = self
        menu.addItem(check)
        menu.addItem(.separator())
        let quit = NSMenuItem(
            title: L10n.t(.menuQuit, lang).capitalizedFirst,
            action: #selector(safeModeQuit), keyEquivalent: "q"
        )
        quit.target = self
        menu.addItem(quit)

        menu.autoenablesItems = false
        item.menu = menu
        safeStatusItem = item

        safeStatusSink = updater.$status
            .receive(on: RunLoop.main)
            .sink { [weak status, weak check] state in
                let key: L10nKey?
                switch state {
                case .idle: key = nil
                case .checking: key = .updDownloading
                case .upToDate: key = .upToDate
                case .downloading: key = .updDownloading
                case .installing: key = .updInstalling
                case .failed: key = .updFailed
                case .deferred: key = .updDeferred
                }
                status?.isHidden = (key == nil)
                status?.title = key.map { L10n.t($0, L10n.current).capitalizedFirst } ?? ""
                check?.isEnabled = (state != .downloading && state != .installing)
            }

        Task { @MainActor [weak updater] in
            await updater?.check(manual: true)
        }
    }

    @objc private func safeModeCheckUpdates() {
        Task { @MainActor [weak self] in
            await self?.safeUpdater?.check(manual: true)
        }
    }

    @objc private func safeModeQuit() {
        QuitCause.current = "safe mode quit"
        NSApp.terminate(nil)
    }
}

/// Headless self-test for the torrent hub.
@MainActor
enum TorrentSelfTest {
    static func runIfRequested() {
        let args = CommandLine.arguments
        guard let i = args.firstIndex(of: "--torrent-selftest"), args.count > i + 2 else { return }
        let binaryPath = args[i + 1]
        let rawSource = args[i + 2]

        let source: TorrentController.AddSource
        let lower = rawSource.lowercased()
        if lower.hasPrefix("magnet:") || lower.hasPrefix("http") {
            source = .link(rawSource)
        } else if let data = try? Data(contentsOf: URL(fileURLWithPath: rawSource)) {
            source = .file(data)
        } else {
            print("SELFTEST FAIL: source is neither a magnet/http link nor a readable file: \(rawSource)")
            exit(1)
        }

        Task { @MainActor in
            let controller = TorrentController()
            do {
                let pending = try await controller.fetchFiles(
                    source: source, binaryOverride: URL(fileURLWithPath: binaryPath))
                print("files=\(pending.files.count) name=\(pending.name)")
                try await controller.confirmAdd(pending, selectedIndices: Set(pending.files.map { $0.index }))
                for _ in 0..<10 {
                    await controller.pollOnce()
                    if let s = controller.torrents.first?.stats {
                        let pct = String(format: "%.2f", s.fraction * 100)
                        print("progress=\(pct)% down=\(s.downloadBps)B/s up=\(s.uploadBps)B/s "
                            + "peers=\(s.peersLive)/\(s.peersSeen) finished=\(s.finished ? "yes" : "no")")
                    }
                    try await Task.sleep(nanoseconds: 1_500_000_000)
                }
                controller.stopEngine()
                print("SELFTEST OK")
                exit(0)
            } catch {
                controller.stopEngine()
                print("SELFTEST FAIL: \(error)")
                exit(1)
            }
        }
        RunLoop.main.run()
    }
}

@main
struct HopApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        AwakeUpdateHandoff.runIfRequested()
        DevRemoval.runIfRequested()
        if CommandLine.arguments.contains("--preparing-version") {
            guard let version = ReleaseNews.preparing(notes: L10n.t(.docNews, .en),
                                                      cards: PanelView.releaseCardIDs) else {
                print("version: the release notes and the release cards disagree")
                exit(1)
            }
            print(version)
            exit(0)
        }
        #if DEBUG
        TorrentSelfTest.runIfRequested()
        TorrentRemovalSelfTest.runIfRequested()
        MenuBarLoadSelfTest.runIfRequested()
        Snapshot.runIfRequested()
        #endif
        DevRemoval.noteLaunch()
    }

    var body: some Scene {
        MenuBarExtra("Hop", isInserted: .constant(false)) {
            EmptyView()
        }
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button(L10n.t(.aboutTitle, L10n.current).capitalizedFirst) {
                    appDelegate.appMenuOpenSettings(at: .about)
                }
            }
            CommandGroup(replacing: .appSettings) {
                Button(L10n.t(.settingsTitle, L10n.current).capitalizedFirst) {
                    appDelegate.appMenuOpenSettings()
                }
                .keyboardShortcut(",")
            }
            CommandGroup(replacing: .appTermination) {
                Button(L10n.t(.menuCloseWindows, L10n.current).capitalizedFirst) {
                    appDelegate.appMenuCloseWindows()
                }
                .keyboardShortcut("q")
                Button(L10n.t(.menuQuit, L10n.current).capitalizedFirst) {
                    appDelegate.appMenuQuit()
                }
            }
        }
    }
}
