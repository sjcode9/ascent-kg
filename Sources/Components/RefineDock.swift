import SwiftUI

// ════════════════════════════════════════════════════════════════════════════
// REFINE DOCK — a COMPACT ACTION BAR under the latest answer (user-chosen
// redesign). One quiet row: a "Refine ▾" menu (details-on-demand — refine is a
// secondary action) + Keep (👍) + 👎 + a Train-memory toggle. Replaces the tall
// card so the answer stays prominent (Tidwell, Designing Interfaces p.137).
//
//  Refine chips RE-RUN in place: the composer sends no history, so a refine
//  re-sends the ORIGINAL question + a modifier, or bumps depth (go deeper).
//  Train-memory + Keep persist the Q+A as a recallable lesson (ADR-069); 👎 is
//  local negative feedback. Only active states (Kept, Memory-on) take accent.
// ════════════════════════════════════════════════════════════════════════════

enum RefineKind: String { case concise, evidence, deeper }

struct RefineDock: View {
    @Environment(\.kgPalette) private var p
    @Binding var trainMemory: Bool
    var kept: Bool
    let onRefine: (RefineKind) -> Void
    let onKeep: () -> Void
    let onDownvote: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Menu {
                Button { onRefine(.concise) } label: { Label("More concise", systemImage: "text.alignleft") }
                Button { onRefine(.evidence) } label: { Label("More evidence", systemImage: "book") }
                Button { onRefine(.deeper) } label: { Label("Go deeper", systemImage: "chevron.right") }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 13, weight: .medium))
                    Text("Refine").font(.kgChip)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(p.inkSoft)
                .padding(.horizontal, 14).frame(minHeight: 40)
                .overlay(Capsule().strokeBorder(p.edgeStrong, lineWidth: 1))
            }
            .accessibilityLabel("Refine the answer")

            Spacer(minLength: 6)

            Button(action: onKeep) {
                HStack(spacing: 6) {
                    Image(systemName: kept ? "hand.thumbsup.fill" : "hand.thumbsup").font(.system(size: 14))
                    Text(kept ? "Kept" : "Keep").font(.kgChip)
                }
                .foregroundStyle(kept ? p.pass : p.inkSoft)
                .padding(.horizontal, 14).frame(minHeight: 40)
                .background(kept ? p.pass.opacity(0.12) : Color.clear, in: Capsule())
                .overlay(Capsule().strokeBorder(kept ? p.pass : p.edgeStrong, lineWidth: 1))
            }
            .accessibilityLabel(kept ? "Kept — answer saved to memory" : "Keep this answer")

            Button(action: onDownvote) {
                Image(systemName: "hand.thumbsdown").font(.system(size: 15)).foregroundStyle(p.inkMuted)
                    .frame(width: 40, height: 40)
                    .overlay(Capsule().strokeBorder(p.edgeStrong, lineWidth: 1))
            }
            .accessibilityLabel("Not helpful")

            Button {
                trainMemory.toggle()
                Track.event("train_memory_toggled", ["on": trainMemory ? "1" : "0"])
            } label: {
                Image(systemName: "brain.head.profile").font(.system(size: 14))
                    .foregroundStyle(trainMemory ? p.accent : p.inkMuted)
                    .frame(width: 40, height: 40)
                    .background(trainMemory ? p.accentSoft : Color.clear, in: Capsule())
                    .overlay(Capsule().strokeBorder(trainMemory ? p.accent.opacity(0.5) : p.edgeStrong, lineWidth: 1))
            }
            .accessibilityLabel("Train memory")
            .accessibilityValue(trainMemory ? "On" : "Off")
        }
        .padding(.top, 2)
    }
}
