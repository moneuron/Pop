import Combine
import Foundation
import CoreGraphics
import PopCore

@MainActor
final class AppModel: ObservableObject {
    /// For emergency cleanup of awake on app exit.
    static var sharedKeepAwake: KeepAwakeController?

    let keepAwake: KeepAwakeController
    let torrent = TorrentController()
    let keyboardLock = KeyboardLockController()
    let vpn: VPNController

    var isPanelOpen: (() -> Bool)?

    let barChanged = PassthroughSubject<Void, Never>()
    private var redraw = PanelRedraw()

    @Published var themeVersion = 0
    var closePanel: (() -> Void)?
    var reopenPanel: (() -> Void)?
    var panelKeyboardCaptured = false
    var panelFocusChanged: (() -> Void)?
    var panelContentSizeChanged: ((CGSize) -> Void)?
    var panelScreenVisibleHeight: CGFloat?
    var panelContentSizeWillChange: ((CGSize) -> Void)?
    var openSettingsWindow: (() -> Void)?
    var openTorrentAddSheet: ((TorrentController.AddSource) -> Void)?
    var requestQuit: (() -> Void)?
    var raiseOpenWindows: (() -> Void)?
    var refreshTheme: (() -> Void)?

    private var forwarders: [AnyCancellable] = []

    init(preview: Bool = false) {
        keepAwake = preview ? KeepAwakeController(demo: true) : KeepAwakeController()
        vpn = VPNController(demo: preview)
        if preview {
            torrent.loadDemo()
            keyboardLock.loadDemo()
        }
        Self.sharedKeepAwake = keepAwake
        forwarders.append(keepAwake.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
        forwarders.append(torrent.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
        forwarders.append(keyboardLock.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
        forwarders.append(vpn.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
    }

    private func panelModuleChanged() {
        barChanged.send()
        if redraw.ticks() { objectWillChange.send() }
    }

    func setPanelVisible(_ visible: Bool, surface: String) {
        if redraw.setVisible(visible, surface: surface) { objectWillChange.send() }
    }
}
