import XCTest

/// Design-handoff screenshot tour. Captures every primary surface plus the
/// Clay/Loam/Dune × light/dark theme matrix as XCTAttachments, for the senior
/// designer handoff folder (docs/kg-design-handoff/03-assets/screenshots/ios).
///
/// Run on iPhone 17 Pro / iOS 27 against a live backend (:4000). Extract the
/// PNGs from the .xcresult with xcresulttool. Every step is guarded and
/// `continueAfterFailure = true`, so a single missed query never aborts the
/// tour — it captures whatever it can reach.
final class HandoffScreenshotTests: XCTestCase {

    override func setUp() { continueAfterFailure = true }

    private func snap(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Tap a segmented-control segment by title, with a plain-button fallback.
    private func tapSegment(_ app: XCUIApplication, _ title: String) {
        let seg = app.segmentedControls.buttons[title]
        if seg.waitForExistence(timeout: 2) { seg.tap(); return }
        let btn = app.buttons[title]
        if btn.waitForExistence(timeout: 2) { btn.tap() }
    }

    @MainActor
    func testHandoffScreenshotTour() {
        let app = XCUIApplication()
        // Seed the Graph + Search surfaces; start with a clean shelf + reading + history
        // state so the Ask home renders its first-run onboarding (Concept of the Day).
        app.launchArguments = ["-seedSearch", "-seedConcept", "-uitestFreshReading", "-uitestFreshLibrary", "-uitestFreshHistory"]
        app.launch()

        // 1 — Ask / Home (default centre tab): greeting + Concept-of-the-Day + composer.
        _ = app.staticTexts["CONCEPT OF THE DAY"].waitForExistence(timeout: 12)
        snap(app, "ask-home")

        // 2 — Settings + the Clay/Loam/Dune × light/dark theme matrix.
        if app.buttons["Settings"].waitForExistence(timeout: 5) {
            app.buttons["Settings"].tap()
            _ = app.staticTexts["GRAPH CONNECTION"].waitForExistence(timeout: 5)

            for fam in ["Clay", "Loam", "Dune"] {
                if app.buttons[fam].waitForExistence(timeout: 3) { app.buttons[fam].tap() }
                for mode in ["Light", "Dark"] {
                    tapSegment(app, mode)
                    snap(app, "settings-\(fam.lowercased())-\(mode.lowercased())")
                }
            }
            // Rest on the default (Clay / Auto) for the rest of the tour.
            if app.buttons["Clay"].exists { app.buttons["Clay"].tap() }
            tapSegment(app, "Auto")
            snap(app, "settings")
            if app.buttons["Close"].firstMatch.waitForExistence(timeout: 3) { app.buttons["Close"].firstMatch.tap() }
        }

        // 3 — Ask → cited answer (live backend).
        let chip = app.buttons["How does RAG differ from fine-tuning?"]
        if chip.waitForExistence(timeout: 8) {
            chip.tap()
            let citation = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", p.")).firstMatch
            if citation.waitForExistence(timeout: 180) { snap(app, "ask-answer") }
            if app.buttons["New chat"].waitForExistence(timeout: 3) { app.buttons["New chat"].tap() }
        }

