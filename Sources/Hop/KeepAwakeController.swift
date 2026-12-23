import AppKit
import Combine
import HopCore
import IOKit.pwr_mgt

/// "Caffeine": keeps the Mac awake via a system power assertion.
/// Optionally keeps the display on and (via pmset + a scoped sudoers rule,
/// installed once with an admin password) prevents the Mac from sleeping even
/// with the lid closed.
@MainActor
final class KeepAwakeController: ObservableObject {
    struct Option: Equatable {
        let label: String
        let seconds: TimeInterval? // nil = forever
    }

    static let options: [Option] = [
        Option(label: "15", seconds: 15 * 60),
        Option(label: "30", seconds: 30 * 60),
        Option(label: "1h", seconds: 3600),
        Option(label: "2h", seconds: 2 * 3600),
        Option(label: "4h", seconds: 4 * 3600),
        Option(label: "8h", seconds: 8 * 3600),
        Option(label: "∞", seconds: nil),
    ]

    static let keepDisplayKey = "awakeKeepDisplay"
    static let lidKey = "awakeLidStay"
    static let resumeKey = "awakeResumeAfterUpdate"
    private static let lidPendingKey = "lidSleepAppliedPending"
    nonisolated static let lidRulePath = "/etc/sudoers.d/pop-pmset"
    private nonisolated static let adminScriptQueue = DispatchQueue(label: "pop.admin-script")

    private var relaunching = false
    private var updateLease: AwakeUpdateHandoff.Lease?
    private var inheritedHandoffID: UUID?

    @Published private(set) var isActive = false { didSet { syncAppNap() } }
    @Published private(set) var selected: Option?
    @Published private(set) var until: Date?
    @Published private(set) var heartbeat = Date()
    /// The figure the row currently shows, so a tick that would draw the same
    /// one publishes nothing (`AwakeCountdown`).
    private var shownMinutes: Int?

    private var assertionID: IOPMAssertionID = 0
    private var hasAssertion = false
    /// Lid mode — visible to the UI: laptop icon in the module row.
    @Published private(set) var lidApplied = false { didSet { syncAppNap() } }
    @Published private(set) var lidChanging = false { didSet { syncAppNap() } }
    @Published private(set) var pendingLidTarget: Bool?
    private var lidOperation = UUID()
    private var removingLidRule = false

    /// Test seam: replaces the real pmset/sudo/NSAppleScript execution.
    private let lidApplier: ((Bool) async -> Bool)?
    /// Blanks the built-in panel while the lid is closed in lid mode.
    private let lidDimmer = LidDisplayController()
    private var ticker: Timer?
    private var terminateObserver: NSObjectProtocol?
    /// Nil in previews, which must not change how macOS treats the app.
    private var napGuard: AppNapGuard?

    /// Preview / test initializer: holds no real power assertion and plays no sound.
    init(demo: Bool, lidApplier: ((Bool) async -> Bool)? = nil, napGuard: AppNapGuard? = nil) {
        self.lidApplier = lidApplier
        self.napGuard = napGuard
        isActive = true
        selected = Self.options.first { $0.label == "4h" }
        until = Date().addingTimeInterval(4 * 3600)
        syncAppNap()
    }

