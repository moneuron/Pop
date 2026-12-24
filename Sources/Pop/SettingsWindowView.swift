import AppKit
import SwiftUI

/// Minimal native macOS Settings window for Pop:
/// - Launch at login (toggle)
/// - Appearance (System / Light / Dark segmented control)
/// - Download folder (path display + Choose…)
/// - Conditional "Closed-lid rule installed — Revoke" row (only when /etc/sudoers.d/pop-pmset exists)
/// - Quiet one-line footer ("Pop 1.0.0")
struct SettingsWindowView: View {
    @EnvironmentObject private var model: AppModel
    @AppStorage(Theme.themeKey) private var themeRaw = "auto"
    @AppStorage(TorrentController.downloadDirKey) private var torrentDownloadDir = ""
    @State private var launchAtLogin = false

    private let lang: AppLanguage = .en
    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }

    private var displayDownloadPath: String {
        let raw: String
        if torrentDownloadDir.isEmpty {
            raw = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first?.path
                ?? "~/Downloads"
        } else {
            raw = torrentDownloadDir
        }
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if raw == home { return "~" }
        if raw.hasPrefix(home + "/") {
            return "~" + raw.dropFirst(home.count)
        }
        return raw
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 0) {
                // 1. Launch at login
                HStack(spacing: 12) {
                    Text(t(.launchAtLogin))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 12)
                    Theme.MiniSwitch(isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, on in
                            setLaunchAtLogin(on)
                        }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)

                NativeHairline()
                    .padding(.horizontal, 14)

                // 2. Appearance (System / Light / Dark segmented control)
                HStack(spacing: 12) {
                    Text(t(.appearanceLabel))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: 12)
                    appearanceSegmentedControl
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

                NativeHairline()
                    .padding(.horizontal, 14)

                // 3. Download folder (path display + Choose… button)
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(t(.torrentFolderLabel))
                            .font(Theme.font(.body))
                            .foregroundStyle(Theme.textPrimary)
                        Text(displayDownloadPath)
                            .font(Theme.font(.caption))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 8)
                    Button {
                        chooseDownloadFolder()
                    } label: {
                        Text(t(.chooseFolderButton))
                            .font(Theme.font(.callout, weight: .medium))
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.divider, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hoverDim()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)

                // Conditional closed-lid sudoers rule revocation (ONLY when installed on disk)
                LidRuleRevokeSection(awake: model.keepAwake, lang: lang)
            }
            .background(Theme.cardBg, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.divider, lineWidth: 1))

            // Quiet one-line footer
            HStack {
                Spacer()
                Text("Pop \(appVersion)")
                    .font(Theme.digits(.caption))
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
            }
        }
        .padding(16)
        .frame(width: 400)
        .background(Theme.panelBackground)
        .id(model.themeVersion)
        .onAppear {
            model.keepAwake.refreshLidRuleInstalled()
            guard !Snapshot.active else { return }
            if let known = LaunchAtLogin.shared.known { launchAtLogin = known }
            Task {
                if let actual = await LaunchAtLogin.shared.read(), actual != launchAtLogin {
                    launchAtLogin = actual
                }
            }
        }
    }

    private var appearanceSegmentedControl: some View {
        let options: [(raw: String, label: String)] = [
            ("auto", t(.themeAuto)),
            ("light", t(.themeLight)),
            ("dark", t(.themeDark)),
        ]
        return HStack(spacing: 2) {
            ForEach(options, id: \.raw) { option in
                let selected = themeRaw == option.raw
                Button {
                    themeRaw = option.raw
                    model.refreshTheme?()
                } label: {
                    Text(option.label)
                        .font(Theme.font(.callout, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? Theme.onAccent : Theme.textSecondary)
                        .lineLimit(1)
                        .padding(.horizontal, 10)
                        .frame(height: 24)
                        .background(
                            selected ? Theme.accent : .clear,
                            in: RoundedRectangle(cornerRadius: 5)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .handCursor()
            }
        }
        .padding(2)
        .background(Theme.fieldBg, in: RoundedRectangle(cornerRadius: 7))
    }

    private func chooseDownloadFolder() {
        if let url = FilePicker.open(.folders).first {
            torrentDownloadDir = url.path
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        guard !Snapshot.active else { return }
        Task {
            if let actual = await LaunchAtLogin.shared.set(on), actual != on {
                launchAtLogin = actual
            }
        }
    }
}

private struct LidRuleRevokeSection: View {
    @ObservedObject var awake: KeepAwakeController
    let lang: AppLanguage

    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    var body: some View {
        if awake.lidRuleInstalled {
            NativeHairline()
                .padding(.horizontal, 14)

            HStack(spacing: 8) {
                Text(t(.lidRuleInstalled))
                    .font(Theme.font(.caption))
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 8)
                Button {
                    awake.removeLidRule()
                } label: {
                    HStack(spacing: 5) {
                        if awake.removingLidRule {
                            PopSpinner(size: 9, color: Theme.error)
                        }
                        Text(t(.permRevoke))
                            .font(Theme.font(.caption, weight: .semibold))
                            .foregroundStyle(Theme.error)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.errorBg, in: RoundedRectangle(cornerRadius: 5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .hoverDim()
                .disabled(awake.removingLidRule || awake.lidChanging)
                .opacity(awake.removingLidRule || awake.lidChanging ? 0.5 : 1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}
