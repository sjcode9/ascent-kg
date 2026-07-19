import XCTest
@testable import KGMobileIOS

/// Locks the faceting math (domain derivation, counts/sort, combinable filter).
/// Pure + deterministic — no network, no SwiftUI.
final class SearchFacetsTests: XCTestCase {

    private func hit(_ id: Int, _ slug: String?) -> SearchHit {
        SearchHit(chunk: SearchHit.HitChunk(id: id, bookSlug: slug))
    }
    private let books: [Book] = [
        Book(slug: "ai-engineering", title: "AI Engineering", domain: "ai-ml", chunkCount: nil),
        Book(slug: "designing-interfaces", title: "Designing Interfaces", domain: "design-ux", chunkCount: nil),
    ]

    func testDomainsCountedAndSortedByFrequency() {
        let hits = [hit(1, "ai-engineering"), hit(2, "ai-engineering"), hit(3, "designing-interfaces")]
        let d = SearchFacets.domains(for: hits, books: books)
        XCTAssertEqual(d.map(\.domain), ["ai-ml", "design-ux"])   // ai-ml (2) before design-ux (1)
        XCTAssertEqual(d.first?.count, 2)
    }

    func testUnknownOrMissingSlugBucketsToOther() {
        let d = SearchFacets.domains(for: [hit(1, "nonexistent"), hit(2, nil)], books: books)
        XCTAssertEqual(d.map(\.domain), ["other"])
        XCTAssertEqual(d.first?.count, 2)
    }

    func testFilterNarrowsToActiveDomain() {
        let hits = [hit(1, "ai-engineering"), hit(2, "designing-interfaces")]
        XCTAssertEqual(SearchFacets.filter(hits, books: books, active: ["design-ux"]).map(\.id), [2])
    }

    func testFilterCombinesDomains() {
        let hits = [hit(1, "ai-engineering"), hit(2, "designing-interfaces")]
        XCTAssertEqual(SearchFacets.filter(hits, books: books, active: ["ai-ml", "design-ux"]).count, 2)
    }

    func testEmptyActiveReturnsAll() {
        let hits = [hit(1, "ai-engineering"), hit(2, "designing-interfaces")]
        XCTAssertEqual(SearchFacets.filter(hits, books: books, active: []).count, 2)
    }
}
