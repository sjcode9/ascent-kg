import XCTest
@testable import KGMobileIOS

/// Deterministic daily-concept rotation (stable per day, wraps, negative-safe).
final class DailyConceptTests: XCTestCase {
    func testForDayIsDeterministicAndWraps() {
        XCTAssertEqual(DailyConcept.forDay(0), DailyConcept.pool[0])
        XCTAssertEqual(DailyConcept.forDay(DailyConcept.pool.count), DailyConcept.pool[0])     // wraps
        XCTAssertEqual(DailyConcept.forDay(1), DailyConcept.forDay(1 + DailyConcept.pool.count))
    }
    func testForDayHandlesNegativeIndex() {
        XCTAssertEqual(DailyConcept.forDay(-1), DailyConcept.pool[DailyConcept.pool.count - 1])
    }
    func testTodayReturnsAPoolMember() {
        XCTAssertTrue(DailyConcept.pool.contains(DailyConcept.today()))
    }
}

/// Spaced review picks the least-recently-saved passage (oldest savedAt).
@MainActor
final class SpacedReviewTests: XCTestCase {
    private func passage(savedAt: Double, id: Int) throws -> SavedItem {
        let json = """
        {"id":"\(UUID().uuidString)","kind":"passage","title":"p\(id)","body":"b","chunkId":\(id),"savedAt":\(savedAt)}
        """.data(using: .utf8)!
        return try JSONDecoder().decode(SavedItem.self, from: json)
    }
    func testDueIsTheOldest() throws {
        let items = [try passage(savedAt: 100, id: 1), try passage(savedAt: 0, id: 2), try passage(savedAt: 50, id: 3)]
        XCTAssertEqual(SpacedReview.due(from: items)?.chunkId, 2)   // savedAt 0 = oldest = most due
    }
    func testEmptyReturnsNil() {
        XCTAssertNil(SpacedReview.due(from: []))
    }
}
