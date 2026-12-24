import Foundation
import PopCore

enum AppLanguage: String, CaseIterable, Identifiable {
    case en

    var id: String { rawValue }
    var isRTL: Bool { false }
    var nativeName: String { "English" }
    var englishName: String { "English" }
    static var pickerOrder: [AppLanguage] { [.en] }
    static var system: AppLanguage { .en }
}

enum L10nKey: String, CaseIterable {
    case aboutHowBody, aboutTabGeneral, aboutTabTimer, aboutTitle, annotateLabel, appIconLabel
    case archiveLabel, awakeKeepDisplay, awakeKeepDisplayNote, awakeLid, awakeLidDisabling, awakeLidEnabling
    case awakeOff, back, barDetailed, barHint, barRotating, barTitle
    case barTogether, catalogAgentNote, clipVisibleRows, colorLabel, coloredIndicators, coloredIndicatorsNote
    case convDestDownloads, convDestLabel, convertLabel, defaultHandlerDone, docAnnotateFull, docAppsFull
    case docArchiveFull, docAwakeFull, docClipboardFull, docColorFull, docConverterDocs, docConverterFull
    case docKeylockFull, docMonitorColors, docMonitorRows, docMonitorRows2, docNetworkFull, docOcrFull
    case docPrompterFull, docShotFull, docSoundFull, docSpeedFull, docTimerFull, docTodosFull
    case docTorrentFull, docTrackerFull, docUninstallFull, docVpnFull, docWindowsFull, fieldCommit
    case groupAppearance, keylockBody, keylockBroken, keylockChord, keylockDone, keylockLabel
    case keylockStop, keylockTitle, language, launchAtLogin, menuBarIconOnly, menuCloseWindows
    case menuDisableAwake, menuOpen, menuQuit, minUnit, moduleDisable, moduleEnable
    case moduleHowTitle, moduleOffAwake, moduleOffCountdown, moduleOffJob, moduleOffReminders, moduleOffTorrent
    case moduleOffTracker, moduleTurnOff, modulesLabel, muteAllLabel, muteAllNote, networkLabel
    case notifBody, notifTitle, notifTorrentDownloaded, notifTorrentDownloadedSeeding, notifTorrentSeedingFinished, ocrLabel
    case onbGroupMac, onbGroupNetwork, onbGroupTime, onbSampleTaskA, onbSampleTaskB, permAccessibilityBody
    case permAccessibilityTitle, permAdminBody, permAdminTitle, permGrant, permGranted, permLoginBody
    case permLoginTitle, permNetworkBody, permNetworkTitle, permNeverBody, permNeverTitle, permNoAccess
    case permNotGranted, permNotifyBody, permNotifyTitle, permPledgeBody, permPledgeLink, permPledgeTitle
    case permRestart, permRestartBody, permRestartTitle, permRevoke, permTab, permWhenUsed
    case prompterLabel, purposeAnnotate, purposeArchive, purposeAwake, purposeClipboard, purposeColor
    case purposeConvert, purposeKeyboard, purposeNetwork, purposeOcr, purposePrompter, purposeShot
    case purposeSound, purposeSpeedtest, purposeSystem, purposeTimer, purposeTodos, purposeTorrent
    case purposeTracker, purposeUninstall, purposeVpn, purposeWindows, quitCancel, quitConfirm
    case quitConfirmBody, quitConfirmTitle, remindDone, remindSnooze, settingsArchiveCompleted, settingsAuto
    case settingsFirstWeekday, settingsGroupFiles, settingsGroupScreen, settingsGroupSystem, settingsGroupTime, settingsImportantOnTop
    case settingsRemindBanner, settingsRemindMark, settingsRemindSound, settingsSearchEmpty, settingsSearchPlaceholder, settingsTitle
    case settingsVpnHoldOff, settingsVpnHoldOffNote, settingsVpnMark, shotLabel, silent, soundDisabled
    case soundEnabled, soundLabel, soundMenuBarMark, soundOnly, speedtestLabel, tabClipboard
    case tabEmptyHint, tabSystem, themeAuto, themeDark, themeLabel, themeLight
    case tipAwakeFor, tipAwakeForever, tipCollapse, tipCollapseList, tipExpand, tipExpandList
    case tipHasNote, tipLockFor, tipLockForever, tipOpenFolder, tipPlayPause, todoDeleteHint
    case todoDoneLabel, todoImportantLabel, todoNotePlaceholder, todoRemindClear, todoRemindLabel, todoRemindPickDate
    case todoRemindToday, todoRemindTomorrow, todoRepeatLabel, todosLabel, todosNew, torrentAdd
    case torrentAddHint, torrentAdvancedInfo, torrentAll, torrentDefaultAsk, torrentDefaultDo, torrentDefaultLater
    case torrentDownload, torrentFetching, torrentFileDeleteHelp, torrentFileKeepHelp, torrentFileRemoveHelp, torrentFilesRemoved
    case torrentFilesSummary, torrentFolderLabel, torrentLabel, torrentMakeDefault, torrentNeedsFree, torrentNone
    case torrentPause, torrentRateHint, torrentRateLabel, torrentReadFailed, torrentRemoveDelete, torrentRemoveDeleteHelp
    case torrentRemoveHelp, torrentRemoveKeepHelp, torrentRemoveSource, torrentRemoveTorrent, torrentResume, torrentShortAll
    case torrentShortList, torrentShortSource, torrentShowWhenEmpty, torrentSourceDeleteFailed, torrentSourceUnavailable, torrentStopRatio
    case torrentVerifying, trackerDelete, trackerLabel, uninstallLabel, unitBs, unitHour
    case unitKBs, unitMBs, unitMin, unitSec, versionLabel, visibleRowsLabel
    case vpnEmpty, vpnLabel, vpnOpenApp, vpnSwitchOff, vpnSwitchOn, windowsInDock
    case windowsInDockNote, windowsLabel
}


