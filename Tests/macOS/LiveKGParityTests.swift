import XCTest
@testable import AscentMac

/// Runs ONLY when the private backend is up and explicitly requested:
/// ASCENT_LIVE_TESTS=1 xcodebuild test … — keeps CI/dev runs offline-pure.
@MainActor final class LiveKGParityTests: XCTestCase {
    func test_liveStream_meetsAnswerSourceContract() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ASCENT_LIVE_TESTS"] == "1",
                          "live contract test runs only with ASCENT_LIVE_TESTS=1 and backend on :4000")
        let source = LiveKG()
        var tokens = 0, cites = 0, done = false
        for try await event in source.stream(query: "What is hybrid search?", depth: .fast, bookSlug: nil, extractive: false) {
            switch event {
            case .token: tokens += 1
            case .cite: cites += 1
            case .done: done = true
            default: break
            }
        }
        XCTAssertGreaterThan(tokens, 10)
        XCTAssertGreaterThanOrEqual(cites, 1)
        XCTAssertTrue(done)
    }
}
