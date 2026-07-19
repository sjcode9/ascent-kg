import XCTest
@testable import KGMobileIOS

/// Locks the saved-collection core: partition, note set/clear/trim, persistence,
/// and back-compat decode of pre-`note` JSON. Unique temp file per store.
@MainActor
final class LibraryStoreTests: XCTestCase {

    private func fresh() -> LibraryStore {
        LibraryStore(filename: "kgm-library-test-\(UUID().uuidString).json")
    }

    func testSavePartitionsAnswersAndPassages() {
        let s = fresh()
        s.save(SavedItem(kind: .passage, title: "AI Engineering", body: "t", citation: "AI Engineering, p.1", chunkId: 5))
        s.save(SavedItem(kind: .answer, title: "ans", body: "body"))
        XCTAssertEqual(s.passages.count, 1)
        XCTAssertEqual(s.answers.count, 1)
    }

    func testUpdateNoteTrimsSetsAndClears() {
        let s = fresh()
        let item = SavedItem(kind: .passage, title: "B", body: "x", chunkId: 9)
        s.save(item)
        s.updateNote(item.id, "  remember this  ")
        XCTAssertEqual(s.passages.first?.note, "remember this")   // trimmed
        s.updateNote(item.id, "   ")                              // whitespace → cleared
        XCTAssertNil(s.passages.first?.note)
        s.updateNote(item.id, "")                                 // empty → cleared
        XCTAssertNil(s.passages.first?.note)
    }

    func testNotePersistsAcrossInstances() {
        let name = "kgm-library-test-\(UUID().uuidString).json"
        let a = LibraryStore(filename: name)
        let item = SavedItem(kind: .passage, title: "C", body: "y", chunkId: 3)
        a.save(item)
        a.updateNote(item.id, "kept note")
        let b = LibraryStore(filename: name)                     // reload from disk
        XCTAssertEqual(b.passages.first?.note, "kept note")
    }

    func testLegacyJSONWithoutNoteDecodes() throws {
        // SavedItem JSON from before `note`/`citation`/`chunkId` existed must still decode.
        let legacy = """
        [{"id":"\(UUID().uuidString)","kind":"passage","title":"Old","body":"z","savedAt":0}]
        """.data(using: .utf8)!
        let items = try JSONDecoder().decode([SavedItem].self, from: legacy)
        XCTAssertEqual(items.count, 1)
        XCTAssertNil(items.first?.note)
        XCTAssertEqual(items.first?.kind, .passage)
    }
}
