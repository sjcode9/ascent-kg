import XCTest
@testable import AscentMac

@MainActor final class SettingsProbeTests: XCTestCase {
    func test_probe_fails_fast_on_unreachable_host_and_restores_nothing_itself() async {
        // The probe intentionally writes credentials (its callers own policy),
        // so the TEST must snapshot and restore the live store — a prior
        // version leaked 127.0.0.1:1 into the running app's connection.
        let savedBase = KGStore.get("api.base") ?? ""
        let savedKey = KGStore.get("api.key") ?? ""
        defer {
            KGStore.set("api.base", savedBase)
            KGStore.set("api.key", savedKey)
        }
        let result = await ConnectionProbe.run(base: "http://127.0.0.1:1", key: "kgm_x")
        guard case .failure = result else { return XCTFail("expected failure, got \(result)") }
    }

    func test_colophon_headline_states_real_counts() {
        XCTAssertEqual(ColophonCopy.headline(answers: 0), "A quiet session.")
        XCTAssertEqual(ColophonCopy.headline(answers: 1), "One answer, every page cited.")
        XCTAssertEqual(ColophonCopy.headline(answers: 4), "4 answers, every page cited.")
    }

    func test_track_session_tally_counts_events() {
        let before = Track.sessionCounts["tally_probe"] ?? 0
        Track.event("tally_probe")
        XCTAssertEqual(Track.sessionCounts["tally_probe"], before + 1)
    }
}
