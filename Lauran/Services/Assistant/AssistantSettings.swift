import Foundation

enum AssistantSettings {
    private static let proactiveSafetyKey = "lauren.proactiveSafetyEnabled"

    nonisolated static var proactiveSafetyEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: proactiveSafetyKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: proactiveSafetyKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: proactiveSafetyKey)
        }
    }
}
