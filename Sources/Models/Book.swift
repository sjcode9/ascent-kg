import Foundation

/// A corpus book (from /healthz `books[]`).
nonisolated struct Book: Codable, Identifiable, Sendable {
    var slug: String
    var title: String
    var domain: String?
    var chunkCount: Int?
    var id: String { slug }
}
nonisolated struct HealthBooks: Codable, Sendable { var books: [Book] }

/// A sequential chunk of a book, for the in-app reader.
nonisolated struct BookChunk: Codable, Identifiable, Sendable {
    var id: Int
    var heading: String?
    var pageStart: Int?
    var text: String?
}
nonisolated struct BookChunksResponse: Codable, Sendable { var chunks: [BookChunk] }

/// A chapter from /books/:slug/toc — heading + first page + first-chunk index
/// (the jump target: /chunks?from=idx lands on the chapter's opening passage).
nonisolated struct TocChapter: Codable, Identifiable, Sendable {
    var heading: String
    var pageStart: Int?
    var idx: Int
    var id: Int { idx }
}
nonisolated struct BookTocResponse: Codable, Sendable { var chapters: [TocChapter] }

/// Domain → community display name + a stable group order.
enum KGDomain {
    static let order = ["ai-ml", "design-ux", "creative-coding", "frontend-react",
                        "backend-infra", "cs-foundations", "product-engineering",
                        "professional-dev", "course-mdia3540"]
    static func name(_ d: String?) -> String {
        switch d {
        case "ai-ml": return "AI & Machine Learning"
        case "design-ux": return "Design & UX"
        case "creative-coding": return "Creative Coding"
        case "frontend-react": return "Frontend & React"
        case "backend-infra": return "Backend & Infrastructure"
        case "cs-foundations": return "CS Foundations"
        case "product-engineering": return "Product Engineering"
        case "professional-dev": return "Professional Development"
        case "course-mdia3540": return "MDIA 3540 — Course"
        default: return (d ?? "other").replacingOccurrences(of: "-", with: " ").capitalized
        }
    }
}
