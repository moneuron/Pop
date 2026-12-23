import Combine
import Foundation
import CoreGraphics
import HopCore

@MainActor
final class AppModel: ObservableObject {
    /// For emergency cleanup of awake on app exit.
    static var sharedKeepAwake: KeepAwakeController?

    let keepAwake: KeepAwakeController
    let updater = UpdateChecker()
    let torrent = TorrentController()
    let todos: TodosController
    let keyboardLock = KeyboardLockController()
    let vpn: VPNController

    var hasActiveUpdateWork: Bool {
        (keepAwake.isActive && keepAwake.until != nil) || keyboardLock.isLocked || torrent.busyForUpdate
    }

    let activity = ActivityTracker()
    var isPanelOpen: (() -> Bool)?

    let barChanged = PassthroughSubject<Void, Never>()
    private var redraw = PanelRedraw()

    @Published var themeVersion = 0
    @Published var openTab: PanelView.InitialScreen?
    var closePanel: (() -> Void)?
    var reopenPanel: ((PanelView.InitialScreen?) -> Void)?
    var panelKeyboardCaptured = false
    var panelTabHitRect: CGRect?
    var panelTabButtonRects: [UUID: CGRect] = [:]
    var panelTabGeometryChanged: (() -> Void)?
    var panelFocusChanged: (() -> Void)?
    var panelContentSizeChanged: ((CGSize) -> Void)?
    var panelScreenVisibleHeight: CGFloat?
    var panelContentSizeWillChange: ((CGSize) -> Void)?
    var openSettingsWindow: (() -> Void)?
    @Published var settingsSectionRequest: String?
    var openTorrentAddSheet: ((TorrentController.AddSource) -> Void)?
    var requestQuit: (() -> Void)?
    var raiseOpenWindows: (() -> Void)?
    var refreshTheme: (() -> Void)?

    private var forwarders: [AnyCancellable] = []

    init(preview: Bool = false) {
        keepAwake = preview ? KeepAwakeController(demo: true) : KeepAwakeController()
        todos = TodosController(demo: preview)
        vpn = VPNController(demo: preview)
        if preview {
            let lang = L10n.current
            todos.add(text: L10n.t(.onbSampleTaskA, lang))
            todos.add(text: L10n.t(.onbSampleTaskB, lang))
            torrent.loadDemo()
            keyboardLock.loadDemo()
        }
        Self.sharedKeepAwake = keepAwake
        forwarders.append(keepAwake.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
        forwarders.append(updater.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
        forwarders.append(torrent.objectWillChange.sink { [weak self] in
            self?.panelModuleChanged()
        })
        forwarders.append(todos.objectWillChange.sink { [weak self] in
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
