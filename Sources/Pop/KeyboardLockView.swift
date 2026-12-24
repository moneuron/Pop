import SwiftUI

/// Section 3: Keyboard lock — timed presets (1m, 5m, 15m) + indefinite (∞).
/// Preserves all 4 escape methods: cover Done button, panel Unlock button,
/// clicking the menu bar icon, and holding Esc+Shift for 5 seconds.
struct KeyboardLockView: View {
    @ObservedObject var lock: KeyboardLockController
    @ObservedObject private var permissions = AccessibilityWatch.shared
    let lang: AppLanguage
    var closePanel: () -> Void = {}

    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionHeader(t(.keylockLabel)) {
                if lock.isLocked {
                    if let remaining = lock.remaining {
                        Text(timeText(remaining))
                            .font(Theme.digits(.caption, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                    } else {
                        Text("∞")
                            .font(Theme.digits(.caption, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                    }
                } else {
                    Text(t(.statusOff))
                        .font(Theme.font(.caption))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            if lock.isLocked {
                HStack(spacing: 10) {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(t(.keylockActiveTitle))
                            .font(Theme.font(.callout, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Text(t(.keylockEscapeHint))
                            .font(Theme.font(.micro))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Button {
                        lock.unlock()
                    } label: {
                        Text(t(.keylockStop))
                            .font(Theme.font(.callout, weight: .semibold))
                            .foregroundStyle(Theme.onAccent)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 6))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hoverDim()
                    .help(t(.keylockStop))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.accentBorder, lineWidth: 1))
            } else {
                HStack(spacing: 6) {
                    ForEach(KeyboardLockController.durations, id: \.self) { seconds in
                        let isInfinity = seconds == 0
                        PopPresetPill(
                            label: label(seconds),
                            active: false,
                            loading: lock.locking == seconds,
                            isInfinity: isInfinity,
                            helpText: isInfinity
                                ? t(.tipLockForever)
                                : t(.tipLockFor).replacingOccurrences(of: "{n}", with: "\(seconds / 60)")
                        ) {
                            lock.lock(seconds: seconds) { locked in
                                if locked { closePanel() }
                            }
                        }
                    }
                }
            }

            if permissions.showsBanner || lock.needsAccessibilityNotice {
                PopInlineBanner(
                    tone: .warning,
                    message: t(.permNoAccess),
                    actionTitle: t(.permGrant),
                    onAction: { PermissionRepair.askByHand(.accessibility) }
                )
            }

            if let error = lock.lastError {
                PopInlineBanner(tone: .error, message: error, onDismiss: {
                    lock.clearError()
                })
            }
        }
        .onAppear {
            permissions.refresh()
            lock.refreshAccessibilityNotice()
            if permissions.alert == .stale { lock.remeasure() }
        }
    }

    private func label(_ seconds: Int) -> String {
        seconds == 0 ? "∞" : "\(seconds / 60)\(t(.unitMin))"
    }

    private func timeText(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
