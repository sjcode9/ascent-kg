import Foundation

/// One transparency signal distilled from a fast-path SSE frame — the raw
/// material of the F3 "why this answer" drawer.
///
/// INVARIANTS:
/// 1. Signals are ADDITIVE: they are tapped alongside the primary KGEvent
///    mapping (a second yield in streamSSE), never replacing it — the agent
///    ledger + fast-pill code paths receive exactly the events they always did.
/// 2. Honest data: a signal exists only when its source field arrived in the
///    frame; absent fields produce no signal, never a placeholder.
nonisolated struct AnswerSignal: Identifiable, Equatable, Sendable {
    let id = UUID()
    let kind: Kind
    let detail: String

    enum Kind: String, Sendable {
        case intent, query, scope, community, retrieval, evidence, grounding,
             faithfulness, verification, rescue, memory, recipe, mode, model

        /// Display label for the drawer's left column.
        var label: String {
            switch self {
            case .intent:       "read as"
            case .query:        "query"
            case .scope:        "scope"
            case .community:    "community"
            case .retrieval:    "retrieved"
            case .evidence:     "evidence"
            case .grounding:    "grounding"
            case .faithfulness: "faithful"
            case .verification: "verify"
            case .rescue:       "rescue"
            case .memory:       "memory"
            case .recipe:       "recipe"
            case .mode:         "mode"
            case .model:        "model"
            }
        }
    }

    /// Distill a raw SSE frame into 0+ drawer signals. Curated, not exhaustive —
    /// progressive disclosure wants "enough insight to feel confident", not a
    /// firehose (Building Apps w/ AI Agents p.89). Field names are locked to the
    /// live backend shapes (captured 2026-07-06); `token`/`cite` and the agent
    /// loop deliberately produce nothing here.
    static func signals(fromFrame obj: [String: Any]) -> [AnswerSignal] {
        guard let type = obj["type"] as? String else { return [] }
        var out: [AnswerSignal] = []
        func add(_ kind: Kind, _ detail: String?) {
            if let d = detail, !d.isEmpty { out.append(AnswerSignal(kind: kind, detail: d)) }
        }
        switch type {
        case "intent":
            if let i = obj["intent"] as? String {
                let conf = (obj["confidence"] as? Double).map { " · \(Int($0 * 100))%" } ?? ""
                add(.intent, i + conf)
            }
        case "selfQuery":
            if let f = obj["filters"] as? [String: Any], let slug = f["bookSlug"] as? String {
                let conf = (obj["confidence"] as? Double).map { " · \(Int($0 * 100))%" } ?? ""
                add(.scope, "auto-scoped to \(slug)\(conf)")
            }
        case "scopeDropped":
            if let slug = obj["bookSlug"] as? String {
                add(.scope, "widened — dropped \(slug) (low confidence)")
            }
        case "rewritten":
            // history-rewrite: the follow-up was made standalone (F5 synergy).
            if let r = obj["rewritten"] as? String {
                add(.query, "→ “\(String(r.prefix(90)))”")
            }
        case "canonicalized":
            if let subs = obj["substitutions"] as? [[String: Any]], !subs.isEmpty,
               let text = obj["text"] as? String {
                add(.query, "→ “\(String(text.prefix(90)))”")
            }
        case "communitySummary":
            if let t = obj["title"] as? String {
                let touches = (obj["touches"] as? Int).map { " · \($0) touches" } ?? ""
                add(.community, t + touches)
            }
        case "retrieved":
            if let chunks = obj["chunks"] as? [[String: Any]] {
                let ctx = (obj["contextTokens"] as? Int).map { " · \($0) context tokens" } ?? ""
                add(.retrieval, "\(chunks.count) chunks\(ctx)")
            }
        case "cragGrading":
            if let v = obj["verdict"] as? String { add(.evidence, "\(v) (CRAG)") }
        case "reflexionGraded":
            if let a = obj["verdictAfter"] as? String ?? obj["verdict"] as? String {
                add(.rescue, "re-retrieved → \(a)")
            }
        case "validation":
            if let g = obj["groundedness"] as? String {
                let ok = (obj["ok"] as? Bool ?? true) ? "cites valid" : "cite mismatch"
                add(.grounding, "\(g) · \(ok)")
            }
        case "faithfulness":
            let verdict = obj["rawVerdict"] as? String
                ?? (obj["faithful"] as? Bool).map { $0 ? "faithful" : "unfaithful" }
            add(.faithfulness, verdict)
        case "verification":
            if obj["skipped"] as? Bool == true {
                add(.verification, "CoVe skipped — \(obj["reason"] as? String ?? "not needed")")
            } else {
                add(.verification, "CoVe ran")
            }
        case "memoryRecalled":
            if let entries = obj["entries"] as? [[String: Any]], !entries.isEmpty {
                add(.memory, "\(entries.count) lesson\(entries.count == 1 ? "" : "s") recalled")
            }
        case "recipeApplied":
            let trig = (obj["trigger"] as? String).map { " · \(String($0.prefix(80)))" } ?? ""
            add(.recipe, "applied\(trig)")
        case "extractive":
            if let n = obj["emitted"] as? Int { add(.mode, "quote-only · \(n) verbatim spans") }
        case "done":
            if let m = obj["modelUsed"] as? String {
                let secs = (obj["durationMs"] as? Int).map { String(format: " · %.1fs", Double($0) / 1000) } ?? ""
                add(.model, m + secs)
            }
        default:
            break
        }
        return out
    }
}
