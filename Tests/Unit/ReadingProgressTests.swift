import XCTest
@testable import KGMobileIOS

/// Locks the reading-progress core: advance-only marking + honest % math.
/// Each store uses a unique temp file so tests never touch the real progress file.
@MainActor
final class ReadingProgressTests: XCTestCase {

    private func freshStore() -> ReadingProgressStore {
        ReadingProgressStore(filename: "kgm-reading-progress-test-\(UUID().uuidString).json")
    }

    func testAdvanceOnlyIgnoresScrollUp() {
        let s = freshStore()
        s.mark(slug: "ai-engineering", chunkId: 100, index: 10)
        s.mark(slug: "ai-engineering", chunkId: 50, index: 4)   // scroll-up must not regress
        XCTAssertEqual(s.resume(slug: "ai-engineering")?.index, 10)
        XCTAssertEqual(s.resume(slug: "ai-engineering")?.chunkId, 100)
    }

    func testAdvanceMovesForward() {
        let s = freshStore()
        s.mark(slug: "b", chunkId: 1, index: 1)
        s.mark(slug: "b", chunkId: 9, index: 20)
        XCTAssertEqual(s.resume(slug: "b")?.index, 20)
        XCTAssertEqual(s.resume(slug: "b")?.chunkId, 9)
    }

    func testProgressFraction() {
        let s = freshStore()
        s.mark(slug: "c", chunkId: 5, index: 49)               // 50th chunk → 50%
        XCTAssertEqual(s.progress(slug: "c", total: 100) ?? -1, 0.5, accuracy: 0.001)
        XCTAssertNil(s.progress(slug: "c", total: nil))        // unknown total
        XCTAssertNil(s.progress(slug: "missing", total: 100))  // unread book
    }

    func testProgressCapsAtOne() {
        let s = freshStore()
        s.mark(slug: "d", chunkId: 1, index: 200)
        XCTAssertEqual(s.progress(slug: "d", total: 100) ?? -1, 1.0, accuracy: 0.001)
    }

    func testClearRemovesMark() {
        let s = freshStore()
        s.mark(slug: "e", chunkId: 1, index: 5)
        s.clear(slug: "e")
        XCTAssertNil(s.resume(slug: "e"))
    }

    func testPersistsAcrossInstances() {
        let name = "kgm-reading-progress-test-\(UUID().uuidString).json"
        let a = ReadingProgressStore(filename: name)
        a.mark(slug: "f", chunkId: 7, index: 7)
        let b = ReadingProgressStore(filename: name)   // reload from disk
        XCTAssertEqual(b.resume(slug: "f")?.index, 7)
    }
}
