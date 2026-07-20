import XCTest
@testable import AscentMac

@MainActor final class ReviewQueueTests: XCTestCase {
    func test_daily_concept_is_deterministic_and_cycles_the_pool() {
        XCTAssertEqual(DailyConcept.forDay(3), DailyConcept.forDay(3))
        XCTAssertEqual(DailyConcept.forDay(0), DailyConcept.forDay(DailyConcept.pool.count))
        XCTAssertEqual(DailyConcept.forDay(-1), DailyConcept.forDay(DailyConcept.pool.count - 1))
    }

    func test_due_review_is_the_longest_unseen_passage() {
        var old = SavedItem(kind: .passage, title: "Old", body: "old body")
        old.savedAt = Date(timeIntervalSince1970: 1_000)
        var recent = SavedItem(kind: .passage, title: "New", body: "new body")
        recent.savedAt = Date(timeIntervalSince1970: 2_000)
        XCTAssertEqual(SpacedReview.due(from: [recent, old])?.title, "Old")
        XCTAssertNil(SpacedReview.due(from: []))
    }
}
