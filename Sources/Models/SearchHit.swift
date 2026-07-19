import Foundation

/// A corpus search result from POST /api/v1/search → { results: [{ chunk, score }] }.
nonisolated struct SearchHit: Codable, Identifiable, Sendable {
    nonisolated struct HitChunk: Codable, Sendable {
        var id: Int
        var bookSlug: String? = nil
        var bookTitle: String? = nil
        var heading: String? = nil
        var pageStart: Int? = nil
        var pageEnd: Int? = nil
        var text: String? = nil
    }
    var chunk: HitChunk
    var score: Double? = nil
    var id: Int { chunk.id }

    /// Bridge to the reading view's citation contract.
    var asCite: Cite {
        Cite(n: nil, book: chunk.bookSlug, bookTitle: chunk.bookTitle,
             page: chunk.pageStart, pageStart: chunk.pageStart,
             auditStatus: nil, chunkId: chunk.id, snippet: chunk.text,
             heading: chunk.heading)
    }
}
nonisolated struct SearchResponse: Codable, Sendable { var results: [SearchHit] }
