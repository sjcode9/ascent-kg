import XCTest
@testable import KGMobileIOS

/// F9 — locks the lessons decode to the live GET /api/v1/memory/lessons shape
/// (captured 2026-07-06; snake_case keys, metadata differs by kind).
final class LessonTests: XCTestCase {

    private let liveJSON = #"""
    {"count":2,"kinds":["reflective","procedural"],"lessons":[
      {"id":273,"thread_id":"E3C1D310-1","kind":"reflective",
       "content":"Q: What is reflexive retrieval?\nA: It re-checks weak evidence.",
       "metadata":{"source":"manual","original_question":"…"},
       "importance":0.417,"hits":0,"created_at":"2026-06-20 08:08:12"},
      {"id":270,"thread_id":"t-178","kind":"procedural",
       "content":"When you need to reduce perceived latency…\nPreconditions: content can be prioritized.",
       "metadata":{"trigger":"reduce perceived latency while fetching","preconditions":["prioritizable content"]},
       "importance":0.346,"hits":2,"created_at":"2026-06-16 06:05:44"}]}
    """#

    func testDecodesLiveShapeAndKinds() throws {
        let r = try JSONDecoder().decode(LessonsResponse.self, from: Data(liveJSON.utf8))
        XCTAssertEqual(r.lessons.count, 2)
        XCTAssertFalse(r.lessons[0].isRecipe)
        XCTAssertTrue(r.lessons[1].isRecipe)
        XCTAssertEqual(r.lessons[1].metadata?.trigger, "reduce perceived latency while fetching")
        XCTAssertEqual(r.lessons[1].hits, 2)
    }

    func testTitleStripsQuestionPrefixAndTakesFirstLine() throws {
        let r = try JSONDecoder().decode(LessonsResponse.self, from: Data(liveJSON.utf8))
        XCTAssertEqual(r.lessons[0].title, "What is reflexive retrieval?")
        XCTAssertEqual(r.lessons[1].title, "When you need to reduce perceived latency…")
    }

    func testDateLabelIsHonestDatePrefix() throws {
        let r = try JSONDecoder().decode(LessonsResponse.self, from: Data(liveJSON.utf8))
        XCTAssertEqual(r.lessons[0].dateLabel, "2026-06-20")
    }
}
