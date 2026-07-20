/// The answer-source seam. Every answer-producing surface talks to this
/// protocol; LiveKG is the sole implementation (Demo Mode was removed
/// 2026-07-19 — the app is access-key-gated from first launch).
@MainActor protocol AnswerSource {
    var displayName: String { get }
    func stream(query: String, depth: AskDepth, bookSlug: String?, extractive: Bool) -> AsyncThrowingStream<KGEvent, Error>
    func search(query: String, bookSlug: String?, topK: Int) async throws -> [SearchHit]
    func neighbors(conceptId: Int, limit: Int) async throws -> NeighborsResponse
}
