import Foundation

/// GET /api/v1/typo-suggestions → { suggestions: [{ token, prefix, candidates }] }.
/// Candidates come from prefix matches against concepts.name_lower — real corpus
/// vocabulary, never a spellchecker guess. (Model extracted from DidYouMeanRow
/// when AscentMac made API/Models a cross-platform layer.)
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
