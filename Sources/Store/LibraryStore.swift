import Foundation

/// A kept item — an answer you saved or a source passage you clipped.
struct SavedItem: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case answer, passage }
    let id: UUID
    var kind: Kind
    var title: String        // book title (passage) or a short answer lead
    var body: String         // answer text or passage text
    var citation: String?    // "Book, p.N"
    var chunkId: Int?        // passage → reopen in the reading view
    var note: String?        // optional personal annotation (highlights + notes)
    var savedAt: Date

    init(kind: Kind, title: String, body: String, citation: String? = nil, chunkId: Int? = nil, note: String? = nil) {
        self.id = UUID(); self.kind = kind; self.title = title; self.body = body
        self.citation = citation; self.chunkId = chunkId; self.note = note; self.savedAt = Date()
    }
}

/// The Library collection — persisted to a JSON file so it survives launches.
@Observable
@MainActor
final class LibraryStore {
    private(set) var items: [SavedItem] = []
    private let url: URL

    init(filename: String = "kgm-library.json") {
        url = Self.fileURL(filename)
        // UI-test isolation: start with nothing saved so the reader's first
        // passage is reliably "Save passage" (not an already-clipped one).
        if ProcessInfo.processInfo.arguments.contains("-uitestFreshLibrary") {
            try? FileManager.default.removeItem(at: url)
            return
        }
        load()
    }

    var answers: [SavedItem] { items.filter { $0.kind == .answer } }
    var passages: [SavedItem] { items.filter { $0.kind == .passage } }

    func save(_ item: SavedItem) {
        items.insert(item, at: 0)
        persist()
        Track.event("item_saved", ["kind": item.kind.rawValue])
    }

    func remove(_ item: SavedItem) {
        items.removeAll { $0.id == item.id }
        persist()
    }

    /// Attach/replace/clear a passage's note. Empty string clears it to nil.
    func updateNote(_ id: UUID, _ note: String?) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[i].note = (trimmed?.isEmpty ?? true) ? nil : trimmed
        persist()
        Track.event("note_saved", ["chunkId": "\(items[i].chunkId ?? 0)", "hasNote": items[i].note == nil ? "false" : "true"])
    }

    func remove(_ kind: SavedItem.Kind, at offsets: IndexSet) {
        let group = kind == .answer ? answers : passages
        let ids = offsets.map { group[$0].id }
        items.removeAll { ids.contains($0.id) }
        persist()
    }

    private func load() {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([SavedItem].self, from: data) else { return }
        items = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static func fileURL(_ filename: String) -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(filename)
    }
}
