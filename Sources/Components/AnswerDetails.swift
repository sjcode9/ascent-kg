import SwiftUI

// ════════════════════════════════════════════════════════════════════════════
// ANSWER DETAILS — the F3 "why this answer" transparency drawer.
//
// A SIBLING of the agent step-ledger, never a replacement: the ledger
// (Message.steps / FastPhase + their HomeView rendering) is a no-touch surface.
// This drawer renders the fast-path pipeline signals the app previously
// dropped, collapsed by default to one honest summary line — progressive
// disclosure: "enough insight to feel confident", not a firehose
// (Building Applications with AI Agents p.85/89; confidence disclosure p.327).
//
// HONEST DATA: rows exist only for signals that actually arrived. No signals →
// the parent renders nothing (resumed threads, agent-only streams).
// Content layer: flat text rows, no glass (design-handoff ios.md §1).
// ════════════════════════════════════════════════════════════════════════════

struct AnswerDetails: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let signals: [AnswerSignal]
    @State private var expanded = false

    /// One-line confidence summary from the most trust-relevant signals.
    private var summary: String {
        var bits: [String] = []
        if let g = signals.last(where: { $0.kind == .grounding }) {
            bits.append("grounded \(g.detail.components(separatedBy: " ·").first ?? g.detail)")
        }
        if let f = signals.last(where: { $0.kind == .faithfulness }) { bits.append(f.detail) }
        if let s = signals.last(where: { $0.kind == .scope }) {
            bits.append(s.detail.hasPrefix("auto-scoped") ? "scoped" : "widened")
        }
        if bits.isEmpty { bits.append("\(signals.count) signal\(signals.count == 1 ? "" : "s")") }
        return bits.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                if reduceMotion {
                    expanded.toggle()
                } else {
                    withAnimation(.easeOut(duration: 0.15)) { expanded.toggle() }
                }
                Track.event("answer_details_toggled",
                            ["expanded": expanded ? "1" : "0", "signals": "\(signals.count)"])
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .accessibilityHidden(true)
                    Text("why this answer").font(.kgMonoTiny)
                    Text("· \(summary)").font(.kgMonoTiny).lineLimit(1)
                }
                .foregroundStyle(p.inkMuted)
                .frame(minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(signals) { s in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            Text(s.kind.label.uppercased())
                                .font(.kgMonoTiny).tracking(0.8)
                                .foregroundStyle(p.inkMuted)
                                .frame(width: 92, alignment: .leading)
                            Text(s.detail)
                                .font(.kgMonoTiny).foregroundStyle(p.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.leading, 15)
                .padding(.bottom, 4)
                .accessibilityIdentifier("answerSignals")
            }
        }
    }
}
