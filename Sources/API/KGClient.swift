import Foundation

nonisolated struct ApiError: Error, Sendable {
    var code: String
    var message: String
    var status: Int?
}

/// A `(Book, p.N)` citation, mirrored from the backend's cite/done frames.
nonisolated struct Cite: Identifiable, Equatable, Sendable {
    let n: Int?
    let book: String?
    let bookTitle: String?
    let page: Int?
    let pageStart: Int?
    let auditStatus: String?
    let chunkId: Int?
    let snippet: String?
    // Chapter/section provenance from done.cites[] (the streaming cite frame
    // doesn't carry it). Defaulted so pre-heading call sites stay source-compatible.
    var heading: String? = nil

    var id: String { "\(chunkId ?? n ?? 0)-\(page ?? pageStart ?? 0)" }
    var pageNumber: Int? { page ?? pageStart }
    var label: String {
        let title = bookTitle ?? book ?? "Source"
        if let p = pageNumber { return "\(title), p.\(p)" }
        return title
    }

    /// Rebuild a display citation from a persisted "Title, p.N" label + chunkId, so a
    /// resumed thread's historical answer keeps its source chip — tappable when the
    /// chunkId was captured (older turns decode chunkId=nil → chip shows, tap is inert).
    nonisolated static func fromSaved(label: String?, chunkId: Int?) -> [Cite] {
        guard let label, !label.isEmpty else { return [] }
        let parts = label.components(separatedBy: ", p.")
        let page = parts.count == 2 ? Int(parts[1]) : nil
        return [Cite(n: nil, book: nil, bookTitle: parts.first ?? label, page: page,
                     pageStart: nil, auditStatus: nil, chunkId: chunkId, snippet: nil)]
    }
}

/// Typed SSE events. Covers the fast answer + the agent loop + the truthful
/// progress signals both paths emit; everything else → `.other`.
nonisolated enum KGEvent: Sendable {
    case token(String)
    case cite(Cite)
    case done(cites: [Cite], durationMs: Int?)
    case answer(text: String, citations: [Cite])   // agent loop final
    case refused(message: String)
    case streamError(code: String, message: String)
    case failure(code: String?, description: String?)
    // fast-path phase signals (real rag events)
    case intent
    case retrievalDone
    case verifying
    // agent loop
    case plan(String)
    case agentStart(maxIterations: Int?)
    case think(iteration: Int?)
    case toolCall(tool: String?, thought: String?)
    case observation(detail: String)
    case reflexion(strategy: String?)
    case reflexionResult(improved: Bool)
    case reflection(useful: Bool?, note: String?)
    case agentDone(iterations: Int?, durationMs: Int?)
    // F3 transparency signal — yielded as an ADDITIVE second event per frame
    // (see streamSSE); existing cases and their mappings are untouched.
    case signal(AnswerSignal)
    case other(type: String)
}

enum AskDepth: String, Sendable { case fast, agent }

/// GET /api/v1/chunks/{id} → the source text behind a citation.
nonisolated struct ChunkText: Codable, Sendable {
    var text: String?
    var heading: String?
    var pageStart: Int?
    var bookSlug: String?
}
nonisolated struct ChunkResponse: Codable, Sendable { var chunk: ChunkText }

/// Thin client over the KG backend. Simulator/DEBUG → http://127.0.0.1:4000;
/// device Release → your backend URL + x-kgm-key. Both overridable via
/// stored prefs ("api.base" / "api.key").
final class KGClient {
    static let shared = KGClient()

    var baseURL: String {
        if let pinned = KGStore.get("api.base"), !pinned.isEmpty { return pinned }
        #if targetEnvironment(simulator)
        return "http://127.0.0.1:4000"
        #elseif DEBUG
        return "http://127.0.0.1:4000"
        #else
        return "https://kg-backend.example.com"
        #endif
    }

    private var apiKey: String { KGStore.get("api.key") ?? "" }