enum L10n {
    static var current: AppLanguage { .en }
    static func resolve(_ raw: String?) -> AppLanguage { .en }

    static func shortWords(_ lang: AppLanguage) -> Set<String> { ["a", "i"] }

    static func fill(_ key: L10nKey, _ lang: AppLanguage, _ value: String) -> String {
        Substitutions.fill(t(key, lang), value)
    }

    static func fill(_ key: L10nKey, _ lang: AppLanguage, _ values: [String]) -> String {
        Substitutions.fill(t(key, lang), values)
    }

    static func isolate(_ value: String) -> String {
        Substitutions.isolate(value)
    }

    static func t(_ key: L10nKey, _ lang: AppLanguage = .en) -> String {
        table()[key] ?? key.rawValue
    }

    private static func table() -> [L10nKey: String] {
        tableLock.lock(); defer { tableLock.unlock() }
        if let cached { return cached }
        var out: [L10nKey: String] = [:]
        if let url = localeURL(),
           let data = try? Data(contentsOf: url),
           let raw = try? JSONDecoder().decode([String: String].self, from: data) {
            for (name, value) in raw {
                if let key = L10nKey(rawValue: name) { out[key] = value }
            }
        }
        cached = out
        return out
    }

    private static let tableLock = NSRecursiveLock()
    private static var cached: [L10nKey: String]?

    private static func localeURL() -> URL? {
        let name = "en.json"
        if let bundled = Bundle.main.resourceURL?
            .appendingPathComponent("locales", isDirectory: true)
            .appendingPathComponent(name),
           FileManager.default.fileExists(atPath: bundled.path) {
            return bundled
        }
        #if DEBUG
        let beside = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .appendingPathComponent("locales", isDirectory: true)
            .appendingPathComponent(name)
        return FileManager.default.fileExists(atPath: beside.path) ? beside : nil
        #else
        return nil
        #endif
    }

    static func awakeHelp(_ lang: AppLanguage = .en) -> String {
        "keeps the Mac awake from 15 minutes to ∞. “display stays on” also keeps the screen lit.\n\n{sym:lid} the lid button toggles closed-lid mode independently of Awake. amber means active. uses pmset with a one-time admin rule in /etc/sudoers.d/pop-pmset that can be revoked in Settings → Permissions."
    }
}

extension String {
    var capitalizedFirst: String {
        guard let letter = firstIndex(where: { character in
            !character.unicodeScalars.allSatisfy(\.properties.isDefaultIgnorableCodePoint)
        }) else { return self }
        return self[..<letter] + self[letter].uppercased() + self[index(after: letter)...]
    }
}
