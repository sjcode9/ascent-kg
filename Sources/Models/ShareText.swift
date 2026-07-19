import Foundation

/// Formats a self-contained shareable snippet — the text with its (Book, p.N)
/// citation credited beneath it (Designing Interfaces p.343/592: capture content
/// in a self-contained shareable form; matches the app's "every excerpt carries
/// its source" ethos). Pure → unit-testable; `nonisolated` so any view can call it.
nonisolated enum ShareText {
    static func compose(_ text: String, citation: String?) -> String {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let c = citation?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty else { return body }
        return "\(body)\n\n— \(c)"
    }
}
