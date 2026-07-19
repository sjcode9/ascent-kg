import XCTest
@testable import KGMobileIOS

/// Live integration test for the Graph data path — search concepts, then fetch a
/// concept's weighted neighbors from :4000 (simulator → host).
final class GraphAPITests: XCTestCase {

    func testRelatedAndNeighborsLive() async throws {
        let related = try await KGClient.shared.relatedConcepts(query: "retrieval", limit: 4)
        XCTAssertFalse(related.isEmpty, "no concepts returned from /concepts/related")

        let neighbors = try await KGClient.shared.neighbors(conceptId: related[0].id, limit: 4)
        XCTAssertFalse(neighbors.neighbors.isEmpty, "no neighbors returned for \(related[0].name)")
        XCTAssertEqual(neighbors.concept.id, related[0].id)
    }
}
