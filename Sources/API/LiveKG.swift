/// AnswerSource backed by the private KG backend via the existing KGClient.
/// Thread history/threadId are UI-plan concerns; the seam passes defaults.
@MainActor final class LiveKG: AnswerSource {
    let displayName = "Live Graph"
    private let client: KGClient

    init(client: KGClient = .shared) { self.client = client }

    func stream(query: String, depth: AskDepth, bookSlug: String?, extractive: Bool) -> AsyncThrowingStream<KGEvent, Error> {
        client.stream(query: query, depth: depth, bookSlug: bookSlug, extractive: extractive)
    }

    func search(query: String, bookSlug: String?, topK: Int) async throws -> [SearchHit] {
        try await client.search(query: query, bookSlug: bookSlug, topK: topK)
    }

    func neighbors(conceptId: Int, limit: Int) async throws -> NeighborsResponse {
        try await client.neighbors(conceptId: conceptId, limit: limit)
    }
}
