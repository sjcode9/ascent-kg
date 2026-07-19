import Foundation

/// One row in the live agent step ledger (depth = agent).
struct AgentStep: Identifiable, Equatable {
    enum Kind: Equatable { case plan, think, retrieve, observe, grade, rescue, synthesize, done }
    let id = UUID()
    var kind: Kind
    var label: String
    var detail: String?
    var elapsedMs: Int?
    var ok: Bool?   // grade rows: useful / not-useful
}

/// Truthful fast-path phase (derived from real rag SSE boundaries).
enum FastPhase: Equatable { case retrieve, synthesize, verify }

/// One turn in a conversation thread. Assistant messages stream their text in,
/// gain citations on completion, carry a live agent ledger (agent) or a phase
/// (fast), and surface named errors.
struct Message: Identifiable, Equatable {
    enum Role: Equatable { case user, assistant }
    enum Status: Equatable { case streaming, done, error }

    let id = UUID()
    let role: Role
    var text: String
    var citations: [Cite] = []
    var steps: [AgentStep] = []      // agent loop ledger
    var phase: FastPhase? = nil      // fast path pill
    var status: Status = .done
    var errorTitle: String? = nil
    // F3 transparency drawer — fast-path pipeline signals (additive; the agent
    // ledger fields above are a no-touch surface and keep their semantics).
    var signals: [AnswerSignal] = []
}
