import Foundation

/// The corpus book list (fetched once from /healthz), shared by Library, the
/// composer scope, and Search scope so every surface sees ALL 43 books.
@Observable
@MainActor
final class BooksStore {
    private(set) var books: [Book] = []
    private(set) var loaded = false
    private(set) var loading = false
    private(set) var failed = false   // last fetch errored → surfaces show error+retry, not an endless spinner

    func loadIfNeeded() async {
        guard !loaded, !loading else { return }
        await load()
    }

    /// Re-attempt after a failed fetch (the Library shelf's Retry button).
    func retry() async { await load() }

    private func load() async {
        loading = true; failed = false
        defer { loading = false }
        do { books = try await KGClient.shared.books(); loaded = true }
        catch { failed = true }   // /healthz unreachable → named error + retry on the consuming surface
    }

    /// Alphabetical, for the scope pickers.
    var byTitle: [Book] { books.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending } }

    /// Grouped by domain in the canonical community order, each group title-sorted.
    var grouped: [(domain: String, books: [Book])] {
        let byDomain = Dictionary(grouping: books) { $0.domain ?? "other" }
        let ordered = KGDomain.order.compactMap { d -> (String, [Book])? in
            guard let bs = byDomain[d] else { return nil }
            return (d, bs.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending })
        }
        let extras = byDomain.keys.filter { !KGDomain.order.contains($0) }.sorted().map {
            ($0, byDomain[$0]!.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending })
        }
        return (ordered + extras).map { (domain: $0.0, books: $0.1) }
    }
}
