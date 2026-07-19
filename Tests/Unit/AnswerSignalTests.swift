import XCTest
@testable import KGMobileIOS

/// Locks the F3 transparency-signal distillation to the LIVE backend frame
/// shapes (captured from POST /api/v1/rag, 2026-07-06). The tap is additive —
/// these tests also lock that token/cite frames produce NO signals (curation).
final class AnswerSignalTests: XCTestCase {

    private func frames(_ json: String) -> [AnswerSignal] {
        KGClient.parseSignals(json)
    }

    func testValidationFrameYieldsGrounding() {
        let s = frames(#"{"type":"validation","ok":true,"citationsFound":[1,3],"invalidTags":[],"groundedness":"high"}"#)
        XCTAssertEqual(s.count, 1)
        XCTAssertEqual(s.first?.kind, .grounding)
        XCTAssertEqual(s.first?.detail, "high · cites valid")
    }

    func testFaithfulnessFrameUsesRawVerdict() {
        let s = frames(#"{"type":"faithfulness","faithful":true,"rawVerdict":"faithful","judgeModel":"claude-sonnet-5"}"#)
        XCTAssertEqual(s.first?.kind, .faithfulness)
        XCTAssertEqual(s.first?.detail, "faithful")
    }

    func testVerificationSkippedCarriesReason() {
        let s = frames(#"{"type":"verification","skipped":true,"reason":"faithfulness verdict was faithful"}"#)
        XCTAssertEqual(s.first?.kind, .verification)
        XCTAssertEqual(s.first?.detail, "CoVe skipped — faithfulness verdict was faithful")
    }

    func testSelfQueryYieldsScope() {
        let s = frames(#"{"type":"selfQuery","filters":{"bookSlug":"the-nature-of-code"},"cleanedQuery":"What is Perlin noise?","confidence":0.9}"#)
        XCTAssertEqual(s.first?.kind, .scope)
        XCTAssertEqual(s.first?.detail, "auto-scoped to the-nature-of-code · 90%")
    }

    func testRewrittenYieldsQuery() {
        // Live shape from the F5 wire proof (history-rewrite, 2026-07-06).
        let s = frames(#"{"type":"rewritten","original":"How does it differ from fine-tuning?","rewritten":"How does retrieval augmented generation differ from fine-tuning?","reason":"history-rewrite"}"#)
        XCTAssertEqual(s.first?.kind, .query)
        XCTAssertEqual(s.first?.detail, "→ “How does retrieval augmented generation differ from fine-tuning?”")
    }

    func testScopeDroppedYieldsWidened() {
        let s = frames(#"{"type":"scopeDropped","bookSlug":"ikigai","confidence":0.4,"reason":"low-confidence-no-overlap"}"#)
        XCTAssertEqual(s.first?.detail, "widened — dropped ikigai (low confidence)")
    }

    func testDoneYieldsModelAndDuration() {
        let s = frames(#"{"type":"done","modelUsed":"claude-sonnet-5","durationMs":15650,"cites":[]}"#)
        XCTAssertEqual(s.first?.kind, .model)
        XCTAssertEqual(s.first?.detail, "claude-sonnet-5 · 15.7s")
    }

    func testExtractiveYieldsMode() {
        let s = frames(#"{"type":"extractive","status":"quotes","emitted":27,"dropped":0}"#)
        XCTAssertEqual(s.first?.detail, "quote-only · 27 verbatim spans")
    }

    func testMemoryRecalledCountsEntries() {
        let s = frames(#"{"type":"memoryRecalled","entries":[{"id":1},{"id":2}]}"#)
        XCTAssertEqual(s.first?.detail, "2 lessons recalled")
    }

    func testTokenAndCiteFramesAreCurated() {
        XCTAssertTrue(frames(#"{"type":"token","text":"hi"}"#).isEmpty)
        XCTAssertTrue(frames(#"{"type":"cite","chunkId":1,"book":"X","page":2,"auditStatus":"paraphrase"}"#).isEmpty)
        XCTAssertTrue(frames("not json").isEmpty)
    }
}
