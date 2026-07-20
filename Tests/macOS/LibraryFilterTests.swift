import XCTest
@testable import AscentMac

@MainActor final class LibraryFilterTests: XCTestCase {
    private let books = [
        Book(slug: "a", title: "A", domain: "ai-ml", chunkCount: 10),
        Book(slug: "b", title: "B", domain: "creative-coding", chunkCount: 20),
        Book(slug: "c", title: "C", domain: "ai-ml", chunkCount: 30),
        Book(slug: "d", title: "D", domain: nil, chunkCount: nil),
    ]

    func test_apply_nil_domain_returns_all() {
        XCTAssertEqual(LibraryFilter.apply(books: books, domain: nil).map(\.slug), ["a", "b", "c", "d"])
    }

    func test_apply_domain_filters_exactly() {
        XCTAssertEqual(LibraryFilter.apply(books: books, domain: "ai-ml").map(\.slug), ["a", "c"])
    }

    func test_domains_are_unique_sorted_and_skip_nil() {
        XCTAssertEqual(LibraryFilter.domains(of: books), ["ai-ml", "creative-coding"])
    }
}