    private func request(path: String, method: String = "POST", body: [String: Any]?) throws -> URLRequest {
        guard let url = URL(string: baseURL + path) else {
            throw ApiError(code: "bad_url", message: "Invalid base URL", status: nil)
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 120
        if !apiKey.isEmpty { req.setValue(apiKey, forHTTPHeaderField: "x-kgm-key") }
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        return req
    }

    /// F5 — `history` carries the prior thread turns (both routes accept
    /// {role, content} ≤6 items) so follow-ups keep their context; `threadId`
    /// keys the backend's per-conversation memory (rag route only — the agent
    /// route's schema has no threadId field).
    func stream(query: String, depth: AskDepth, bookSlug: String?,
                history: [[String: String]] = [], threadId: String? = nil,
                extractive: Bool = false) -> AsyncThrowingStream<KGEvent, Error> {
        var body: [String: Any] = ["query": String(query.prefix(500)), "history": history]
        let path: String
        if depth == .agent {
            body["reflection"] = true
            path = "/api/v1/agent"
        } else {
            if let bookSlug, !bookSlug.isEmpty { body["bookSlug"] = bookSlug }
            if let threadId, !threadId.isEmpty { body["threadId"] = threadId }
            // F4 quote-only — verbatim source spans, no LLM synthesis (/rag only;
            // the composer enforces quotes⇄agent mutual exclusion visibly).
            if extractive { body["extractive"] = true }
            path = "/api/v1/rag"
        }
        return streamSSE(path: path, body: body, errorCode: depth == .agent ? "agent_failed" : "rag_failed")
    }

    /// Fetch the source text behind a citation (for the reading view).
    func chunkText(id: Int) async throws -> ChunkText {
        let req = try request(path: "/api/v1/chunks/\(id)", method: "GET", body: nil)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode
            throw ApiError(code: "chunk_failed", message: "HTTP \(status ?? 0)", status: status)
        }
        return try JSONDecoder().decode(ChunkResponse.self, from: data).chunk
    }

