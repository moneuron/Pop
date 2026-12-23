import AppKit
import HopCore

struct MenuBarReading {
    let metric: MenuBarMetric
    let value: String
    let label: String

    var text: String { label.isEmpty ? value : "\(label) \(value)" }
    var symbol: String { metric.symbol }

    func tooltip(lang: AppLanguage) -> String {
        Self.title(metric, lang: lang) + ": " + value
    }

    static let maximumReadingWidth: CGFloat = 420
    static var barFont: NSFont { NSFont.monospacedSystemFont(ofSize: 12, weight: .regular) }

    static func shouldRotate(_ texts: [String], settings: MenuBarReadings) -> Bool {
        if settings.rotates(texts: texts) { return true }
        let text = texts.joined(separator: "  ") as NSString
        return text.size(withAttributes: [.font: barFont]).width + 8 > maximumReadingWidth
    }

    @MainActor
    static func live(_ metric: MenuBarMetric, model: AppModel, detailed: Bool,
                     lang: AppLanguage, temperatureUnit: String = "auto") -> Self {
        guard ModuleActivation.isOn(metric.module) else {
            return Self(metric: metric, value: "—", label: detailed ? title(metric, lang: lang) : "")
        }
        let value: String
        switch metric {
        case .awake:
            value = model.keepAwake.isActive ? (model.keepAwake.remaining.map(TimeFormatting.short) ?? "∞") : "—"
        case .vpn:
            value = model.vpn.mark.map { $0 == .stalled ? "!" : "✓" } ?? "—"
        case .torrents:
            let active = model.torrent.torrents.filter { !($0.optimisticPaused ?? $0.pausedByPolicy) && $0.stats?.state == .live && $0.stats?.finished == false }
            let samples = active.compactMap(\.stats)
            let total = samples.reduce(0.0) { $0 + Double(max(0, $1.totalBytes)) }
            let progress = samples.reduce(0.0) { $0 + Double(max(0, min($1.progressBytes, $1.totalBytes))) }
            value = total > 0 ? "\(active.count) · " + String(format: "%.0f%%", progress / total * 100) : "—"
        }
        return Self(metric: metric, value: value, label: detailed ? title(metric, lang: lang) : "")
    }

    static func title(_ metric: MenuBarMetric, lang: AppLanguage) -> String {
        func t(_ key: L10nKey) -> String { L10n.t(key, lang) }
        switch metric {
        case .awake: return ModulePresentation.titleKey("awake").map(t) ?? "awake"
        case .vpn: return t(.vpnLabel)
        case .torrents: return t(.torrentLabel)
        }
    }
}
