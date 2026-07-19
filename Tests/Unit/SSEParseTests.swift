import XCTest
@testable import KGMobileIOS

/// Locks the backend SSE contract → KGEvent mapping (the riskiest part of
/// feature 3). Pure, deterministic; no network, no keyboard.
final class SSEParseTests: XCTestCase {

    func testToken() {
        guard case .token(let t)? = KGClient.parseEvent(#"{"type":"token","text":"hi"}"#) else {
            return XCTFail("expected .token")
        }
        XCTAssertEqual(t, "hi")
    }

    func testDoneWithCitesFormatsLabel() {
        let json = #"{"type":"done","cites":[{"bookTitle":"AI Engineering","page":273,"n":1}],"durationMs":900}"#
        guard case .done(let cites, let ms)? = KGClient.parseEvent(json) else {
            return XCTFail("expected .done")
        }
        XCTAssertEqual(cites.first?.label, "AI Engineering, p.273")
        XCTAssertEqual(ms, 900)
    }

    func testCiteFrameCarriesAuditStatus() {
        // Real frame shape captured live from POST /api/v1/rag (2026-07-06 recon).
        let json = #"{"type":"cite","chunkId":183670,"book":"AI Engineering","page":496,"auditStatus":"paraphrase"}"#
        guard case .cite(let c)? = KGClient.parseEvent(json) else {
            return XCTFail("expected .cite")
        }
        XCTAssertEqual(c.auditStatus, "paraphrase")
        XCTAssertNil(c.heading)  // streaming cite frames carry no heading
    }

    func testDoneCitesCarryHeadingAndAudit() {
        // Real done.cites[] item shape captured live (heading arrives only here).
        let json = #"{"type":"done","cites":[{"n":1,"id":183670,"bookSlug":"ai-engineering","bookTitle":"AI Engineering","heading":"Chapter 6. RAG and Agents","pageStart":496,"pageEnd":496,"auditStatus":"verbatim"}],"durationMs":900}"#
        guard case .done(let cites, _)? = KGClient.parseEvent(json) else {
            return XCTFail("expected .done")
        }
        XCTAssertEqual(cites.first?.heading, "Chapter 6. RAG and Agents")
        XCTAssertEqual(cites.first?.auditStatus, "verbatim")
        XCTAssertEqual(cites.first?.label, "AI Engineering, p.496")
    }

    func testAnswerEventCarriesCitations() {
        let json = #"{"type":"answer","text":"x","citations":[{"book":"hooked","page":12}]}"#
        guard case .answer(let text, let cites)? = KGClient.parseEvent(json) else {
            return XCTFail("expected .answer")
        }
        XCTAssertEqual(text, "x")
        XCTAssertEqual(cites.count, 1)
    }

    func testMalformedFramesAreSkipped() {
        XCTAssertNil(KGClient.parseEvent("not json"))
        XCTAssertNil(KGClient.parseEvent(#"{"no":"type"}"#))
    }

    func testUnknownTypeFallsToOther() {
        guard case .other(let t)? = KGClient.parseEvent(#"{"type":"tools_selected"}"#) else {
            return XCTFail("expected .other")
        }
        XCTAssertEqual(t, "tools_selected")
    }

    func testAgentEvents() {
        guard case .plan(let r)? = KGClient.parseEvent(#"{"type":"plan","reason":"break it down"}"#) else {
            return XCTFail("expected .plan")
        }
        XCTAssertEqual(r, "break it down")
        guard case .think(let it)? = KGClient.parseEvent(#"{"type":"think","iteration":2}"#) else {
            return XCTFail("expected .think")
        }
        XCTAssertEqual(it, 2)
        guard case .reflection(let useful, _)? = KGClient.parseEvent(#"{"type":"reflection","useful":false}"#) else {
            return XCTFail("expected .reflection")
        }
        XCTAssertEqual(useful, false)
    }

    func testFastPhaseEvents() {
        if case .retrievalDone? = KGClient.parseEvent(#"{"type":"retrieved"}"#) {} else { XCTFail("expected .retrievalDone") }
        if case .verifying? = KGClient.parseEvent(#"{"type":"verification"}"#) {} else { XCTFail("expected .verifying") }
        if case .verifying? = KGClient.parseEvent(#"{"type":"faithfulness"}"#) {} else { XCTFail("expected .verifying") }
    }

    func testRefusedMapsMessage() {
        guard case .refused(let m)? = KGClient.parseEvent(#"{"type":"refused","message":"off-corpus"}"#) else {
            return XCTFail("expected .refused")
        }
        XCTAssertEqual(m, "off-corpus")
    }
}
