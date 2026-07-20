import XCTest
import SwiftUI
@testable import AscentMac

@MainActor final class MacThemeTests: XCTestCase {
    func test_tokens_exist_and_fonts_resolve() {
        XCTAssertNotEqual(MacTheme.bg, MacTheme.surfaceHi)
        XCTAssertNotEqual(MacTheme.accent, MacTheme.pass)
        _ = MacTheme.display(24)
        _ = MacTheme.mono(11)
        Track.event("theme_smoke", ["ok": "1"])
    }
}
