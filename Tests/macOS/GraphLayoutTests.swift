import XCTest
@testable import AscentMac

@MainActor final class GraphLayoutTests: XCTestCase {
    func test_positions_are_distinct_deterministic_and_on_the_circle() {
        let center = CGPoint(x: 400, y: 400)
        let first = GraphLayout.positions(count: 8, center: center, radius: 200)
        let second = GraphLayout.positions(count: 8, center: center, radius: 200)
        XCTAssertEqual(first, second, "layout must be deterministic")
        XCTAssertEqual(Set(first.map { "\(Int($0.x)),\(Int($0.y))" }).count, 8, "positions must be distinct")
        for point in first {
            let distance = hypot(point.x - center.x, point.y - center.y)
            XCTAssertEqual(distance, 200, accuracy: 0.5)
        }
    }

    func test_zero_count_yields_empty() {
        XCTAssertTrue(GraphLayout.positions(count: 0, center: .zero, radius: 100).isEmpty)
    }
}
