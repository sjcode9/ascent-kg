import Foundation

/// One probe, two callers: the first-launch gate and Settings' Test
/// connection. Writes the credentials, fires a minimal authenticated search,
/// and reports round-trip latency. Key-clearing policy stays with the gate —
/// the probe only reports.
@MainActor enum ConnectionProbe {
    static func run(base: String, key: String) async -> Result<Int, Error> {
        KGStore.set("api.base", base.trimmingCharacters(in: .whitespaces))
        KGStore.set("api.key", key.trimmingCharacters(in: .whitespaces))
        let started = Date()
        do {
            _ = try await LiveKG().search(query: "connection probe", bookSlug: nil, topK: 1)
            return .success(Int(Date().timeIntervalSince(started) * 1000))
        } catch {
            return .failure(error)
        }
    }
}
