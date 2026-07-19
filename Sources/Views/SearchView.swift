import SwiftUI

/// Search tab — full-text corpus search with an optional book scope; tap a hit
/// to open the source in the reading view. Find-field for a long corpus
/// (Designing Interfaces p.682). Reuses ReadingView via the citation bridge.
struct SearchView: View {
    @Environment(\.kgPalette) private var p
    @Environment(BooksStore.self) private var booksStore
    @State private var query = ""
    @State private var scopeSlug: String?
    @State private var results: [SearchHit] = []
    @State private var searching = false
    @State private var failed = false
    @State private var openCite: Cite?
    @State private var activeDomains: Set<String> = []
    // F7 — did-you-mean corrections, shown only at the empty-result dead-end.
    @State private var dym: [(label: String, query: String)] = []
    @State private var dymDismissedFor = ""

    private var scopeLabel: String { scopeSlug.flatMap { s in booksStore.books.first { $0.slug == s }?.title } ?? "all books" }

    // Faceted refinement over the fetched results (pure helper; client-side).
    private var facets: [(domain: String, count: Int)] { SearchFacets.domains(for: results, books: booksStore.books) }
    private var displayed: [SearchHit] { SearchFacets.filter(results, books: booksStore.books, active: activeDomains) }

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                searchBar
                scopeRow
                if !results.isEmpty && facets.count > 1 { facetRow }
                if !dym.isEmpty {
                    DidYouMeanRow(options: dym) { opt in
                        Track.event("did_you_mean_acted", ["surface": "search", "outcome": "applied"])
                        query = opt.query   // drives the debounced re-run
                        dym = []
                    } onDismiss: {
                        Track.event("did_you_mean_acted", ["surface": "search", "outcome": "dismissed"])
                        dymDismissedFor = query
                        dym = []
                    }
                }
                content
            }
        }
        .sheet(item: $openCite) { ReadingView(cite: $0) }
        .task(id: scopedQueryKey) {
            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard q.count >= 2 else { results = []; failed = false; return }
            try? await Task.sleep(for: .milliseconds(320))
            if Task.isCancelled { return }
            await run(q)
        }
        .onAppear {
            #if DEBUG
            // "systems design" spans 4 domains post-rebuild ("retrieval" collapsed
            // to ai-ml only after the 2026-07-05 corpus swap, starving the facet test).
            if ProcessInfo.processInfo.arguments.contains("-seedSearch"), query.isEmpty { query = "systems design" }
            // F7 test seam — a misspelling that dead-ends and has graph corrections.
            if ProcessInfo.processInfo.arguments.contains("-seedSearchTypo"), query.isEmpty { query = "perlin nois" }
            #endif
        }
        .task { await booksStore.loadIfNeeded() }
    }

    private var scopedQueryKey: String { "\(scopeSlug ?? "all")|\(query)" }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(p.inkMuted)
            TextField("Search the corpus…", text: $query)
                .font(.kgMono).foregroundStyle(p.ink).tint(p.accent)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(p.inkMuted) }
                    .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14).frame(minHeight: 48)
        .background(p.surfaceHi, in: Capsule())
        .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
        .padding(.horizontal, 16).padding(.top, 10)
    }

    private var scopeRow: some View {
        HStack {
            Menu {
                Button("All books") { scopeSlug = nil }
                Divider()
                ForEach(booksStore.byTitle) { b in Button(b.title) { scopeSlug = b.slug } }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "scope").font(.system(size: 12))
                    Text(scopeLabel).font(.kgMonoSmall).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 10))
                }
                .foregroundStyle(p.inkSoft)
                .padding(.horizontal, 12).frame(minHeight: 36)
                .background(p.surfaceHi, in: Capsule())
                .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
            }
            Spacer()
            if !results.isEmpty {
                Text(activeDomains.isEmpty ? "\(results.count) results" : "\(displayed.count) of \(results.count)")
                    .font(.kgMonoTiny).foregroundStyle(p.inkMuted)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }

    /// Combinable domain facets derived from the results (Designing Interfaces
    /// p.880/123: facets reflect the data, shown alongside results; client-side).
    private var facetRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(facets, id: \.domain) { f in
                    let on = activeDomains.contains(f.domain)
                    Button {
                        if on { activeDomains.remove(f.domain) } else { activeDomains.insert(f.domain) }
                        Track.event("search_facet_toggled", ["domain": f.domain, "state": on ? "off" : "on"])
                    } label: {
                        HStack(spacing: 5) {
                            Text(KGDomain.name(f.domain)).font(.kgMonoSmall)
                            Text("\(f.count)").font(.kgMonoTiny).opacity(0.7)
                        }
                        .foregroundStyle(on ? p.bg : p.inkSoft)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(on ? p.accent : p.surfaceHi, in: Capsule())
                        .overlay(Capsule().strokeBorder(on ? Color.clear : p.edge, lineWidth: 1))
                    }
                    .accessibilityLabel("\(KGDomain.name(f.domain)) filter")
                }
                if !activeDomains.isEmpty {
                    Button { activeDomains = [] } label: {
                        Text("Clear").font(.kgMonoSmall).foregroundStyle(p.accent).padding(.horizontal, 10).padding(.vertical, 7)
                    }.accessibilityLabel("Clear filters")
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 2)
        .accessibilityIdentifier("searchFacets")
    }

    @ViewBuilder private var content: some View {
        if searching && results.isEmpty {
            centered { ProgressView().tint(p.accent); Text("Searching the corpus…").font(.kgCaption).foregroundStyle(p.inkMuted) }
        } else if failed {
            centered { Label("Search failed", systemImage: "exclamationmark.triangle").font(.kgChip).foregroundStyle(p.warn) }
        } else if query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 && results.isEmpty {
            centered {
                Text("No passages match “\(query)”.").font(.kgBody).foregroundStyle(p.inkSoft)
                if scopeSlug != nil { Text("Try removing the book scope.").font(.kgCaption).foregroundStyle(p.inkMuted) }
            }
        } else if results.isEmpty {
            centered {
                Image(systemName: "text.magnifyingglass").font(.system(size: 36)).foregroundStyle(p.accent)
                Text(booksStore.books.isEmpty ? "Search the corpus" : "Search the \(booksStore.books.count)-book corpus").font(.kgTitle).foregroundStyle(p.ink)
                Text("Find the exact passage — scope to one book if you like.").font(.kgCaption).foregroundStyle(p.inkMuted)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(displayed) { hit in
                        Button { openCite = hit.asCite; Track.event("search_result_opened", ["chunk": "\(hit.chunk.id)"]) } label: {
                            resultRow(hit)
                        }.buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private func resultRow(_ hit: SearchHit) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(hit.chunk.bookTitle ?? hit.chunk.bookSlug ?? "Source").font(.kgChip).foregroundStyle(p.accent).lineLimit(1)
                Spacer()
                if let pg = hit.chunk.pageStart {
                    Text("p.\(pg)").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                }
            }
            if let t = hit.chunk.text, !t.isEmpty {
                Text(t).font(.kgCaption).foregroundStyle(p.inkSoft).lineLimit(3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    private func centered<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 10) { c() }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
    }

    private func run(_ q: String) async {
        searching = true
        defer { searching = false }
        activeDomains = []   // stale facets from the previous result set must not persist
        do {
            results = try await KGClient.shared.search(query: q, bookSlug: scopeSlug)
            failed = false
            Track.event("corpus_searched", ["len": "\(q.count)", "scope": scopeSlug == nil ? "all" : "book"])
            // F7 — dense search never returns zero results (nearest neighbors,
            // even for garbage), so the trigger is the VOCABULARY: a token whose
            // candidates don't self-match is misspelled. Suppressed after an
            // explicit dismiss for this exact query.
            if q != dymDismissedFor {
                let t = try? await KGClient.shared.typoSuggestions(q: q)
                dym = t?.correctedQueries(for: q) ?? []
            } else {
                dym = []
            }
        } catch {
            failed = true
        }
    }
}
