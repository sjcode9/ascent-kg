import SwiftUI

/// Reference-hunting surface. Layout contract: docs/ascent-desktop/design/
/// ascent-search.png (shortcut-free). Debounced search over the live graph,
/// did-you-mean via the backend's typo suggestions, master-detail with the
/// matched terms highlighted in context. Actions on the preview arrive with
/// their owning features (reader F12, graph F10) — no dead buttons before then.
nonisolated enum SearchFormat {
    /// All case-insensitive occurrences of every term get the highlight wash.
    static func highlight(_ text: String, terms: [String]) -> AttributedString {
        var attributed = AttributedString(text)
        for term in terms where !term.isEmpty {
            var searchStart = text.startIndex
            while let found = text.range(of: term, options: .caseInsensitive,
                                         range: searchStart..<text.endIndex) {
                if let range = Range(found, in: attributed) {
                    attributed[range].backgroundColor = MacTheme.accent.opacity(0.28)
                    attributed[range].foregroundColor = MacTheme.ink
                }
                searchStart = found.upperBound
            }
        }
        return attributed
    }

    /// Rebuilds the query with each flagged token replaced by its first
    /// candidate. Nil when nothing would change — no did-you-mean row then.
    static func correctedQuery(from query: String, suggestions: TypoSuggestions) -> String? {
        guard !suggestions.suggestions.isEmpty else { return nil }
        var corrected = query
        for entry in suggestions.suggestions {
            guard let candidate = entry.candidates.first, candidate != entry.token else { continue }
            corrected = corrected.replacingOccurrences(of: entry.token, with: candidate,
                                                       options: .caseInsensitive)
        }
        return corrected == query ? nil : corrected
    }
}

@MainActor @Observable final class SearchModel {
    enum State: Equatable { case idle, searching, done, failed(String) }

    var query = ""
    var hits: [SearchHit] = []
    var selectedId: Int?
    var previewText = ""
    var suggestion: String?
    var state: State = .idle
    private var searchTask: Task<Void, Never>?

    var selectedHit: SearchHit? { hits.first { $0.chunk.id == selectedId } }
    var terms: [String] { query.split(separator: " ").map(String.init) }

    func queryChanged() {
        searchTask?.cancel()
        let text = query.trimmingCharacters(in: .whitespaces)
        guard text.count >= 3 else { hits = []; suggestion = nil; state = .idle; return }
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            await run(text)
        }
    }

    func accept(_ corrected: String) {
        Track.event("did_you_mean_accepted", ["to": corrected])
        query = corrected
        suggestion = nil
        searchTask?.cancel()
        searchTask = Task { await run(corrected) }
    }

    func select(_ hit: SearchHit) {
        selectedId = hit.chunk.id
        previewText = hit.chunk.text ?? ""
        Track.event("search_hit_opened", [
            "book": hit.chunk.bookSlug ?? "",
            "page": String(hit.chunk.pageStart ?? 0),
            "rank": String(hits.firstIndex { $0.chunk.id == hit.chunk.id } ?? -1),
        ])
        Task { [id = hit.chunk.id] in
            if let full = try? await KGClient.shared.chunkText(id: id),
               let fullText = full.text, selectedId == id {
                previewText = fullText
            }
        }
    }

    var scopeSlug: String? {
        let slug = KGStore.get("search.scope.slug") ?? ""
        return slug.isEmpty ? nil : slug
    }

    var scopeTitle: String? {
        let title = KGStore.get("search.scope.title") ?? ""
        return title.isEmpty ? nil : title
    }

    func clearScope() {
        KGStore.set("search.scope.slug", "")
        KGStore.set("search.scope.title", "")
        queryChanged()
    }

    private func run(_ text: String) async {
        state = .searching
        Track.event("search_submitted", ["len": String(text.count)])
        do {
            async let hitsRequest = LiveKG().search(query: text, bookSlug: scopeSlug, topK: 20)
            async let typoRequest = KGClient.shared.typoSuggestions(q: text, limit: 3)
            let found = try await hitsRequest
            hits = found
            state = .done
            if let first = found.first { select(first) }
            if let typos = try? await typoRequest {
                suggestion = SearchFormat.correctedQuery(from: text, suggestions: typos)
            }
        } catch {
            state = .failed("Couldn't search — the graph didn't answer. Try again.")
        }
    }
}

