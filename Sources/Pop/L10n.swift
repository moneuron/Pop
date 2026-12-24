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
    case appIconLabel, appearanceLabel
    case awakeKeepDisplay, awakeLid, awakeLidDisabling, awakeLidEnabling, awakeLidFailed, awakeOff
    case chooseFolderButton, convDestDownloads, convDestLabel, fieldCommit
    case keylockActiveTitle, keylockBody, keylockBroken, keylockChord, keylockDone
    case keylockEscapeHint, keylockLabel, keylockStop, keylockTitle
    case launchAtLogin, lidRuleInstalled
    case menuCloseWindows, menuDisableAwake, menuOpen, menuQuit
    case notifBody, notifTitle, notifTorrentDownloaded, notifTorrentDownloadedSeeding, notifTorrentSeedingFinished
    case onbSampleTaskA, onbSampleTaskB
    case permAccessibilityTitle, permGrant, permNoAccess, permRevoke
    case quitCancel, quitConfirm, quitConfirmBody, quitConfirmTitle
    case remindDone, remindSnooze
    case settingsTitle, statusActive, statusOff
    case themeAuto, themeDark, themeLight
    case tipAwakeFor, tipAwakeForever, tipCollapse, tipCollapseList, tipExpand, tipExpandList
    case tipHasNote, tipLockFor, tipLockForever, tipOpenFolder
    case todoDeleteHint, todoDoneLabel, todoImportantLabel, todoNotePlaceholder
    case todoRemindClear, todoRemindLabel, todoRemindPickDate, todoRemindToday, todoRemindTomorrow
    case todoRepeatLabel, todosEmpty, todosLabel, todosNew
    case torrentAdd, torrentAddHint, torrentAll, torrentComplete, torrentDownload, torrentDownloadError
    case torrentEmptySubtitle, torrentEmptyTitle, torrentEngineFailed, torrentFetching
    case torrentFileDeleteHelp, torrentFileKeepHelp, torrentFileRemoveHelp, torrentFilesRemoved
    case torrentFilesSummary, torrentFolderLabel, torrentLabel, torrentNeedsFree, torrentNone
    case torrentPause, torrentPausedLabel, torrentReadFailed, torrentRemoveDelete, torrentRemoveDeleteHelp
    case torrentRemoveHelp, torrentRemoveKeepHelp, torrentRemoveSource, torrentRemoveTorrent
    case torrentResume, torrentShortAll, torrentShortList, torrentShortSource
    case torrentSourceDeleteFailed, torrentSourceUnavailable, torrentStartingEngine, torrentVerifying
    case trackerDelete
    case unitBs, unitHour, unitKBs, unitMBs, unitMin, unitSec
    case vpnConnected, vpnConnecting, vpnDisconnecting, vpnEmpty, vpnLabel
    case vpnOpenApp, vpnStalled, vpnStalledHint, vpnSwitchOff, vpnSwitchOn, vpnToggleFailed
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
}

extension String {
    var capitalizedFirst: String {
        guard let letter = firstIndex(where: { character in
            !character.unicodeScalars.allSatisfy(\.properties.isDefaultIgnorableCodePoint)
        }) else { return self }
        return self[..<letter] + self[letter].uppercased() + self[index(after: letter)...]
    }
}
