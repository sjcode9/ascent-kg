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

/// GET /api/v1/typo-suggestions → { suggestions: [{ token, prefix, candidates }] }.
nonisolated struct TypoSuggestions: Codable, Sendable {
    nonisolated struct Entry: Codable, Sendable {
        var token: String
        var prefix: String? = nil
        var candidates: [String] = []
    }
    var suggestions: [Entry] = []

    /// A token is misspelled iff the vocabulary's candidates don't include the
    /// token itself — correctly-spelled corpus words always self-match, so this
    /// is the signal that survives dense search's silent nearest-neighbor
    /// fallback (search never returns zero results; the vocabulary knows).
    private func actionable(_ e: Entry) -> Bool {
        !e.candidates.contains { $0.lowercased() == e.token.lowercased() }
    }

    /// Up to `max` distinct corrected queries — each candidate replaces its
    /// misspelled token inside the original query (first case-insensitive hit).
    /// A multi-word candidate absorbs OTHER misspelled tokens it already covers
    /// ("perlin nois" + candidate "Perlin noise" → "Perlin noise"); leftovers are
    /// removed as whole words only. Corrections equal to the original query are
    /// dropped, so correctly-spelled queries produce nothing.
    func correctedQueries(for query: String, max: Int = 3) -> [(label: String, query: String)] {
        var out: [(label: String, query: String)] = []
        var seen = Set<String>([query.lowercased()])
        for entry in suggestions where actionable(entry) {
            for cand in entry.candidates {
                guard out.count < max else { return out }
                guard cand.lowercased() != entry.token.lowercased() else { continue }
                guard let r = query.range(of: entry.token, options: [.caseInsensitive]) else { continue }
                var corrected = query.replacingCharacters(in: r, with: cand)
                for other in suggestions where other.token.lowercased() != entry.token.lowercased() {
                    guard let fix = other.candidates.first,
                          cand.lowercased().contains(fix.lowercased()) else { continue }
                    let word = "\\b\(NSRegularExpression.escapedPattern(for: other.token))\\b"
                    corrected = corrected
                        .replacingOccurrences(of: word, with: "", options: [.regularExpression, .caseInsensitive])
                        .replacingOccurrences(of: "  ", with: " ")
                        .trimmingCharacters(in: .whitespaces)
                }
                if seen.insert(corrected.lowercased()).inserted { out.append((cand, corrected)) }
            }
        }
        return out
    }
}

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
