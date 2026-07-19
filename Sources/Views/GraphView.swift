import SwiftUI

/// Graph tab — search the concept graph, open a concept, traverse its weighted
/// neighbors. NavigationStack back-stack IS the breadcrumb (Designing Interfaces
/// p.285 fully-connected; one-tap traversal). Native list, not a mobile hairball.
struct GraphView: View {
    @Environment(\.kgPalette) private var p
    @State private var query = ""
    @State private var results: [RelatedConcept] = []
    @State private var searching = false
    @State private var failed = false
    @State private var path: [ConceptRef] = []
    // F7 — did-you-mean corrections, shown only at the empty-result dead-end.
    @State private var dym: [(label: String, query: String)] = []
    @State private var dymDismissedFor = ""

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                p.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    searchBar
                    if !dym.isEmpty {
                        DidYouMeanRow(options: dym) { opt in
                            Track.event("did_you_mean_acted", ["surface": "graph", "outcome": "applied"])
                            query = opt.query
                            dym = []
                        } onDismiss: {
                            Track.event("did_you_mean_acted", ["surface": "graph", "outcome": "dismissed"])
                            dymDismissedFor = query
                            dym = []
                        }
                    }
                    content
                }
            }
            .navigationDestination(for: ConceptRef.self) { ConceptDetailView(ref: $0) }
        }
        .task(id: query) {
            let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard q.count >= 2 else { results = []; failed = false; return }
            try? await Task.sleep(for: .milliseconds(300))
            if Task.isCancelled { return }
            await search(q)
        }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-seedConcept"), path.isEmpty {
                // Post-rebuild id (the 2026-07-05 all-sonnet-5 corpus renumbered
                // concepts; the old 148491 no longer exists). Superlinked carries
                // a full datatip: evidence + audit + top passage.
                path = [ConceptRef(id: 153532, name: "Superlinked")]
            }
            #endif
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 14)).foregroundStyle(p.inkMuted)
            TextField("Search the concept graph…", text: $query)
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
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)
    }

    @ViewBuilder private var content: some View {
        if searching && results.isEmpty {
            centered { ProgressView().tint(p.accent); Text("Searching concepts…").font(.kgCaption).foregroundStyle(p.inkMuted) }
        } else if failed {
            centered { Label("Couldn't search", systemImage: "exclamationmark.triangle").font(.kgChip).foregroundStyle(p.warn) }
        } else if query.trimmingCharacters(in: .whitespacesAndNewlines).count >= 2 && results.isEmpty {
            centered {
                Text("No concept matches “\(query)”.").font(.kgBody).foregroundStyle(p.inkSoft)
                Text("Try a broader term — the graph has 46k concepts.").font(.kgCaption).foregroundStyle(p.inkMuted)
            }
        } else if results.isEmpty {
            centered {
                AscentMark().frame(width: 40, height: 40)
                Text("Explore the concept graph").font(.kgTitle).foregroundStyle(p.ink)
                Text("Search a term, then walk its neighbors.").font(.kgCaption).foregroundStyle(p.inkMuted)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(results) { c in
                        NavigationLink(value: ConceptRef(id: c.id, name: c.name)) {
                            conceptRow(name: c.name, degree: c.degree, audit: c.auditStatus)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private func conceptRow(name: String, degree: Int?, audit: String?) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.kgBody).foregroundStyle(p.ink).lineLimit(2)
                if let d = degree {
                    Text("\(d) connections").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(p.inkMuted)
        }
        .padding(14).frame(minHeight: 48)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    private func centered<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 10) { c() }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
    }

    private func search(_ q: String) async {
        searching = true
        defer { searching = false }
        do {
            results = try await KGClient.shared.relatedConcepts(query: q)
            failed = false
            Track.event("concept_searched", ["len": "\(q.count)"])
            // F7 — vocabulary-gated (embedding search returns neighbors even for
            // garbage, so "empty results" never fires); dismiss suppresses per query.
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

/// One concept + its weighted neighbors. Tapping a neighbor pushes another
/// detail → the NavigationStack back-stack is the traversal breadcrumb.
struct ConceptDetailView: View {
    @Environment(\.kgPalette) private var p
    let ref: ConceptRef
    @State private var data: NeighborsResponse?
    @State private var failed = false
    // F8 — identity card (best-effort enhancement; absence changes nothing).
    @State private var tip: ConceptDatatip?
    @State private var openCite: Cite?

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            content
        }
        .navigationTitle(ref.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $openCite) { ReadingView(cite: $0) }
        .task { await load() }
        .onAppear { Track.event("concept_opened", ["id": "\(ref.id)"]) }
    }

    @ViewBuilder private var content: some View {
        if let data {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let domains = data.concept.domainMix, !domains.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(domains, id: \.self) { d in
                                Text(d).font(.kgChip).foregroundStyle(p.secondary)
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(p.surfaceHi, in: Capsule())
                            }
                        }
                    }
                    if let tip { datatipHeader(tip) }
                    Text("\(data.neighbors.count) neighbors").font(.system(.caption2).weight(.semibold))
                        .tracking(0.6).foregroundStyle(p.inkMuted)
                    ForEach(data.neighbors) { n in
                        NavigationLink(value: ConceptRef(id: n.id, name: n.name)) {
                            neighborRow(n)
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded {
                            Track.event("graph_neighbor_tapped", ["from": "\(ref.id)", "to": "\(n.id)"])
                        })
                    }
                }
                .padding(16)
            }
        } else if failed {
            VStack(spacing: 12) {
                Label("Couldn't load neighbors", systemImage: "exclamationmark.triangle").font(.kgChip).foregroundStyle(p.warn)
                Button { failed = false; Task { await load() } } label: {
                    Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                        .padding(.horizontal, 14).padding(.vertical, 7).background(p.accentSoft, in: Capsule())
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 10) { ProgressView().tint(p.accent); Text("Loading neighbors…").font(.kgCaption).foregroundStyle(p.inkMuted) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// F8 — identity before traversal: the audited evidence line, concept meta
    /// (icon+word, never color alone), and the top weighted passage as a
    /// SourceCardRow that opens the reader. Renders only fields that exist.
    @ViewBuilder private func datatipHeader(_ tip: ConceptDatatip) -> some View {
        if let span = tip.evidenceSpan, !span.isEmpty {
            Text("“\(span)”")
                .font(.system(.subheadline, design: .serif)).italic()
                .foregroundStyle(p.ink).lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        HStack(spacing: 8) {
            if let status = tip.auditStatus {
                HStack(spacing: 3) {
                    if status == "verbatim" {
                        Image(systemName: "checkmark").font(.system(size: 7, weight: .bold))
                            .accessibilityHidden(true)
                    }
                    Text(status).font(.kgMonoTiny)
                }
                .foregroundStyle(status == "verbatim" ? p.pass : p.inkMuted)
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background((status == "verbatim" ? p.pass : p.inkMuted).opacity(0.12), in: Capsule())
            }
            if let n = tip.neighborCount {
                Text("\(n) connections").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
            }
        }
        if let cite = tip.topCite {
            VStack(alignment: .leading, spacing: 6) {
                Text("TOP PASSAGE").font(.kgMonoTiny).tracking(1.2).foregroundStyle(p.inkMuted)
                    .accessibilityAddTraits(.isHeader)
                Button {
                    openCite = cite
                    Track.event("datatip_passage_opened", ["concept": "\(tip.id)"])
                } label: {
                    SourceCardRow(cite: cite, color: p.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Top passage: \(cite.label)")
            }
        }
    }

    private func neighborRow(_ n: NeighborConcept) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(n.name).font(.kgBody).foregroundStyle(p.ink).lineLimit(2)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(p.inkMuted)
            }
            // edge-weight bar (connection strength)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(p.edge).frame(height: 4)
                    Capsule().fill(p.accent).frame(width: max(6, geo.size.width * CGFloat(n.edgeWeight ?? 0)), height: 4)
                }
            }
            .frame(height: 4)
        }
        .padding(14)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    private func load() async {
        do { data = try await KGClient.shared.neighbors(conceptId: ref.id) } catch { failed = true }
        // F8 — best-effort: a datatip failure must not disturb the neighbors screen.
        tip = try? await KGClient.shared.datatip(conceptId: ref.id)
    }
}