    init() {
        self.lidApplier = nil
        napGuard = AppNapGuard(reason: "Pop — keep awake")
        LidDimmer.restorePendingAtLaunch()
        let resume = Self.takeResume()
        let now = Date()
        let liveHandoff = resume?.handoffID.map { AwakeUpdateHandoff.isLive(id: $0) } ?? false
        let session = resume?.session(now: now, liveHandoff: liveHandoff) ?? .none
        inheritedHandoffID = liveHandoff ? resume?.handoffID : nil
        if session != .none,
           resume?.keepsLid(now: now, liveHandoff: liveHandoff) == true,
           UserDefaults.standard.bool(forKey: Self.lidPendingKey),
           Self.sleepDisabledStateMatches(true) {
            lidApplied = true
            updateLidDimmer()
        } else {
            revertLidIfPending()
        }
        switch session {
        case .endless:
            begin(Self.option(seconds: nil), until: nil, cue: false)
        case .until(let end):
            begin(Self.option(seconds: resume?.optionSeconds), until: end, cue: false)
        case .none:
            break
        }
        if !Snapshot.active, liveHandoff && session == .endless && !isActive {
            isActive = true
            selected = Self.option(seconds: nil)
            startTicker()
        } else if !Snapshot.active && (isActive || session == .none) {
            if let id = resume?.handoffID {
                if AwakeUpdateHandoff.finish(id: id) {
                    inheritedHandoffID = nil
                    UserDefaults.standard.removeObject(forKey: Self.resumeKey)
                }
            } else {
                UserDefaults.standard.removeObject(forKey: Self.resumeKey)
            }
        }
        if lidApplied && !isActive {
            revertLidIfPending()
        }
        // safety net: on app exit, release the assertion and restore lid sleep
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated {
                guard let awake = AppModel.sharedKeepAwake else { return }
                if awake.relaunching {
                    awake.deactivate(silent: true)
                } else {
                    awake.deactivate(silent: true)
                    awake.releaseLidForShutdown()
                }
            }
        }
        syncAppNap()
    }

    var hasModuleWork: Bool { isActive || lidApplied || lidChanging }

    private func syncAppNap() { napGuard?.hold(hasModuleWork) }

    var lidShown: Bool { pendingLidTarget ?? lidApplied }

    /// Disabling the whole module releases both independent controls.
    func stopForModuleOff() {
        deactivate()
        releaseLidForShutdown()
    }

    var remaining: TimeInterval? {
        until.map { max(0, $0.timeIntervalSinceNow) }
    }

    /// Tapping the active option turns it off; tapping any other switches to it.
    func toggle(_ option: Option) {
        if isActive && selected == option {
            deactivate()
        } else {
            activate(option)
        }
    }

    func activate(_ option: Option) {
        // silently drop the previous option — there must be exactly one activation
        // sound, the same for any switch, not an "off+on" pair
        deactivate(silent: true)
        begin(option, until: option.seconds.map { Date().addingTimeInterval($0) }, cue: true)
    }

    private func begin(_ option: Option, until end: Date?, cue: Bool) {
        guard createAssertion() else { return }

        isActive = true
        selected = option
        if cue { Sounds.awakeCue(on: true) }
        until = end
        shownMinutes = until.map { AwakeCountdown.minutes(remaining: $0.timeIntervalSinceNow) }

        startTicker()
    }

    private func startTicker() {
        ticker?.invalidate()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        t.tolerance = 0.2
        RunLoop.main.add(t, forMode: .common)
        ticker = t
    }

    /// `silent` is the internal path (switching option, relaunch): it keeps the lid.
    func deactivate(silent: Bool = false) {
        if !relaunching && !cancelRelaunch(releaseActiveHandoff: true) { return }
        let endsLid = isActive && !silent && !relaunching
        if isActive && !silent {
            Sounds.awakeCue(on: false)
        }
        defer { if endsLid { releaseLidWithAwake() } }
        if hasAssertion {
            IOPMAssertionRelease(assertionID)
            hasAssertion = false
        }
        assertionID = 0
        isActive = false
        selected = nil
        until = nil
        shownMinutes = nil
        ticker?.invalidate()
        ticker = nil
    }

    func stashForRelaunch() throws {
        guard isActive || lidApplied else { return }
        guard !lidApplied, !lidChanging else { throw CocoaError(.userCancelled) }
        guard until == nil else { throw CocoaError(.userCancelled) }
        if inheritedHandoffID == nil {
            updateLease = try AwakeUpdateHandoff.start(
                keepDisplay: UserDefaults.standard.bool(forKey: Self.keepDisplayKey),
                willStart: { try self.saveResume(handoffID: $0) })
        }
        let id = updateLease?.id ?? inheritedHandoffID
        guard let id, AwakeUpdateHandoff.isLive(id: id) else {
            cancelRelaunch(); throw CocoaError(.executableNotLoadable)
        }
        do {
            try saveResume(handoffID: id)
            relaunching = true
        } catch {
            cancelRelaunch(); throw error
        }
    }

    private func saveResume(handoffID: UUID) throws {
        let record = AwakeResume(active: isActive, until: until, optionSeconds: selected?.seconds,
                                 lid: lidApplied, savedAt: Date(), handoffID: handoffID)
        let data = try JSONEncoder().encode(record)
        UserDefaults.standard.set(data, forKey: Self.resumeKey)
        guard UserDefaults.standard.synchronize() else { throw CocoaError(.fileWriteUnknown) }
    }

    func validateRelaunch() -> Bool {
        guard isActive || relaunching else { return true }
        guard until == nil, let id = updateLease?.id ?? inheritedHandoffID else { return false }
        return updateLease?.isReady ?? AwakeUpdateHandoff.isLive(id: id)
    }

    @discardableResult
    func cancelRelaunch(releaseActiveHandoff: Bool = false) -> Bool {
        relaunching = false
        if !releaseActiveHandoff && !hasAssertion && isActive { return true }
        if let id = updateLease?.id ?? inheritedHandoffID,
           !AwakeUpdateHandoff.finish(id: id) { return false }
        updateLease = nil
        inheritedHandoffID = nil
        UserDefaults.standard.removeObject(forKey: Self.resumeKey)
        return true
    }

    private static func takeResume() -> AwakeResume? {
        guard !Snapshot.active,
              let data = UserDefaults.standard.data(forKey: resumeKey) else { return nil }
        return try? JSONDecoder().decode(AwakeResume.self, from: data)
    }

    private static func option(seconds: TimeInterval?) -> Option {
        options.first { $0.seconds == seconds } ?? options[options.count - 1]
    }

    private func releaseLidWithAwake() {
        guard (pendingLidTarget ?? lidApplied) else { return }
        applyLidSleepDisabled(false, playCue: false)
    }

    /// Mandatory synchronous cleanup on exit: restores normal lid sleep via the
    /// passwordless sudoers rule without blocking on an interactive admin prompt.
    func releaseLidForShutdown() {
        guard lidApplied || pendingLidTarget == true else { return }
        lidOperation = UUID()
        lidChanging = false
        pendingLidTarget = nil
        if Self.runQuiet("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "disablesleep", "0"]),
           Self.sleepDisabledStateMatches(false) {
            UserDefaults.standard.set(false, forKey: Self.lidPendingKey)
        }
        lidApplied = false
        updateLidDimmer()
    }

    /// Apply a display assertion setting without changing the lid state.
    func refreshForSettingsChange() {
        guard isActive else { return }
        if hasAssertion {
            IOPMAssertionRelease(assertionID)
            hasAssertion = false
        }
        if createAssertion(), cancelRelaunch() {
            inheritedHandoffID = nil
        }
    }

    /// Lid mode is enabled EXPLICITLY via a button; the admin password is
    /// requested at most once to install a narrowly scoped sudoers rule.
    func toggleLid() {
        setLidEnabled(!(pendingLidTarget ?? lidApplied))
    }

    func setLidEnabled(_ on: Bool) {
        guard !removingLidRule else { return }
        guard (pendingLidTarget ?? lidApplied) != on else { return }
        applyLidSleepDisabled(on)
    }

    private func createAssertion() -> Bool {
        // PreventUserIdleDisplaySleep keeps both the display and the system awake
        let keepDisplay = UserDefaults.standard.bool(forKey: Self.keepDisplayKey)
        let type = keepDisplay ? "PreventUserIdleDisplaySleep" : "PreventUserIdleSystemSleep"
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            type as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            "Pop — keep awake" as CFString,
            &id
        )
        guard result == kIOReturnSuccess else { return false }
        assertionID = id
        hasAssertion = true
        return true
    }

    /// pmset disablesleep requires root. Fast path runs `sudo -n pmset disablesleep`
    /// if the scoped sudoers rule is installed; first-time path prompts once via
    /// NSAppleScript off the main thread (`adminScriptQueue`), installs the visudo-
    /// validated rule at `/etc/sudoers.d/pop-pmset`, and verifies `pmset -g`.
    private func applyLidSleepDisabled(_ disabled: Bool, playCue: Bool = true) {
        let operation = UUID()
        lidOperation = operation
        lidChanging = true
        pendingLidTarget = disabled
        let applier = self.lidApplier
        Task { [weak self] in
            let succeeded: Bool
            if let applier {
                succeeded = await applier(disabled)
            } else {
                succeeded = await Self.applyLidOffMain(disabled)
            }
            guard let self, self.lidOperation == operation else { return }
            self.lidChanging = false
            self.pendingLidTarget = nil
            if succeeded {
                let changed = self.lidApplied != disabled
                self.lidApplied = disabled
                if applier == nil {
                    UserDefaults.standard.set(disabled, forKey: Self.lidPendingKey)
                }
                self.updateLidDimmer()
                if playCue && changed {
                    Sounds.awakeCue(on: disabled)
                }
            }
        }
    }

    private nonisolated static func applyLidOffMain(_ disabled: Bool) async -> Bool {
        await withCheckedContinuation { continuation in
            adminScriptQueue.async {
                continuation.resume(returning: applyLidSynchronously(disabled))
            }
        }
    }

    /// Runs on `adminScriptQueue` (never the main thread).
    private nonisolated static func applyLidSynchronously(_ disabled: Bool) -> Bool {
        let value = disabled ? "1" : "0"

        // Path 1: passwordless sudoers rule already installed.
        // Verify pmset's actual SleepDisabled state so a stale rule falls through.
        if runQuiet("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "disablesleep", value]),
           sleepDisabledStateMatches(disabled) {
            return true
        }

        // Path 2: first-time admin prompt — install a strictly scoped sudoers rule
        // validated by visudo, and immediately apply pmset disablesleep.
        let user = NSUserName()
        guard user.range(of: "^[A-Za-z0-9._-]+$", options: .regularExpression) != nil else {
            return false
        }
        let rule = "\(user) ALL=(root) NOPASSWD: /usr/bin/pmset disablesleep 1, /usr/bin/pmset disablesleep 0"
        let shell = "TMP=$(/usr/bin/mktemp /var/root/pop-pmset.XXXXXX) "
            + "&& printf '%s\\n' '\(rule)' > \"$TMP\" "
            + "&& /usr/sbin/visudo -cf \"$TMP\" "
            + "&& /usr/bin/install -m 0440 -o root -g wheel \"$TMP\" \(lidRulePath) "
            + "&& /bin/rm -f \"$TMP\" "
            + "&& /usr/bin/pmset disablesleep \(value)"
        let escapedShell = shell
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escapedShell)\" with administrator privileges"
        var error: NSDictionary?
        NSAppleScript(source: source)?.executeAndReturnError(&error)
        return error == nil && sleepDisabledStateMatches(disabled)
    }

    static var lidRuleInstalled: Bool {
        if Snapshot.active { return CommandLine.arguments.contains("--revoke-row") }
        return FileManager.default.fileExists(atPath: lidRulePath)
    }

    /// Restores sleep first and drops the rule second, under ONE off-main password
    /// prompt: removing the rule while `SleepDisabled` is 1 would leave a Mac that
    /// never sleeps and no longer any way for Pop to revert it without asking again.
    func removeLidRule() {
        guard !Snapshot.active, Self.lidRuleInstalled, !lidApplied, !lidChanging,
              !removingLidRule else { return }
        removingLidRule = true
        let shell = "/usr/bin/pmset disablesleep 0 && /bin/rm -f \(Self.lidRulePath)"
        let source = "do shell script \"\(shell)\" with administrator privileges"
        // NSAppleScript is not thread-safe, so every run shares one serial queue;
        // the password prompt must never freeze the app's main thread.
        KeepAwakeController.adminScriptQueue.async { [weak self] in
            var error: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&error)
            let failed = error != nil
            Task { @MainActor in
                guard let self else { return }
                self.removingLidRule = false
                guard !failed, !KeepAwakeController.lidRuleInstalled else { return }
                self.lidApplied = false
                UserDefaults.standard.set(false, forKey: Self.lidPendingKey)
                self.updateLidDimmer()
            }
        }
    }

    /// The dimmer only runs while lid mode is active: the machine stays awake
    /// with the lid closed, so the built-in backlight must be blanked by us.
    private func updateLidDimmer() {
        if lidApplied {
            lidDimmer.start()
        } else {
            lidDimmer.stop()
        }
    }

    /// Ground truth for lid mode: does `pmset -g`'s SleepDisabled line match the
    /// requested state? Exit statuses of sudo/osascript alone can lie; the power
    /// manager's own report cannot.
    private nonisolated static func sleepDisabledStateMatches(_ disabled: Bool) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do { try process.run() } catch { return true }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard let out = String(data: data, encoding: .utf8),
              let line = out.split(separator: "\n").first(where: { $0.contains("SleepDisabled") })
        else { return true }
        return line.contains(disabled ? "1" : "0")
    }

    /// Quiet launch without UI: true if the command succeeded (exit 0).
    private nonisolated static func runQuiet(_ tool: String, _ arguments: [String]) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
        } catch {
            return false
        }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    /// Takes back a no-sleep state left standing by a crash or a kill: without
    /// this the Mac never sleeps again and Pop, restarted, does not know it.
    /// Only the silent path — an administrator dialog nobody asked for is not how
    /// an app opens, and the next lid toggle re-runs the whole flow anyway.
    func revertLidIfPending() {
        guard !Snapshot.active,
              UserDefaults.standard.bool(forKey: Self.lidPendingKey),
              !isActive
        else { return }
        guard Self.runQuiet("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "disablesleep", "0"]),
              Self.sleepDisabledStateMatches(false)
        else { return }
        UserDefaults.standard.set(false, forKey: Self.lidPendingKey)
        lidApplied = false
        updateLidDimmer()
    }

    private func tick() {
        if isActive, !hasAssertion, let id = inheritedHandoffID {
            switch AwakeUpdateHandoff.recover(id: id, acquire: createAssertion) {
            case .owned:
                _ = cancelRelaunch()
            case .guarded:
                break
            case .lost:
                deactivate(silent: true)
                revertLidIfPending()
                return
            }
        }
        guard let until else { return }
        if until.timeIntervalSinceNow <= 0 {
            deactivate()
            return
        }
        let remaining = until.timeIntervalSinceNow
        guard AwakeCountdown.publishes(remaining: remaining, shown: shownMinutes) else { return }
        shownMinutes = AwakeCountdown.minutes(remaining: remaining)
        heartbeat = Date()
    }
}
