import XCTest
@testable import AscentMac

@MainActor final class ShellTests: XCTestCase {
    func test_destinations_are_the_six_parity_surfaces_in_order() {
        XCTAssertEqual(Destination.allCases.map(\.title),
                       ["Ask", "Search", "Graph", "Library", "Review", "History"])
    }
}
