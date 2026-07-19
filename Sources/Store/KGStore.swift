import Foundation

/// Minimal persistence over UserDefaults. The theme feature only needs two keys
/// (family + mode); kept tiny on purpose — grows per feature, not up front.
enum KGStore {
    static func get(_ key: String) -> String? {
        UserDefaults.standard.string(forKey: key)
    }
    static func set(_ key: String, _ value: String) {
        UserDefaults.standard.set(value, forKey: key)
    }
}
