import XCTest
@testable import KGMobileIOS

/// Locks the shareable-snippet format: body + credited (Book, p.N), trimmed,
/// citation-optional.
final class ShareTextTests: XCTestCase {
    func testAppendsCitation() {
        XCTAssertEqual(ShareText.compose("Hello", citation: "AI Engineering, p.5"),
                       "Hello\n\n— AI Engineering, p.5")
    }
    func testNilCitationReturnsTrimmedBody() {
        XCTAssertEqual(ShareText.compose("  Hello  ", citation: nil), "Hello")
    }
    func testBlankCitationIgnored() {
        XCTAssertEqual(ShareText.compose("Hello", citation: "   "), "Hello")
    }
    func testTrimsBodyAndCitation() {
        XCTAssertEqual(ShareText.compose("  Body  ", citation: "  Book, p.1  "), "Body\n\n— Book, p.1")
    }
}
