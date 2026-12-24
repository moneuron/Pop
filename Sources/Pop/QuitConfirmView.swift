import SwiftUI

/// Quit confirmation while keep-awake or closed-lid mode is active.
struct QuitConfirmView: View {
    let onQuit: () -> Void
    let onCancel: () -> Void

    @AppStorage(SettingsKey.appLanguage) private var languageRaw = "auto"
    private var lang: AppLanguage { L10n.resolve(languageRaw) }
    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    var body: some View {
        VStack(spacing: 12) {
            Text(t(.quitConfirmTitle))
                .font(Theme.font(.title, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(t(.quitConfirmBody))
                .font(Theme.font(.callout))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(action: onCancel) {
                    Text(t(.quitCancel))
                        .font(Theme.font(.callout, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Theme.chipBg, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.quitCancel))
                .hoverDim()
                Button(action: onQuit) {
                    Text(t(.quitConfirm))
                        .font(Theme.font(.callout, weight: .semibold))
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(t(.quitConfirm))
                .hoverDim()
            }
            .padding(.top, 4)
        }
        .padding(16)
        .frame(width: 300)
        .background(Theme.panelBackground)
    }
}
