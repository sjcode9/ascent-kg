import Foundation

/// Owns the conversation thread and drives the SSE stream. Fast answers stream
/// tokens with a truthful phase (retrieve → synthesize → verify); agent answers
/// build a live step ledger (plan → think/retrieve/observe/grade → rescue →
/// synthesize → done) with client-measured timings. Failures → named errors.
@Observable
@MainActor
final class ChatModel {
    var messages: [Message] = []
    private(set) var threadId = UUID()
    private var streamTask: Task<Void, Never>?

    func ask(_ text: String, depth: AskDepth, bookSlug: String?, extractive: Bool = false) {
        // F5 — capture the PRIOR turns before appending the new question; the
        // backend's conversationalRewrite gets history + query separately.
        let history = Self.history(from: messages)
        messages.append(Message(role: .user, text: text, status: .done))
        runStream(query: text, depth: depth, bookSlug: bookSlug, history: history, extractive: extractive)
    }

    func retry(depth: AskDepth, bookSlug: String?) {
        guard let lastUser = messages.last(where: { $0.role == .user })?.text else { return }
        if messages.last?.role == .assistant { messages.removeLast() }
        // Exclude the trailing user turn — it is being re-sent as the query.
        let prior = messages.last?.role == .user ? Array(messages.dropLast()) : messages
        runStream(query: lastUser, depth: depth, bookSlug: bookSlug, history: Self.history(from: prior))
    }

    /// Bounded {role, content} pairs for the backend rewrite — completed,
    /// non-empty turns only, last 6 (route schema cap), content ≤1000 chars.
    /// (MainActor like Message itself — its Equatable conformance is isolated
    /// under the project's default-MainActor mode; tests run @MainActor.)
    static func history(from messages: [Message]) -> [[String: String]] {
        messages
            .filter { $0.status == .done && !$0.text.isEmpty }
            .suffix(6)
            .map { ["role": $0.role == .user ? "user" : "assistant",
                    "content": String($0.text.prefix(1000))] }
    }

    func reset() { streamTask?.cancel(); messages = []; threadId = UUID() }

    /// Reopen a saved thread as the LIVE editable conversation. Keeps the saved
    /// `threadId`, so a continued question re-persists THIS history entry instead of
    /// forking a new one. Historical turns rebuild from text + a display citation.
    func resume(_ thread: SavedThread) {
        streamTask?.cancel()
        threadId = thread.id
        messages = thread.turns.map { t in
            let cites: [Cite] = t.role == "assistant" ? Cite.fromSaved(label: t.citation, chunkId: t.citeChunkId) : []
            return Message(role: t.role == "user" ? .user : .assistant, text: t.text, citations: cites, status: .done)
        }
    }

    private func runStream(query text: String, depth: AskDepth, bookSlug: String?,
                           history: [[String: String]] = [], extractive: Bool = false) {
        var assistant = Message(role: .assistant, text: "", status: .streaming)
        if depth == .fast { assistant.phase = .retrieve }
        messages.append(assistant)
        let id = assistant.id
        let start = Date()
        func elapsed() -> Int { Int(Date().timeIntervalSince(start) * 1000) }

        streamTask?.cancel()
        streamTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await event in KGClient.shared.stream(query: text, depth: depth, bookSlug: bookSlug,
                                                              history: history, threadId: self.threadId.uuidString,
                                                              extractive: extractive) {
                    switch event {
                    case .token(let t):
                        self.update(id) { if $0.phase == .retrieve { $0.phase = .synthesize }; $0.text += t }
                    case .answer(let a, let cites):
                        self.update(id) { $0.text = a; if !cites.isEmpty { $0.citations = cites } }
                    case .cite(let c):
                        self.update(id) { if !$0.citations.contains(c) { $0.citations.append(c) } }
                    case .done(let cites, _):
                        self.update(id) { if !cites.isEmpty { $0.citations = cites }; $0.phase = nil; $0.status = .done }
                    case .verifying:
                        self.update(id) { if $0.phase != nil { $0.phase = .verify } }
                    case .intent, .retrievalDone:
                        break  // fast stays in .retrieve until the first token
                    case .plan(let r):
                        self.addStep(id, AgentStep(kind: .plan, label: "Plan",
                            detail: r.isEmpty ? nil : String(r.prefix(120)), elapsedMs: elapsed()))
                    case .agentStart:
                        break
                    case .think(let it):
                        self.addStep(id, AgentStep(kind: .think, label: it.map { "Think · step \($0)" } ?? "Think", elapsedMs: elapsed()))
                    case .toolCall(let tool, let thought):
                        self.addStep(id, AgentStep(kind: .retrieve, label: "Retrieve",
                            detail: (thought ?? tool).map { String($0.prefix(120)) }, elapsedMs: elapsed()))
                    case .observation(let detail):
                        self.addStep(id, AgentStep(kind: .observe, label: "Observe",
                            detail: detail.isEmpty ? nil : detail, elapsedMs: elapsed()))
                    case .reflexion(let strategy):
                        self.addStep(id, AgentStep(kind: .rescue, label: "Re-retrieve",
                            detail: strategy.map { String($0.prefix(120)) }, elapsedMs: elapsed()))
                    case .reflexionResult(let improved):
                        self.update(id) { if let i = $0.steps.lastIndex(where: { $0.kind == .rescue }) { $0.steps[i].ok = improved } }
                    case .reflection(let useful, let note):
                        self.addStep(id, AgentStep(kind: .grade, label: "Grade",
                            detail: note.map { String($0.prefix(120)) }, elapsedMs: elapsed(), ok: useful))
                    case .agentDone(let iters, _):
                        self.addStep(id, AgentStep(kind: .done, label: iters.map { "Done · \($0) steps" } ?? "Done", elapsedMs: elapsed()))
                        self.update(id) { $0.status = .done }
                    case .refused(let m):
                        self.update(id) { $0.text = m; $0.phase = nil; $0.status = .done }
                    case .failure(_, let d):
                        self.update(id) { $0.text = d ?? "The agent stopped before finishing."; $0.status = .error; $0.errorTitle = "Couldn't complete" }
                    case .streamError(_, let m):
                        self.update(id) { $0.text = m; $0.status = .error; $0.errorTitle = "Stream error" }
                    case .signal(let s):
                        self.update(id) { $0.signals.append(s) }
                    case .other:
                        break
                    }
                }
                self.update(id) { if $0.status == .streaming { $0.status = .done }; $0.phase = nil }
            } catch {
                let api = error as? ApiError
                self.update(id) {
                    $0.status = .error
                    $0.phase = nil
                    $0.errorTitle = Self.namedError(api)
                    if $0.text.isEmpty { $0.text = Self.errorBody(api) }
                }
            }
        }
    }

    private func addStep(_ id: UUID, _ step: AgentStep) { update(id) { $0.steps.append(step) } }

    private func update(_ id: UUID, _ mutate: (inout Message) -> Void) {
        guard let i = messages.firstIndex(where: { $0.id == id }) else { return }
        mutate(&messages[i])
    }

    // ── Named errors (no raw stacks in the UI) ────────────────────────────────
    nonisolated private static func namedError(_ api: ApiError?) -> String {
        if api?.status == 401 { return "Access key needed" }
        if let c = api?.code, c.contains("rag") || c.contains("agent") { return "The graph couldn't answer" }
        return "Can't reach the graph"
    }

    nonisolated private static func errorBody(_ api: ApiError?) -> String {
        if api?.status == 401 {
            return "Add your access key under the menu → Graph connection, then retry."
        }
        return "Is the backend running on :4000 (simulator), or is your backend URL reachable on this device?"
    }
}
