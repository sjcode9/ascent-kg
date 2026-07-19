import Foundation

/// Where the reader left off in a book — a CONTENT marker (chunk id + absolute
/// index), never a pixel offset (Designing Interfaces p.1118: preserve position
/// by a resumable marker). Index drives the honest ~% (index / chunkCount).
struct ReadingMark: Codable, Equatable {
    var chunkId: Int
    var index: Int
    var updatedAt: Date
    /// The chunk's `pageStart` captured at this position — honest wayfinding for the
    /// home resume card ("p.508"). Optional + defaulted so marks written before this
    /// field decode cleanly (page → nil → the card falls back to "passage N of M").
    var page: Int? = nil
    /// The chapter heading at this position (when the book has a TOC) — shown on
    /// the home Continue-reading card. Optional + defaulted → old marks decode nil.
    var heading: String? = nil
}

/// Per-book reading position, persisted to JSON so reopening a book restores
/// silently (Designing Interfaces p.58: reentrance — restore automatically, don't
/// ask). Mirrors LibraryStore/HistoryStore. Advance-only: scrolling back up never
/// regresses the saved furthest position.
@Observable
@MainActor
final class ReadingProgressStore {
    private(set) var marks: [String: ReadingMark] = [:]   // slug → furthest mark
    private let url: URL

    init(filename: String = "kgm-reading-progress.json") {
        url = Self.fileURL(filename)
        // UI-test isolation: start with an empty Continue-reading shelf so book
        // titles appear exactly once (the shelf would otherwise duplicate a title).
        if ProcessInfo.processInfo.arguments.contains("-uitestFreshReading") {
            try? FileManager.default.removeItem(at: url)
            return
        }
        load()
    }

    /// Record the furthest chunk reached. Advance-only — ignores a smaller index
    /// (scroll-up), so "continue" always resumes the deepest point.
    func mark(slug: String, chunkId: Int, index: Int, page: Int? = nil, heading: String? = nil) {
        if let prev = marks[slug], prev.index >= index { return }
        marks[slug] = ReadingMark(chunkId: chunkId, index: index, updatedAt: Date(), page: page, heading: heading)
        persist()
        Track.event("reading_progress_saved", ["slug": slug, "index": "\(index)"])
    }

    func resume(slug: String) -> ReadingMark? { marks[slug] }

    /// Honest fraction read (0…1) from index / total. nil when unknown.
    func progress(slug: String, total: Int?) -> Double? {
        guard let m = marks[slug], let total, total > 0 else { return nil }
        return min(1.0, Double(m.index + 1) / Double(total))
    }

    func clear(slug: String) {
        guard marks[slug] != nil else { return }
        marks[slug] = nil
        persist()
    }

    /// Slugs with saved progress, most-recently-read first (Continue-reading shelf).
    func inProgressSlugs() -> [String] {
        marks.sorted { $0.value.updatedAt > $1.value.updatedAt }.map(\.key)
    }

    private func load() {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: ReadingMark].self, from: data) else { return }
        marks = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(marks) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static func fileURL(_ filename: String) -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(filename)
    }
}