        // 4 — Graph: seeded concept → weighted neighbours.
        if app.buttons["Graph"].waitForExistence(timeout: 5) {
            app.buttons["Graph"].tap()
            let neighbours = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "neighbors")).firstMatch
            _ = neighbours.waitForExistence(timeout: 40)
            snap(app, "graph")
        }

        // 5 — Search + combinable domain facets.
        if app.buttons["Search"].waitForExistence(timeout: 5) {
            app.buttons["Search"].tap()
            let results = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "results")).firstMatch
            if results.waitForExistence(timeout: 40) { snap(app, "search") }
            let facet = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "filter")).firstMatch
            if facet.waitForExistence(timeout: 10) {
                facet.tap()
                _ = app.buttons["Clear filters"].waitForExistence(timeout: 5)
                snap(app, "search-facets")
            }
        }

        // 6 — Library (Books) → book detail → reader → saved.
        if app.buttons["Library"].waitForExistence(timeout: 5) {
            app.buttons["Library"].tap()
            let aiBook = app.staticTexts["AI Engineering"]
            if aiBook.waitForExistence(timeout: 30) {
                snap(app, "library")
                aiBook.tap()
                if app.buttons["Read this book"].waitForExistence(timeout: 8) {
                    snap(app, "book-detail")
                    app.buttons["Read this book"].tap()
                    let save = app.buttons["Save passage"].firstMatch
                    if save.waitForExistence(timeout: 30) {
                        snap(app, "reader")
                        // Related-concepts associative sheet.
                        let related = app.buttons["Related concepts"].firstMatch
                        if related.waitForExistence(timeout: 5) {
                            related.tap()
                            if app.navigationBars["Related concepts"].waitForExistence(timeout: 10) {
                                snap(app, "related-concepts")
                            }
                            app.swipeDown()   // dismiss the sheet, back to reader
                        }
                        if save.waitForExistence(timeout: 5) {
                            save.tap()
                            if app.buttons["Saved to Library"].firstMatch.waitForExistence(timeout: 5) {
                                snap(app, "reader-saved")
                            }
                        }
                        // Close reader + detail back to Library.
                        let close = app.buttons["Close"]
                        if close.firstMatch.waitForExistence(timeout: 3) { close.firstMatch.tap() }
                        if close.firstMatch.waitForExistence(timeout: 3) { close.firstMatch.tap() }
                    }
                }
                // Saved segment (the passage we just clipped).
                if app.buttons["Saved"].waitForExistence(timeout: 5) {
                    app.buttons["Saved"].tap()
                    _ = app.staticTexts["PASSAGES"].waitForExistence(timeout: 6)
                    snap(app, "library-saved")
                }
            }
        }

        // 7 — History.
        if app.buttons["History"].waitForExistence(timeout: 5) {
            app.buttons["History"].tap()
            snap(app, "history")
        }
    }

    /// Mode showcase for the public ascent-kg README: scope pill, quote-only
    /// verbatim, agent depth with live step ledger. Guarded like the main
    /// tour — runs against a live backend (:4000), captures what it can reach.
    @MainActor
    func testModeShowcaseTour() {
        let app = XCUIApplication()
        app.launchArguments = ["-seedSearch", "-seedConcept"]
        app.launch()

        let composer = app.textFields["Ask the knowledge graph"]

        // 1 — scope pill: open menu, snap, pick a book, snap active state, reset.
        let scopePill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Scope:")).firstMatch
        if scopePill.waitForExistence(timeout: 8) {
            scopePill.tap()
            snap(app, "composer-scope-menu")
            let book = app.buttons["AI Engineering"]
            if book.waitForExistence(timeout: 3) { book.tap(); snap(app, "composer-scope-active") }
            if scopePill.exists { scopePill.tap() }
            let all = app.buttons["All books"]
            if all.waitForExistence(timeout: 3) { all.tap() }
        }

        // 2 — quote-only verbatim answer.
        let quotePill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Quote-only mode")).firstMatch
        if quotePill.waitForExistence(timeout: 5), composer.waitForExistence(timeout: 5) {
            quotePill.tap()
            composer.tap(); composer.typeText("What is chain-of-verification?")
            if app.buttons["Send"].waitForExistence(timeout: 3) { app.buttons["Send"].tap() }
            let cite = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", p.")).firstMatch
            if cite.waitForExistence(timeout: 180) { snap(app, "ask-quote-only") }
            if app.buttons["New chat"].waitForExistence(timeout: 3) { app.buttons["New chat"].tap() }
            if quotePill.exists { quotePill.tap() }
        }

        // 3 — agent depth: live step ledger mid-run, then the final cited answer.
        let depthPill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Depth:")).firstMatch
        if depthPill.waitForExistence(timeout: 5), composer.waitForExistence(timeout: 5) {
            depthPill.tap()   // fast → agent
            composer.tap(); composer.typeText("Compare CRAG and self-RAG")
            if app.buttons["Send"].waitForExistence(timeout: 3) { app.buttons["Send"].tap() }
            sleep(10)                       // agent_start + first ledger steps land
            snap(app, "ask-agent-ledger")   // mid-run ledger, whatever is on screen
            let cite = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", p.")).firstMatch
            if cite.waitForExistence(timeout: 300) { snap(app, "ask-agent-answer") }
        }
    }

    /// Agent-mode demo drive for the README GIF — plain launch (lived-in
    /// home), depth toggled to agent, a comparison question the corpus
    /// answers well. Run while `simctl io recordVideo` captures the window.
    @MainActor
    func testDemoAgentForGif() {
        let app = XCUIApplication()
        app.launch()
        let composer = app.textFields["Ask the knowledge graph"]
        let depthPill = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Depth:")).firstMatch
        if depthPill.waitForExistence(timeout: 8), composer.waitForExistence(timeout: 5) {
            depthPill.tap()   // fast → agent
            // Simple definitional UX question, phrased to miss warm backend
            // caches so the live ledger is actually visible in the recording.
            composer.tap(); composer.typeText("What is the von Restorff effect?")
            if app.buttons["Send"].waitForExistence(timeout: 3) { app.buttons["Send"].tap() }
            // Agent answers don't expose the fast path's "…, p.N" citation
            // label (agent cites carry only a chunkId — see SourceCards) —
            // wait for the Save action that appears under every done answer.
            let save = app.buttons["Save"].firstMatch
            if save.waitForExistence(timeout: 480) {
                sleep(2)
                snap(app, "ask-agent-answer")
            }
            sleep(4)   // linger on the finished answer for the GIF tail
        }
    }

    /// Minimal ask→answer drive for the README demo GIF — run while
    /// `simctl io recordVideo` captures the simulator window.
    @MainActor
    func testDemoAskForGif() {
        let app = XCUIApplication()
        app.launchArguments = ["-seedSearch", "-seedConcept"]
        app.launch()
        let composer = app.textFields["Ask the knowledge graph"]
        if composer.waitForExistence(timeout: 10) {
            composer.tap(); composer.typeText("How does RAG differ from fine-tuning?")
            if app.buttons["Send"].waitForExistence(timeout: 3) { app.buttons["Send"].tap() }
            let citation = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", ", p.")).firstMatch
            if citation.waitForExistence(timeout: 180) {
                sleep(2)
                let why = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "why this answer")).firstMatch
                if why.waitForExistence(timeout: 5) {
                    why.tap(); sleep(1)
                    snap(app, "answer-details")
                }
                // Scroll back to the top of the answer (question bubble + opening
                // paragraphs) — the auto-scroll rests at the hedged tail otherwise.
                app.swipeDown(); app.swipeDown(); app.swipeDown()
                sleep(1)
                snap(app, "ask-answer")     // strong corpus question, cited answer in frame
            }
            sleep(3)   // linger on the finished answer for the GIF tail
        }
    }
}
