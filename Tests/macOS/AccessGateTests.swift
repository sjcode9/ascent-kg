import XCTest
@testable import AscentMac

@MainActor final class AccessGateTests: XCTestCase {
    func test_needsGate_reflects_stored_key() {
        let saved = KGStore.get("api.key") ?? ""
        KGStore.set("api.key", "")
        XCTAssertTrue(GateModel.needsGate())
        KGStore.set("api.key", "kgm_test")
        XCTAssertFalse(GateModel.needsGate())
        KGStore.set("api.key", saved)
    }

    func test_connect_fails_fast_on_unreachable_host_and_clears_key() async {
        let savedBase = KGStore.get("api.base") ?? ""
        let savedKey = KGStore.get("api.key") ?? ""
        let m = GateModel()
        m.base = "http://127.0.0.1:1"
        m.key = "kgm_x"
        await m.connect()
        guard case .failed = m.state else { return XCTFail("expected .failed, got \(m.state)") }
        XCTAssertEqual(KGStore.get("api.key") ?? "", "", "failed connect must not persist the key")
        XCTAssertEqual(m.key, "kgm_x", "typed input must be preserved for retry")
        KGStore.set("api.base", savedBase)
        KGStore.set("api.key", savedKey)
    }
}
