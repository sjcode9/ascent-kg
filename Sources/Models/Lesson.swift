import Foundation

/// GET /api/v1/memory/lessons — the READ side of the memory the app already
/// writes: reflective lessons (Keep → save-lesson, ADR-069) and procedural
/// recipes distilled from clusters of successful answers (ADR-074). Content
/// arrives decrypted; metadata carries trigger/preconditions for recipes.
nonisolated struct Lesson: Codable, Identifiable, Sendable {
    nonisolated struct Metadata: Codable, Sendable {
        var trigger: String? = nil
        var preconditions: [String]? = nil
        var source: String? = nil
    }

    var id: Int
    var threadId: String? = nil
    var kind: String
    var content: String
    var metadata: Metadata? = nil
    var importance: Double? = nil
    var hits: Int? = nil
    var createdAt: String? = nil

    private enum CodingKeys: String, CodingKey {
        case id, kind, content, metadata, importance, hits
        case threadId = "thread_id"
        case createdAt = "created_at"
    }

    var isRecipe: Bool { kind == "procedural" }
    /// First content line as the row title ("Q: " prefix stripped for lessons).
    var title: String {
        let first = content.split(separator: "\n", maxSplits: 1).first.map(String.init) ?? content
        return first.hasPrefix("Q: ") ? String(first.dropFirst(3)) : first
    }
    /// "2026-06-20 08:08:12" → "2026-06-20" (honest, no invented relative time).
    var dateLabel: String? { createdAt.map { String($0.prefix(10)) } }
}

nonisolated struct LessonsResponse: Codable, Sendable {
    var count: Int? = nil
    var lessons: [Lesson] = []
}