struct SearchPane: View {
    @State private var model = SearchModel()
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            didYouMean
            Divider().overlay(MacTheme.edge)
            content
        }
        .background(MacTheme.bg)
        .onAppear { fieldFocused = true }
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            TextField("", text: $model.query,
                      prompt: Text("Search the corpus").foregroundColor(MacTheme.inkDim))
                .textFieldStyle(.plain)
                .font(MacTheme.mono(13)).foregroundColor(MacTheme.ink)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(MacTheme.surfaceHi)
                .overlay(RoundedRectangle(cornerRadius: 9)
                    .stroke(fieldFocused ? MacTheme.accent : MacTheme.edgeStrong,
                            lineWidth: fieldFocused ? 2 : 1))
                .focused($fieldFocused)
                .onChange(of: model.query) { model.queryChanged() }
            if let scopeTitle = model.scopeTitle {
                Button { model.clearScope() } label: {
                    Text("◎ \(scopeTitle)  ×")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.ink)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .overlay(Capsule().stroke(MacTheme.accent.opacity(0.55)))
                }
                .buttonStyle(.plain)
            } else {
                Text("◎ all 58 books")
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .overlay(Capsule().stroke(MacTheme.accent.opacity(0.55)))
            }
        }
        .padding(EdgeInsets(top: 16, leading: 24, bottom: 12, trailing: 24))
    }

    @ViewBuilder private var didYouMean: some View {
        if let corrected = model.suggestion {
            HStack(spacing: 6) {
                Text("Did you mean").font(.system(size: 12)).foregroundColor(MacTheme.inkMuted)
                Button { model.accept(corrected) } label: {
                    Text(corrected)
                        .font(.system(size: 12).italic()).foregroundColor(MacTheme.ink)
                        .underline(color: MacTheme.accent.opacity(0.55))
                }
                .buttonStyle(.plain)
                Text("?").font(.system(size: 12)).foregroundColor(MacTheme.inkMuted)
                Spacer()
                Text("\(model.hits.count) hits")
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
            }
            .padding(EdgeInsets(top: 0, leading: 24, bottom: 12, trailing: 24))
        }
    }

    @ViewBuilder private var content: some View {
        switch model.state {
        case .idle:
            centered("Search the corpus — results as you type.")
        case .failed(let message):
            VStack(spacing: 10) {
                Text(message).font(.system(size: 12)).foregroundColor(MacTheme.warn)
                Button("Retry") { model.queryChanged() }
                    .buttonStyle(.plain)
                    .font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(MacTheme.edgeStrong))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .searching where model.hits.isEmpty:
            centered("searching…")
        case .done where model.hits.isEmpty:
            centered("No hits — try different terms.")
        default:
            HStack(spacing: 0) {
                hitList.frame(maxWidth: .infinity)
                Divider().overlay(MacTheme.edge)
                preview.frame(maxWidth: .infinity)
            }
        }
    }

    private func centered(_ text: String) -> some View {
        Text(text)
            .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkMuted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var hitList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(model.hits) { hit in
                    hitRow(hit)
                }
            }
        }
    }

    private func hitRow(_ hit: SearchHit) -> some View {
        let isSelected = model.selectedId == hit.chunk.id
        return Button { model.select(hit) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text((hit.chunk.bookTitle ?? hit.chunk.bookSlug ?? "").uppercased())
                        .font(MacTheme.mono(9)).tracking(0.6).foregroundColor(MacTheme.inkMuted)
                    Spacer()
                    if let page = hit.chunk.pageStart {
                        Text("p.\(page)").font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    }
                }
                if let heading = hit.chunk.heading {
                    Text(heading).font(.system(size: 12)).foregroundColor(MacTheme.ink)
                        .lineLimit(1)
                }
                Text(SearchFormat.highlight(String((hit.chunk.text ?? "").prefix(180)),
                                            terms: model.terms))
                    .font(.system(size: 11)).foregroundColor(MacTheme.inkSoft)
                    .lineLimit(2)
            }
            .padding(EdgeInsets(top: 12, leading: 20, bottom: 12, trailing: 20))
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? MacTheme.surfaceHi : .clear)
            .overlay(alignment: .leading) {
                if isSelected { Rectangle().fill(MacTheme.accent).frame(width: 2) }
            }
            .overlay(alignment: .bottom) {
                Rectangle().fill(MacTheme.edge).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var preview: some View {
        if let hit = model.selectedHit {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text([hit.chunk.bookTitle, hit.chunk.pageStart.map { "p.\($0)" }]
                        .compactMap { $0 }.joined(separator: " · ").uppercased())
                        .font(MacTheme.mono(9)).tracking(0.8).foregroundColor(MacTheme.inkMuted)
                    if let heading = hit.chunk.heading {
                        Text(heading).font(MacTheme.display(19)).foregroundColor(MacTheme.ink)
                    }
                    Text(SearchFormat.highlight(model.previewText, terms: model.terms))
                        .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                        .lineSpacing(6)
                        .textSelection(.enabled)
                    Text(String(format: "score %.2f", hit.score ?? 0))
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkDim)
                }
                .padding(EdgeInsets(top: 22, leading: 28, bottom: 22, trailing: 28))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            centered("Select a hit to preview the chunk.")
        }
    }
}
