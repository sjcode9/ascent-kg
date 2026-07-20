import SwiftUI

// ════════════════════════════════════════════════════════════════════════════
// DID-YOU-MEAN — F7 typo corrections from the concept graph.
//
// Candidates come from GET /api/v1/typo-suggestions (prefix matches against
// concepts.name_lower) — real corpus vocabulary, never a spellchecker guess.
// The row earns its place ONLY at the dead-end (empty results): with healthy
// results it is noise (Hick's law — more chips, slower decisions). Applying a
// correction is always a tap; the app never silently rewrites the query.
// ════════════════════════════════════════════════════════════════════════════

/// The inline correction strip — eyebrow + candidate chips + a full-size dismiss.
struct DidYouMeanRow: View {
    @Environment(\.kgPalette) private var p
    let options: [(label: String, query: String)]
    let onApply: ((label: String, query: String)) -> Void
    let onDismiss: () -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text("DID YOU MEAN").font(.kgMonoTiny).tracking(1.2).foregroundStyle(p.inkMuted)
                ForEach(options, id: \.query) { opt in
                    Button { onApply(opt) } label: {
                        Text(opt.label).font(.kgMonoSmall).foregroundStyle(p.accent)
                            .padding(.horizontal, 12).frame(minHeight: 36)
                            .background(p.surfaceHi, in: Capsule())
                            .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
                    }
                    .accessibilityLabel("Search for \(opt.label)")
                }
                Button { onDismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .medium))
                        .foregroundStyle(p.inkMuted)
                        .frame(width: 36, height: 36)
                        .background(p.surfaceHi, in: Circle())
                }
                .accessibilityLabel("Dismiss suggestions")
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("didYouMean")
    }
}
