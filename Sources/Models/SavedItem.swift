import Foundation

/// A kept item — an answer you saved or a source passage you clipped.
/// (Model extracted from LibraryStore when AscentMac made Models cross-platform.)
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
