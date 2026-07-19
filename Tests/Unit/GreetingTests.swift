import XCTest
@testable import KGMobileIOS

final class GreetingTests: XCTestCase {

    func test_morningWithoutName_hasNoTrailingComma() {
        XCTAssertEqual(Greeting.line(hour: 9, name: nil), "Good morning")
    }

    func test_afternoonWithName_appendsName() {
        XCTAssertEqual(Greeting.line(hour: 14, name: "Ada"), "Good afternoon, Ada")
    }

    func test_eveningBoundary_at18() {
        XCTAssertEqual(Greeting.line(hour: 18, name: nil), "Good evening")
    }

    func test_noonBoundary_at12_isAfternoon() {
        XCTAssertEqual(Greeting.line(hour: 12, name: nil), "Good afternoon")
    }

    func test_whitespaceOnlyName_treatedAsAbsent() {
        XCTAssertEqual(Greeting.line(hour: 9, name: "  "), "Good morning")
    }
}