    /// All corpus books (from /healthz — slug/title/domain/chunkCount).
    func books() async throws -> [Book] {
        let req = try request(path: "/healthz", method: "GET", body: nil)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode
            throw ApiError(code: "books_failed", message: "HTTP \(status ?? 0)", status: status)
        }
        return try JSONDecoder().decode(HealthBooks.self, from: data).books
    }

    /// Persist a kept Q+A as a lesson the graph can recall later (ADR-069).
    /// Best-effort: the caller fires its event regardless; a failure is non-fatal.
    func saveLesson(threadId: String, question: String, answer: String, citations: [Cite], mode: String) async throws {
        let cites: [[String: Any]] = citations.prefix(20).map { c in
            var d: [String: Any] = [:]
            if let b = c.bookTitle ?? c.book { d["book"] = String(b.prefix(200)) }
            if let pg = c.pageNumber, pg >= 0 { d["page"] = pg }
            if let q = c.snippet, !q.isEmpty { d["quote"] = String(q.prefix(1000)) }
            return d
        }
        let body: [String: Any] = [
            "threadId": String(threadId.prefix(64)), "question": String(question.prefix(2000)),
            "answer": String(answer.prefix(2000)), "citations": cites, "mode": mode,
        ]
        let req = try request(path: "/api/v1/memory/save-lesson", body: body)
        let (_, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ApiError(code: "save_lesson_failed", message: "HTTP \(status)", status: status)
        }
    }

    /// F6 — POST /api/v1/feedback body (pure, unit-testable). Schema (live,
    /// 2026-07-06): kind answer|citation|freeform; rating ±1 REQUIRED for
    /// answer|citation; query 1..2000; answer ≤8000; chunkId required for
    /// citation; mode ≤40; meta = free object (threadId rides here).
    nonisolated static func feedbackBody(kind: String, rating: Int?, query: String,
                                         answer: String?, chunkId: Int?, mode: String?,
                                         threadId: String?) -> [String: Any] {
        var body: [String: Any] = ["kind": kind, "query": String(query.prefix(2000))]
        if let rating { body["rating"] = rating }
        if let answer, !answer.isEmpty { body["answer"] = String(answer.prefix(8000)) }
        if let chunkId { body["chunkId"] = chunkId }
        if let mode { body["mode"] = String(mode.prefix(40)) }
        if let threadId { body["meta"] = ["threadId": String(threadId.prefix(64))] }
        return body
    }

    /// F6 — close the feedback loop: RefineDock's Keep/👎 now land in the
    /// backend's feedback table (a thumbs-down can trigger a reflexion lesson
    /// server-side). Best-effort from callers; throws on non-2xx.
    func sendFeedback(kind: String, rating: Int?, query: String, answer: String? = nil,
                      chunkId: Int? = nil, mode: String? = nil, threadId: String? = nil) async throws {
        let body = Self.feedbackBody(kind: kind, rating: rating, query: query,
                                     answer: answer, chunkId: chunkId, mode: mode, threadId: threadId)
        let req = try request(path: "/api/v1/feedback", body: body)
        let (_, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ApiError(code: "feedback_failed", message: "HTTP \(status)", status: status)
        }
    }

    /// A page of a book's sequential chunk text (in-app reader).
    func bookChunks(slug: String, from: Int = 0, limit: Int = 25) async throws -> [BookChunk] {
        let req = try request(path: "/api/v1/books/\(slug)/chunks?from=\(from)&limit=\(limit)", method: "GET", body: nil)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode
            throw ApiError(code: "book_chunks_failed", message: "HTTP \(status ?? 0)", status: status)
        }
        return try JSONDecoder().decode(BookChunksResponse.self, from: data).chunks
    }

    /// A book's table of contents (chapter headings + jump indices) for the reader.
    func toc(slug: String) async throws -> [TocChapter] {
        let req = try request(path: "/api/v1/books/\(slug)/toc", method: "GET", body: nil)
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            throw ApiError(code: "toc_failed", message: "HTTP \(status)", status: status)
        }
        return try JSONDecoder().decode(BookTocResponse.self, from: data).chapters
    }

    /// Concept search (graph explorer).
    func relatedConcepts(query: String, limit: Int = 12) async throws -> [RelatedConcept] {
        let q = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        let resp: RelatedResponse = try await getJSON("/api/v1/concepts/related?q=\(q)&limit=\(limit)", code: "related_failed")
        return resp.items
    }

    /// F7 — concept-graph typo corrections for a query that dead-ended.
    func typoSuggestions(q: String, limit: Int = 3) async throws -> TypoSuggestions {
        let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
        return try await getJSON("/api/v1/typo-suggestions?q=\(enc)&limit=\(limit)", code: "typo_failed")
    }

    /// A concept's weighted neighbors (graph traversal).
    func neighbors(conceptId: Int, limit: Int = 12) async throws -> NeighborsResponse {
        try await getJSON("/api/v1/concepts/\(conceptId)/neighbors?limit=\(limit)", code: "neighbors_failed")
    }

    /// F8 — a concept's identity card (audited evidence + top passage), one call.
    func datatip(conceptId: Int) async throws -> ConceptDatatip {
        try await getJSON("/api/v1/concepts/\(conceptId)/datatip", code: "datatip_failed")
    }

    /// F9 — browse saved lessons + distilled recipes (read side of ADR-069/074).
    func lessons(limit: Int = 50) async throws -> [Lesson] {
        let resp: LessonsResponse = try await getJSON(
            "/api/v1/memory/lessons?kinds=reflective,procedural&limit=\(limit)", code: "lessons_failed")
        return resp.lessons
    }

    /// Full-text corpus search (POST /api/v1/search). Optional hard book scope.
    func search(query: String, bookSlug: String?, topK: Int = 20) async throws -> [SearchHit] {
        var body: [String: Any] = ["query": String(query.prefix(500)), "topK": topK]
        if let bookSlug, !bookSlug.isEmpty { body["bookSlug"] = bookSlug }
        let req = try request(path: "/api/v1/search", body: body)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode
            throw ApiError(code: "search_failed", message: "HTTP \(status ?? 0)", status: status)
        }
        return try JSONDecoder().decode(SearchResponse.self, from: data).results
    }

    private func getJSON<T: Decodable>(_ path: String, code: String) async throws -> T {
        let req = try request(path: path, method: "GET", body: nil)
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode
            throw ApiError(code: code, message: "HTTP \(status ?? 0)", status: status)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func streamSSE(path: String, body: [String: Any], errorCode: String) -> AsyncThrowingStream<KGEvent, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let req = try request(path: path, body: body)
                    let (bytes, response) = try await URLSession.shared.bytes(for: req)
                    guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                        let status = (response as? HTTPURLResponse)?.statusCode
                        throw ApiError(code: errorCode, message: "HTTP \(status ?? 0)", status: status)
                    }
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data: ") else { continue }
                        let payload = String(line.dropFirst(6))
                        if let event = Self.parseEvent(payload) { continuation.yield(event) }
                        // F3 transparency tap — a SECOND yield per frame so the
                        // pill/ledger keep receiving exactly the events they always
                        // did; only the new .signal handler consumes these.
                        for sig in Self.parseSignals(payload) { continuation.yield(.signal(sig)) }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// F3 — distill a frame into transparency signals (pure → unit-testable).
    nonisolated static func parseSignals(_ json: String) -> [AnswerSignal] {
        guard let data = json.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [] }
        return AnswerSignal.signals(fromFrame: obj)
    }

    // ── event mapping (pure → unit-testable) ──────────────────────────────────
    nonisolated static func parseEvent(_ json: String) -> KGEvent? {
        guard let data = json.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let type = obj["type"] as? String else { return nil }
        switch type {
        case "token":   return .token(obj["text"] as? String ?? "")
        case "cite":    return .cite(cite(from: obj))
        case "done":
            return .done(cites: (obj["cites"] as? [[String: Any]] ?? []).map(cite(from:)),
                         durationMs: intValue(obj["durationMs"]))
        case "answer":
            return .answer(text: obj["text"] as? String ?? "",
                           citations: (obj["citations"] as? [[String: Any]] ?? []).map(cite(from:)))
        case "refused": return .refused(message: obj["message"] as? String ?? obj["reason"] as? String ?? "refused")
        case "error":   return .streamError(code: obj["code"] as? String ?? "stream_error",
                                            message: obj["message"] as? String ?? "stream error")
        case "failure": return .failure(code: obj["code"] as? String, description: obj["description"] as? String)
        // fast-path phases (real rag events)
        case "intent":  return .intent
        case "retrieved": return .retrievalDone
        case "verification", "faithfulness", "validation": return .verifying
        // agent loop
        case "plan":        return .plan(obj["reason"] as? String ?? obj["plan"] as? String ?? "")
        case "agent_start": return .agentStart(maxIterations: intValue(obj["maxIterations"]))
        case "think":       return .think(iteration: intValue(obj["iteration"]))
        case "tool_call":   return .toolCall(tool: obj["tool"] as? String, thought: obj["thought"] as? String)
        case "observation":
            let raw = obj["observation"] ?? obj["detail"]
            let detail: String
            if let s = raw as? String { detail = s }
            else if let raw, let d = try? JSONSerialization.data(withJSONObject: raw),
                    let s = String(data: d, encoding: .utf8) { detail = s }
            else { detail = "" }
            return .observation(detail: String(detail.prefix(160)))
        case "reflexion":        return .reflexion(strategy: obj["strategy"] as? String ?? obj["action"] as? String)
        case "reflexion_result": return .reflexionResult(improved: obj["improved"] as? Bool ?? false)
        case "reflection":       return .reflection(useful: obj["useful"] as? Bool, note: obj["note"] as? String)
        case "agent_done":       return .agentDone(iterations: intValue(obj["iterations"]), durationMs: intValue(obj["durationMs"]))
        default:        return .other(type: type)
        }
    }

    nonisolated private static func cite(from obj: [String: Any]) -> Cite {
        Cite(n: intValue(obj["n"]),
             book: obj["book"] as? String ?? obj["bookSlug"] as? String,
             bookTitle: obj["bookTitle"] as? String ?? obj["book"] as? String,
             page: intValue(obj["page"]),
             pageStart: intValue(obj["pageStart"]),
             auditStatus: obj["auditStatus"] as? String,
             chunkId: intValue(obj["chunkId"] ?? obj["id"]),
             snippet: obj["quote"] as? String ?? obj["snippet"] as? String,
             heading: obj["heading"] as? String)
    }

    nonisolated private static func intValue(_ any: Any?) -> Int? {
        if let i = any as? Int { return i }
        if let d = any as? Double { return Int(d) }
        if let s = any as? String { return Int(s) }
        return nil
    }
}
