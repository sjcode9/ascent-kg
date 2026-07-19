import Foundation

/// Time-of-day greeting for the Ask home. The name is optional — the app
/// ships with no personal default; users set theirs in Settings → Profile.
/// `nonisolated` so unit tests (non-MainActor target) can call it directly,
/// matching the Models/ convention (e.g. ChunkText).
nonisolated enum Greeting {
    static func line(hour: Int, name: String?) -> String {
        let part = hour < 12 ? "morning" : (hour < 18 ? "afternoon" : "evening")
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "Good \(part)" : "Good \(part), \(trimmed)"
    }
}
