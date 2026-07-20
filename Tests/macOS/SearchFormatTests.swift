import XCTest
import SwiftUI
@testable import AscentMac

@MainActor final class SearchFormatTests: XCTestCase {
    func test_highlight_marks_all_case_insensitive_occurrences() {
        let out = SearchFormat.highlight("Perlin noise and perlin fields", terms: ["perlin"])
        let marked = out.runs.filter { $0.backgroundColor != nil }.count
        XCTAssertEqual(marked, 2)
    }

    func test_highlight_without_match_leaves_text_unstyled() {
        let out = SearchFormat.highlight("vectors and forces", terms: ["perlin"])
        XCTAssertEqual(out.runs.filter { $0.backgroundColor != nil }.count, 0)
    }

    func test_corrected_query_replaces_only_flagged_tokens() {
        let suggestions = TypoSuggestions(suggestions: [
            .init(token: "perlan", prefix: nil, candidates: ["perlin"])
        ])
        XCTAssertEqual(SearchFormat.correctedQuery(from: "perlan noise", suggestions: suggestions),
                       "perlin noise")
        XCTAssertNil(SearchFormat.correctedQuery(from: "perlin noise", suggestions: TypoSuggestions()))
    }
}
