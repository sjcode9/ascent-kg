import Foundation

/// A date-stable "concept of the day" drawn from a curated local pool — an
/// external trigger that re-invites exploration (Hooked p.31), applied ethically
/// for learning, not engagement-farming. Deterministic by day so it's stable all
/// day AND unit-testable. `nonisolated` (pure) so it's callable from anywhere.
nonisolated enum DailyConcept {
    /// Curated concepts the corpus answers well (offline, no network).
    static let pool = [
        "reflexive retrieval", "contextual retrieval", "corrective RAG (CRAG)",
        "chain-of-verification", "knowledge graphs", "vector embeddings",
        "Perlin noise", "L-systems", "affordances and signifiers",
        "the product-minded engineer", "feedback loops", "reranking",
        "agentic retrieval", "faceted search", "graph traversal",
    ]

    /// Deterministic pick for a day index (safe for negative indices).
    static func forDay(_ dayNumber: Int) -> String {
        let n = pool.count
        return pool[((dayNumber % n) + n) % n]
    }

    /// The concept for a given date (defaults to now).
    static func today(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        forDay(calendar.ordinality(of: .day, in: .era, for: date) ?? 0)
    }
}
