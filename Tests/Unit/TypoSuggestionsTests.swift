import XCTest
@testable import KGMobileIOS

/// F7 — locks the typo-suggestion decode + correction building to the live
/// GET /api/v1/typo-suggestions shape (captured 2026-07-06).
final class TypoSuggestionsTests: XCTestCase {

    private let liveJSON = #"""
    {"suggestions":[
     {"token":"perlin","prefix":"perl","candidates":["Perlin noise","Perl regular expression engine"]},
     {"token":"nois","prefix":"noi","candidates":["noise","noise()","noiseSeed"]}]}
    """#

    private func decoded() throws -> TypoSuggestions {
        try JSONDecoder().decode(TypoSuggestions.self, from: Data(liveJSON.utf8))
    }

    func testDecodesLiveShape() throws {
        let t = try decoded()
        XCTAssertEqual(t.suggestions.count, 2)
        XCTAssertEqual(t.suggestions.first?.token, "perlin")
        XCTAssertEqual(t.suggestions.first?.candidates.first, "Perlin noise")
    }

    func testCorrectionReplacesAndAbsorbsCoveredTokens() throws {
        let opts = try decoded().correctedQueries(for: "Perlin nois")
        XCTAssertEqual(opts.first?.label, "Perlin noise")
        // "Perlin noise" covers the other misspelled token ("nois" → noise),
        // so the leftover is absorbed — not "Perlin noise nois".
        XCTAssertEqual(opts.first?.query, "Perlin noise")
        XCTAssertEqual(opts.count, 3)  // capped, deduped
    }

    func testTokenAbsentFromQueryProducesNothing() {
        let t = TypoSuggestions(suggestions: [.init(token: "zebra", candidates: ["zettel"])])
        XCTAssertTrue(t.correctedQueries(for: "perlin nois").isEmpty)
    }

    func testSelfMatchingTokenIsNotActionable() {
        // "noise" self-matches in the vocabulary → correctly spelled → no chips,
        // even though other candidates exist (the good-query noise guard).
        let t = TypoSuggestions(suggestions: [.init(token: "noise", candidates: ["noise", "noiseSeed"])])
        XCTAssertTrue(t.correctedQueries(for: "white noise").isEmpty)
    }

    func testCorrectlySpelledQueryProducesNothing() throws {
        // "perlin" suggests the full concept, but absorbing "noise" makes the
        // correction identical to the original query → dropped.
        let opts = try decoded().correctedQueries(for: "perlin noise")
        XCTAssertFalse(opts.contains { $0.query.lowercased() == "perlin noise" })
    }
}
