import XCTest
@testable import KGMobileIOS

/// Locks the F5 multi-turn history builder to the backend contract:
/// POST /rag + /agent accept history as {role: user|assistant, content: 1..1000}
/// max 6 items (zod schemas, verified live 2026-07-06).
@MainActor
final class ChatHistoryTests: XCTestCase {

    private func msg(_ role: Message.Role, _ text: String, status: Message.Status = .done) -> Message {
        Message(role: role, text: text, status: status)
    }

    func testMapsRolesAndPreservesOrder() {
        let h = ChatModel.history(from: [msg(.user, "What is RAG?"), msg(.assistant, "RAG retrieves then generates.")])
        XCTAssertEqual(h.count, 2)
        XCTAssertEqual(h[0], ["role": "user", "content": "What is RAG?"])
        XCTAssertEqual(h[1], ["role": "assistant", "content": "RAG retrieves then generates."])
    }

    func testCapsAtSixMostRecentTurns() {
        let many = (1...9).map { msg($0 % 2 == 1 ? .user : .assistant, "turn \($0)") }
        let h = ChatModel.history(from: many)
        XCTAssertEqual(h.count, 6)
        XCTAssertEqual(h.first?["content"], "turn 4")
        XCTAssertEqual(h.last?["content"], "turn 9")
    }

    func testDropsStreamingErroredAndEmptyTurns() {
        let h = ChatModel.history(from: [
            msg(.user, "kept"),
            msg(.assistant, "still streaming", status: .streaming),
            msg(.assistant, "errored", status: .error),
            msg(.assistant, ""),
        ])
        XCTAssertEqual(h.count, 1)
        XCTAssertEqual(h.first?["content"], "kept")
    }

    func testBoundsContentToSchemaMax() {
        let long = String(repeating: "x", count: 1500)
        let h = ChatModel.history(from: [msg(.assistant, long)])
        XCTAssertEqual(h.first?["content"]?.count, 1000)
    }
}

/// F6 — locks the POST /api/v1/feedback body to the live zod schema.
final class FeedbackBodyTests: XCTestCase {

    func testAnswerFeedbackCarriesRatingAnswerModeAndThreadMeta() {
        let b = KGClient.feedbackBody(kind: "answer", rating: -1, query: "What is RAG?",
                                      answer: "RAG is…", chunkId: nil, mode: "fast", threadId: "T-1")
        XCTAssertEqual(b["kind"] as? String, "answer")
        XCTAssertEqual(b["rating"] as? Int, -1)
        XCTAssertEqual(b["answer"] as? String, "RAG is…")
        XCTAssertEqual(b["mode"] as? String, "fast")
        XCTAssertEqual((b["meta"] as? [String: String])?["threadId"], "T-1")
        XCTAssertNil(b["chunkId"])
    }

    func testCitationFeedbackRequiresChunkId() {
        let b = KGClient.feedbackBody(kind: "citation", rating: 1, query: "q",
                                      answer: nil, chunkId: 183670, mode: nil, threadId: nil)
        XCTAssertEqual(b["chunkId"] as? Int, 183670)
        XCTAssertNil(b["answer"])
        XCTAssertNil(b["meta"])
    }

    func testQueryBoundedToSchemaMax() {
        let b = KGClient.feedbackBody(kind: "answer", rating: 1, query: String(repeating: "q", count: 3000),
                                      answer: nil, chunkId: nil, mode: nil, threadId: nil)
        XCTAssertEqual((b["query"] as? String)?.count, 2000)
    }
}
