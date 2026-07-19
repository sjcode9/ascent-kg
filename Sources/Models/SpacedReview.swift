import Foundation

/// Which saved passage is most "due" for review = the least-recently-saved
/// (oldest `savedAt`) — a genuine spaced resurfacing, not a recency bias toward
/// the newest clip. (`savedAt` is the proxy for "longest unseen"; last-viewed
/// tracking is a later refinement.) Pure → unit-testable. Default (MainActor)
/// isolation since SavedItem is MainActor-isolated.
enum SpacedReview {
    static func due(from passages: [SavedItem]) -> SavedItem? {
        passages.min { $0.savedAt < $1.savedAt }
    }
}
