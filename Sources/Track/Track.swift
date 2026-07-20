import Foundation

/// The outcome-contract event sink (PME instrumentation). Feature 1 fires
/// `theme_selected`. DEBUG routes to the console; a real beacon to the KG
/// backend replaces the transport later — call sites stay unchanged.
///
/// Event: theme_selected { family, mode, trigger, scheme_at_switch }
/// Failure signal: >25% of users switch back within the first session ⇒ the
/// default theme is wrong (product-instrumentation.md).
enum Track {
    /// In-memory per-session tally — the session-summary surfaces (colophon)
    /// read REAL event counts from here rather than inventing numbers.
    private(set) static var sessionCounts: [String: Int] = [:]

    static func event(_ name: String, _ payload: [String: String] = [:]) {
        sessionCounts[name, default: 0] += 1
        #if DEBUG
        let pairs = payload.map { "\($0)=\($1)" }.sorted().joined(separator: " ")
        print("📊 \(name) \(pairs)")
        #endif
        // TODO: prod transport — POST to /api/events (sendBeacon-equivalent).
    }
}
