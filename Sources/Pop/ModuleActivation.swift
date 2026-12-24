import Foundation
import PopCore

/// Whether a module is switched on, for the menu bar and background collectors.
@MainActor
enum ModuleActivation {
    static let didChange = Notification.Name("pop.moduleActivationDidChange")
    static let inactiveKey = "inactiveModules"

    static func isOn(_ module: String) -> Bool {
        !inactiveModules().contains(module)
    }

    static func inactiveModules() -> Set<String> {
        let list = UserDefaults.standard.stringArray(forKey: inactiveKey) ?? []
        return Set(list)
    }

    static func set(_ module: String, active: Bool) {
        var current = inactiveModules()
        if active { current.remove(module) } else { current.insert(module) }
        UserDefaults.standard.set(Array(current).sorted(), forKey: inactiveKey)
        announceChange()
    }

    static func announceChange() {
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
