import XCTest
@testable import KGMobileIOS

/// F8 — locks the datatip decode + Cite bridge to the live endpoint shape
/// (GET /api/v1/concepts/:id/datatip, captured 2026-07-06).
final class ConceptDatatipTests: XCTestCase {

    private let liveJSON = #"""
    {"id":153532,"name":"Superlinked",
     "indexText":"Superlinked\n\nQuestions this answers:\nWhat is Superlinked?",
     "domains":["ai-ml"],"neighborCount":136,
     "auditStatus":"verbatim","auditMethod":"l2_evidence_span",
     "evidenceSpan":"Frameworks such as Superlinked make multi-indexing easy.","auditScore":1,
     "topChunk":{"chunkId":197744,"weight":1,
       "preview":"To conclude, by combining the semantic and exact keyword search algorithms…",
       "bookSlug":"llm-engineers-handbook","bookTitle":"LLM Engineer's Handbook",
       "bookDomain":"ai-ml","pageStart":617,"pageEnd":617}}
    """#

    func testDecodesLiveShape() throws {
        let t = try JSONDecoder().decode(ConceptDatatip.self, from: Data(liveJSON.utf8))
        XCTAssertEqual(t.name, "Superlinked")
        XCTAssertEqual(t.neighborCount, 136)
        XCTAssertEqual(t.evidenceSpan, "Frameworks such as Superlinked make multi-indexing easy.")
        XCTAssertEqual(t.topChunk?.chunkId, 197744)
    }

    func testTopCiteBridgesToReadingContract() throws {
        let t = try JSONDecoder().decode(ConceptDatatip.self, from: Data(liveJSON.utf8))
        let c = try XCTUnwrap(t.topCite)
        XCTAssertEqual(c.label, "LLM Engineer's Handbook, p.617")
        XCTAssertEqual(c.chunkId, 197744)
        XCTAssertNil(c.auditStatus)  // concept-audit ≠ citation-audit
    }

    func testNullFieldsDecodeToNothing() throws {
        let t = try JSONDecoder().decode(ConceptDatatip.self, from: Data(#"{"id":1,"name":"x"}"#.utf8))
        XCTAssertNil(t.evidenceSpan)
        XCTAssertNil(t.topCite)
    }
}
