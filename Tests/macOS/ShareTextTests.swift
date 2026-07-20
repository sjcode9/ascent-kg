import XCTest
@testable import AscentMac

@MainActor final class ShareTextTests: XCTestCase {
    func test_compose_credits_the_citation_beneath_the_body() {
        XCTAssertEqual(ShareText.compose("RAG retrieves before it generates.",
                                         citation: "AI Engineering, p.496"),
                       "RAG retrieves before it generates.\n\n— AI Engineering, p.496")
    }

    func test_compose_without_citation_is_the_trimmed_body_alone() {
        XCTAssertEqual(ShareText.compose("  An uncited note.  ", citation: nil),
                       "An uncited note.")
        XCTAssertEqual(ShareText.compose("Body.", citation: "   "), "Body.")
    }
}
