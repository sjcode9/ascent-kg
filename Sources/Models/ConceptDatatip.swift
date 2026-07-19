import Foundation

/// GET /api/v1/concepts/:id/datatip — the concept's identity card in one
/// round-trip. All fields nullable except id/name (live contract 2026-07-06;
/// the server clamps evidenceSpan ≤140 chars and topChunk.preview ≤280).
nonisolated struct ConceptDatatip: Codable, Sendable {
    nonisolated struct TopChunk: Codable, Sendable {
        var chunkId: Int
        var weight: Double? = nil
        var preview: String? = nil
        var bookSlug: String? = nil
        var bookTitle: String? = nil
        var bookDomain: String? = nil
        var pageStart: Int? = nil
        var pageEnd: Int? = nil
    }
    var id: Int
    var name: String
    var indexText: String? = nil
    var domains: [String]? = nil
    var neighborCount: Int? = nil
    var auditStatus: String? = nil
    var auditMethod: String? = nil
    var evidenceSpan: String? = nil
    var auditScore: Double? = nil
    var topChunk: TopChunk? = nil

    /// Bridge the top weighted passage to the reading view's citation contract.
    /// (auditStatus stays nil — concept-audit ≠ citation-audit; no borrowed badges.)
    var topCite: Cite? {
        guard let t = topChunk else { return nil }
        return Cite(n: nil, book: t.bookSlug, bookTitle: t.bookTitle, page: t.pageStart,
                    pageStart: t.pageStart, auditStatus: nil, chunkId: t.chunkId,
                    snippet: t.preview)
    }
}
