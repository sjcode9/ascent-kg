import XCTest
@testable import AscentMac

@MainActor final class ReaderMeasureTests: XCTestCase {
    func test_width_stays_in_measure_comfort_band() {
        // 50–80 characters per line: the column must widen with type size
        // but never leave the comfortable band.
        let small = ReaderMeasure.width(fontSize: 12)
        let medium = ReaderMeasure.width(fontSize: 15)
        let large = ReaderMeasure.width(fontSize: 19)
        XCTAssertLessThanOrEqual(small, medium)
        XCTAssertLessThanOrEqual(medium, large)
        for width in [small, medium, large] {
            XCTAssertGreaterThanOrEqual(width, 460)
            XCTAssertLessThanOrEqual(width, 760)
        }
    }
}
