import Foundation

/// Pure faceting over a search result set (Designing Interfaces p.880: facets
/// reflect the data; p.119 combine attribute filters; iterative client-side
/// refinement). Domain is derived per-hit via the books' slug→domain map.
/// Extracted from SearchView so the logic is deterministically unit-testable.
enum SearchFacets {
    nonisolated static func domain(of hit: SearchHit, slugToDomain: [String: String]) -> String {
        hit.chunk.bookSlug.flatMap { slugToDomain[$0] } ?? "other"
    }

    nonisolated static func slugToDomain(_ books: [Book]) -> [String: String] {
        Dictionary(books.map { ($0.slug, $0.domain ?? "other") }, uniquingKeysWith: { a, _ in a })
    }

    /// Domains present in the hits, with counts — most-frequent first, ties A→Z.
    nonisolated static func domains(for hits: [SearchHit], books: [Book]) -> [(domain: String, count: Int)] {
        let map = slugToDomain(books)
        var counts: [String: Int] = [:]
        for h in hits { counts[domain(of: h, slugToDomain: map), default: 0] += 1 }
        return counts
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .map { (domain: $0.key, count: $0.value) }
    }

    /// Hits whose domain is in the active set. Empty set = no filter (all hits).
    nonisolated static func filter(_ hits: [SearchHit], books: [Book], active: Set<String>) -> [SearchHit] {
        guard !active.isEmpty else { return hits }
        let map = slugToDomain(books)
        return hits.filter { active.contains(domain(of: $0, slugToDomain: map)) }
    }
}
