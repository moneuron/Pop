import PopCore
import SwiftUI

/// Section 2: VPN switches for macOS-known configurations.
/// Clear active/connected, stalled warning, toggling/loading, empty, and error states.
struct VPNView: View {
    @ObservedObject var vpn: VPNController
    let lang: AppLanguage

    @AppStorage(VPNController.visibleRowsKey) private var visibleRows = VPNController.defaultVisibleRows

    private func t(_ key: L10nKey) -> String { L10n.t(key, lang) }

    private var connectedCount: Int {
        vpn.configurations.filter { $0.state.isOn }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PopSectionHeader(t(.vpnLabel)) {
                if !vpn.stalled.isEmpty {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 9))
                        Text(t(.vpnStalled))
                            .font(Theme.font(.micro, weight: .semibold))
                    }
                    .foregroundStyle(Theme.warning)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.warningBg, in: Capsule())
                } else if connectedCount > 0 {
                    Text(t(.vpnConnected))
                        .font(Theme.font(.caption, weight: .medium))
                        .foregroundStyle(Theme.accent)
                }
            }

            if vpn.configurations.isEmpty {
                Text(t(.vpnEmpty))
                    .font(Theme.font(.callout))
                    .foregroundStyle(Theme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
            } else if !Snapshot.active,
                      let height = RowCap.listHeight(stored: visibleRows,
                                                     count: vpn.configurations.count) {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(vpn.configurations) { row($0) }
                    }
                }
                .frame(height: height)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(vpn.configurations) { row($0) }
                }
            }

            if let error = vpn.lastError {
                PopInlineBanner(tone: .error, message: error, onDismiss: {
                    vpn.clearError()
                })
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { vpn.panelAppeared() }
        .onDisappear { vpn.panelDisappeared() }
    }

    private func row(_ configuration: VPNConfiguration) -> some View {
        let isPending = vpn.pending.contains(configuration.id)
        let busy = configuration.state.isBusy || isPending
        let stalled = vpn.stalled.contains(configuration.id)
        let shownOn = vpn.shownOn(configuration)
        let dotColor: Color = stalled
            ? Theme.warning
            : (configuration.state.isOn ? Theme.accent : Theme.textTertiary.opacity(0.35))

        return HStack(spacing: 8) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)

            let labelView = VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(Substitutions.isolate(configuration.title))
                        .font(Theme.font(.body))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .layoutPriority(1)
                    if let subtitle = configuration.subtitle {
                        Text(Substitutions.isolate(subtitle))
                            .font(Theme.font(.caption))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                if stalled {
                    Text(t(.vpnStalledHint))
                        .font(Theme.font(.micro, weight: .medium))
                        .foregroundStyle(Theme.warning)
                        .lineLimit(1)
                } else if busy {
                    HStack(spacing: 4) {
                        PopSpinner(size: 9, color: Theme.accent)
                        Text(t(shownOn ? .vpnConnecting : .vpnDisconnecting))
                            .font(Theme.font(.micro, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .contentShape(Rectangle())

            if configuration.bundleIdentifier != nil {
                Button { vpn.openApp(for: configuration) } label: {
                    labelView
                }
                .buttonStyle(.plain)
                .hoverDim()
                .help(t(.vpnOpenApp))
            } else {
                labelView
            }

            Spacer(minLength: 8)

            Theme.MiniSwitch(isOn: Binding(
                get: { shownOn },
                set: { _ in vpn.toggle(configuration) }
            ), tint: stalled ? Theme.warning : Theme.accent)
            .opacity(busy ? 0.5 : 1)
            .help("\(t(shownOn ? .vpnSwitchOff : .vpnSwitchOn)) — "
                  + Substitutions.isolate(configuration.title))
        }
        .padding(.vertical, 4)
        .hoverHighlight(6, bleed: 6)
    }
}
