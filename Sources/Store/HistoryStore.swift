import Foundation

struct SavedTurn: Identifiable, Codable, Equatable {
    var id = UUID()
    var role: String   // "user" | "assistant"
    var text: String
    var citation: String?
    /// The first citation's chunk id, so a resumed thread's source chip stays
    /// tappable. Optional + defaulted → turns saved before this decode to nil.
    var citeChunkId: Int? = nil
}

struct SavedThread: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var savedAt: Date
    var turns: [SavedTurn]
    /// The latest answer's citation count and depth ("fast" | "agent"), captured at
    /// save time so the home recent-answers timeline can show "3 cites · fast". Both
    /// optional + defaulted so threads saved before this field decode cleanly (nil =
    /// pre-instrumentation → the row falls back to a turn count).
    var citeCount: Int? = nil
    var depth: String? = nil
}

/// Past conversations — persisted to disk, newest-first. The Ask tab upserts the
/// live thread by its id; History lists them and reopens read-only transcripts.
@Observable
@MainActor
final class HistoryStore {
    private(set) var threads: [SavedThread] = []
    private let url: URL

    init() {
        url = Self.fileURL()
        // UI-test isolation: start with an empty history so the Ask home renders its
        // first-run onboarding state (mirrors ReadingProgressStore's -uitestFreshReading).
        if ProcessInfo.processInfo.arguments.contains("-uitestFreshHistory") {
            try? FileManager.default.removeItem(at: url)
            return
        }
        load()
    }

    func upsert(id: UUID, title: String, turns: [SavedTurn], citeCount: Int? = nil, depth: String? = nil) {
        guard !turns.isEmpty else { return }
        if let i = threads.firstIndex(where: { $0.id == id }) {
            var t = threads.remove(at: i)
            t.title = title; t.turns = turns; t.savedAt = Date()
            t.citeCount = citeCount; t.depth = depth
            threads.insert(t, at: 0)
        } else {
            threads.insert(SavedThread(id: id, title: title, savedAt: Date(), turns: turns,
                                       citeCount: citeCount, depth: depth), at: 0)
        }
        persist()
    }

    func remove(at offsets: IndexSet) {
        let ids = offsets.map { threads[$0].id }
        threads.removeAll { ids.contains($0.id) }
        persist()
    }

    private func load() {
        guard let d = try? Data(contentsOf: url), let a = try? JSONDecoder().decode([SavedThread].self, from: d) else { return }
        threads = a
    }
    private func persist() {
        guard let d = try? JSONEncoder().encode(threads) else { return }
        try? d.write(to: url, options: .atomic)
    }
    private static func fileURL() -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("kgm-history.json")
    }
}
