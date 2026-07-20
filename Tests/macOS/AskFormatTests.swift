import XCTest
@testable import AscentMac

@MainActor final class AskFormatTests: XCTestCase {
    func test_done_summary_names_verdict_depth_cites_elapsed() {
        XCTAssertEqual(AskFormat.summary(status: .done, citeCount: 6, elapsedMs: 3200, depthLabel: "fast", errorTitle: nil),
                       "ok · fast · 6 cites · 3.2s")
        XCTAssertEqual(AskFormat.summary(status: .done, citeCount: 11, elapsedMs: 12437, depthLabel: "agent", errorTitle: nil),
                       "ok · agent · 11 cites · 12.4s")
        XCTAssertEqual(AskFormat.summary(status: .done, citeCount: 1, elapsedMs: nil, depthLabel: "fast", errorTitle: nil),
                       "ok · fast · 1 cite")
    }

    func test_error_summary_names_the_failure() {
        XCTAssertEqual(AskFormat.summary(status: .error, citeCount: 0, elapsedMs: nil, depthLabel: "fast", errorTitle: "rag failed"),
                       "failed · rag failed")
    }

    func test_streaming_summary_is_empty_because_the_phase_trio_renders_instead() {
        XCTAssertEqual(AskFormat.summary(status: .streaming, citeCount: 0, elapsedMs: nil, depthLabel: "fast", errorTitle: nil), "")
    }

    func test_snippet_display_reflows_pdf_linebreaks_and_strips_markers() {
        let raw = "Figure 6-1. The **retrieve-then-generate** pattern.\n\nThe model was\nreferred to as the _document reader_ ."
        XCTAssertEqual(AskFormat.snippetDisplay(raw),
                       "Figure 6-1. The retrieve-then-generate pattern. The model was referred to as the document reader .")
    }

    func test_snippet_display_caps_length_honestly() {
        let long = String(repeating: "evidence ", count: 60)
        XCTAssertEqual(AskFormat.snippetDisplay(long).count, 320)
    }
}
