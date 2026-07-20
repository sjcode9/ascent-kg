import SwiftUI

/// The anchor surface. Layout contract: docs/ascent-desktop/design/ascent-ask.png
/// (shortcut chrome removed 2026-07-20, user decision). One stream orchestrator
/// serves both platforms: this view renders the same ChatModel the iOS app
/// trusts — phase lines and ledgers are real signals, never theater.
/// Related-concepts rail intentionally absent until the Graph wiring lands (F10).
nonisolated enum AskFormat {
    /// Post-stream summary: "ok · fast · 6 cites · 3.2s". Empty while streaming —
    /// the live phase trio renders instead. Errors: "failed · <named error>".
    /// depthLabel derives from the message's real path (ledger present = agent),
    /// never from composer state — the label must match what actually ran.
    static func summary(status: Message.Status, citeCount: Int, elapsedMs: Int?,
                        depthLabel: String, errorTitle: String?) -> String {
        switch status {
        case .streaming:
            return ""
        case .error:
            return "failed · \(errorTitle ?? "unknown")"
        case .done:
            var parts = ["ok", depthLabel, "\(citeCount) cite\(citeCount == 1 ? "" : "s")"]
            if let ms = elapsedMs {
                parts.append(String(format: "%.1fs", Double(ms) / 1000))
            }
            return parts.joined(separator: " · ")
        }
    }

    /// Reflow for source-card quotes: chunk text arrives with PDF-extraction
    /// line breaks and markdown markers; the card shows one clean run of prose.
    static func snippetDisplay(_ raw: String) -> String {
        let flattened = raw
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "_", with: "")
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return String(flattened.prefix(320))
    }
}

struct AskView: View {
    @State private var chat = ChatModel()
    @State private var history = HistoryStore()
    @State private var library = LibraryStore()
    @State private var books = BooksStore()
    @State private var progress = ReadingProgressStore()
    @State private var router = PaneRouter.shared
    @State private var query = ""
    @State private var depth: AskDepth = .fast
    @State private var quotes = false
    @State private var scopeSlug: String?
    @State private var scopeTitle: String?
    @State private var showScopePicker = false
    @State private var savedMessageIds: Set<UUID> = []
    @State private var elapsedByMessage: [UUID: Int] = [:]
    @State private var expandedCiteId: String?
    @State private var citeSnippetCache: [Int: String] = [:]
    @State private var relatedByMessage: [UUID: [RelatedConcept]] = [:]
    @FocusState private var composerFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if chat.messages.isEmpty {
                Spacer()
                emptyState
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 16) {
                            ForEach(chat.messages) { message in
                                messageView(message).id(message.id)
                            }
                        }
                        .frame(maxWidth: 720)
                        .padding(.vertical, 44)
                        .frame(maxWidth: .infinity)
                    }
                    .onChange(of: chat.messages.last?.text) {
                        if let last = chat.messages.last { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
            composer
        }
        .background(MacTheme.bg)
        .task { await books.loadIfNeeded() }
        .onAppear {
            composerFocused = true
            consumeRoutes()
        }
        .onChange(of: router.askPrefill) { consumeRoutes() }
        .onChange(of: router.resumeThread) { consumeRoutes() }
    }

    private func consumeRoutes() {
        if let thread = router.resumeThread {
            chat.resume(thread)
            router.resumeThread = nil
        }
        if let prefill = router.askPrefill {
            query = prefill
            composerFocused = true
            router.askPrefill = nil
        }
    }

    /// The welcome moment: one centered focal entity (DI p.472), no hint
    /// clutter — the greeting and, when real progress exists, the way back in.
    private var emptyState: some View {
        VStack(spacing: 8) {
            Text(Greeting.line(hour: Calendar.current.component(.hour, from: Date()),
                               name: KGStore.get("profile.name")))
                .font(MacTheme.display(22)).foregroundColor(MacTheme.ink)
            continueReadingCard
        }
        .frame(maxWidth: .infinity)
    }

    /// iOS-parity: the home surface resurfaces the book in progress.
    @ViewBuilder private var continueReadingCard: some View {
        if let slug = progress.inProgressSlugs().first,
           let mark = progress.resume(slug: slug) {
            let book = books.books.first { $0.slug == slug }
            Button {
                PaneRouter.shared.openReader(ReaderTarget(
                    slug: slug,
                    title: book?.title ?? slug,
                    fromIndex: mark.index,
                    totalChunks: book?.chunkCount))
            } label: {
                VStack(alignment: .center, spacing: 6) {
                    Text("CONTINUE READING")
                        .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                    Text(book?.title ?? slug)
                        .font(MacTheme.display(15)).foregroundColor(MacTheme.ink)
                    Text([mark.heading, mark.page.map { "p.\($0)" }]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                        .lineLimit(1)
                }
                .padding(16)
                .frame(width: 380)
                .background(MacTheme.surface)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(MacTheme.edgeStrong))
                .cornerRadius(10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.top, 18)
        }
    }

    @ViewBuilder private func messageView(_ message: Message) -> some View {
        switch message.role {
        case .user:
            Text(message.text)
                .font(MacTheme.display(21)).foregroundColor(MacTheme.ink)
                .lineSpacing(3)
                .padding(.top, 18)
                .textSelection(.enabled)
        case .assistant:
            VStack(alignment: .leading, spacing: 12) {
                statusLine(message)
                if !message.text.isEmpty {
                    Text(message.text)
                        .font(.system(size: 14)).foregroundColor(MacTheme.inkSoft)
                        .lineSpacing(6)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let errorTitle = message.errorTitle, message.status == .error {
                    HStack(spacing: 10) {
                        Text(errorTitle).font(.system(size: 12)).foregroundColor(MacTheme.warn)
                        Button("Retry") { chat.retry(depth: depth, bookSlug: nil) }
                            .buttonStyle(.plain)
                            .font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(MacTheme.edgeStrong))
                    }
                }
                if !message.citations.isEmpty { citeChips(message.citations) }
                if let expanded = message.citations.first(where: { $0.id == expandedCiteId }) {
                    sourceCard(expanded)
                }
                if !message.steps.isEmpty { ledger(message.steps) }
                if !message.signals.isEmpty { whyDrawer(message) }
                if message.status == .done, !message.text.isEmpty { saveRow(message) }
                relatedRail(message)
            }
        }
    }

    private func statusLine(_ message: Message) -> some View {
        HStack(spacing: 6) {
            if message.status == .streaming {
                phaseSegment("retrieve", lit: message.phase == .retrieve)
                dot
                phaseSegment("synthesize", lit: message.phase == .synthesize)
                dot
                phaseSegment("verify", lit: message.phase == .verify)
            } else {
                Text(AskFormat.summary(status: message.status,
                                       citeCount: message.citations.count,
                                       elapsedMs: elapsedByMessage[message.id],
                                       depthLabel: message.steps.isEmpty ? "fast" : "agent",
                                       errorTitle: message.errorTitle))
                    .font(MacTheme.mono(10))
                    .foregroundColor(message.status == .error ? MacTheme.warn : MacTheme.inkMuted)
            }
        }
    }

    private var dot: some View { Text("›").font(MacTheme.mono(10)).foregroundColor(MacTheme.inkDim) }

    private func phaseSegment(_ label: String, lit: Bool) -> some View {
        Text(label).font(MacTheme.mono(10))
            .foregroundColor(lit ? MacTheme.inkSoft : MacTheme.inkDim)
    }

    private func citeChips(_ cites: [Cite]) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(cites) { cite in
                citeChip(cite)
            }
        }
    }

    private func citeChip(_ cite: Cite) -> some View {
        let isExpanded = expandedCiteId == cite.id
        return Button {
            if isExpanded {
                expandedCiteId = nil
            } else {
                expandedCiteId = cite.id
                Track.event("citation_opened", ["book": cite.book ?? "",
                                                "page": String(cite.pageNumber ?? 0)])
                if cite.snippet == nil, let chunkId = cite.chunkId,
                   citeSnippetCache[chunkId] == nil {
                    Task {
                        if let full = try? await KGClient.shared.chunkText(id: chunkId),
                           let text = full.text {
                            citeSnippetCache[chunkId] = AskFormat.snippetDisplay(text)
                        }
                    }
                }
            }
        } label: {
            Text(cite.label)
                .font(MacTheme.mono(10))
                .foregroundColor(MacTheme.ink)
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(isExpanded ? MacTheme.surfaceHi : .clear)
                .overlay(Capsule().stroke(MacTheme.accent.opacity(isExpanded ? 0.9 : 0.55)))
                .cornerRadius(999)
        }
        .buttonStyle(.plain)
    }

    /// iOS SourceCards honesty rule, ported: the quote is the cite's own
    /// snippet (or the chunk's real text) — shown only when present; a cite
    /// without one shows provenance alone, never a fabricated quote.
    private func sourceCard(_ cite: Cite) -> some View {
        let snippet = cite.snippet.map(AskFormat.snippetDisplay)
            ?? cite.chunkId.flatMap { citeSnippetCache[$0] }
        return VStack(alignment: .leading, spacing: 10) {
            Text([cite.bookTitle ?? cite.book, cite.heading,
                  cite.pageNumber.map { "p.\($0)" }]
                .compactMap { $0 }.joined(separator: " · ").uppercased())
                .font(MacTheme.mono(9)).tracking(0.8).foregroundColor(MacTheme.inkMuted)
                .lineLimit(1)
            if let snippet, !snippet.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text("“\(snippet)”")
                    .font(.system(size: 12).italic()).foregroundColor(MacTheme.inkSoft)
                    .lineSpacing(4)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(MacTheme.accent.opacity(0.55)).frame(width: 2)
                    }
                    .textSelection(.enabled)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(MacTheme.edge))
        .cornerRadius(8)
    }

    /// iOS RelatedConceptsView, as a rail: real concepts from the graph,
    /// each routing into the Graph explorer focused on that concept.
    @ViewBuilder private func relatedRail(_ message: Message) -> some View {
        if message.status == .done,
           let concepts = relatedByMessage[message.id], !concepts.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("RELATED")
                    .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                FlowLayout(spacing: 6) {
                    ForEach(concepts) { concept in
                        Button {
                            KGStore.set("graph.focus.id", String(concept.id))
                            KGStore.set("graph.focus.name", concept.name ?? "")
                            PaneRouter.shared.destination = .graph
                        } label: {
                            Text(concept.name ?? "—")
                                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                                .padding(.horizontal, 10).padding(.vertical, 3)
                                .overlay(Capsule().stroke(MacTheme.edgeStrong))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.top, 6)
            .overlay(alignment: .top) { Rectangle().fill(MacTheme.edge).frame(height: 1) }
        }
    }

    private func ledger(_ steps: [AgentStep]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(steps) { step in
                HStack(spacing: 8) {
                    Text(String(describing: step.kind))
                        .font(MacTheme.mono(9)).foregroundColor(MacTheme.inkDim)
                        .frame(width: 64, alignment: .leading)
                    Text(step.label).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                    if let ok = step.ok {
                        Text(ok ? "✓" : "✗").font(MacTheme.mono(10))
                            .foregroundColor(ok ? MacTheme.pass : MacTheme.warn)
                    }
                    Spacer()
                    if let ms = step.elapsedMs {
                        Text("\(ms)ms").font(MacTheme.mono(9)).foregroundColor(MacTheme.inkDim)
                    }
                }
            }
        }
        .padding(12)
        .background(MacTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(MacTheme.edge))
        .cornerRadius(8)
    }

    /// iOS-parity save: answers land in the library (and feed Review).
    private func saveRow(_ message: Message) -> some View {
        HStack(spacing: 8) {
            saveButton(message)
            shareLink(message)
        }
    }

    /// iOS HomeView's answer share, ported: the composed text credits the first
    /// citation beneath the body; the `shared` event matches iOS so the metric
    /// reads across platforms.
    private func shareLink(_ message: Message) -> some View {
        ShareLink(item: ShareText.compose(message.text,
                                          citation: message.citations.first?.label)) {
            Text("Share answer")
                .font(MacTheme.mono(10))
                .foregroundColor(MacTheme.inkSoft)
                .padding(.horizontal, 11).padding(.vertical, 5)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded {
            Track.event("shared", ["kind": "answer_live"])
        })
    }

    private func saveButton(_ message: Message) -> some View {
        let isSaved = savedMessageIds.contains(message.id)
        return Button {
            guard !isSaved else { return }
            let question = chat.messages.last { $0.role == .user }?.text ?? "Answer"
            library.save(SavedItem(kind: .answer,
                                   title: String(question.prefix(90)),
                                   body: message.text,
                                   citation: message.citations.first?.label,
                                   chunkId: message.citations.first?.chunkId))
            savedMessageIds.insert(message.id)
            Track.event("answer_saved", ["cites": String(message.citations.count)])
        } label: {
            Text(isSaved ? "Saved to library" : "Save answer")
                .font(MacTheme.mono(10))
                .foregroundColor(isSaved ? MacTheme.pass : MacTheme.inkSoft)
                .padding(.horizontal, 11).padding(.vertical, 5)
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .stroke(isSaved ? MacTheme.pass.opacity(0.6) : MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
    }

    private func whyDrawer(_ message: Message) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(message.signals.enumerated()), id: \.offset) { _, signal in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(signal.kind.label)
                            .font(MacTheme.mono(9)).foregroundColor(MacTheme.inkDim)
                            .frame(width: 72, alignment: .leading)
                        Text(signal.detail)
                            .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                    }
                }
            }
            .padding(.top, 8)
            .onAppear { Track.event("transparency_signal_viewed") }
        } label: {
            Text("why this answer")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
        }
        .tint(MacTheme.inkMuted)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(MacTheme.edgeStrong))
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("", text: $query,
                      prompt: Text("Ask the graph").foregroundColor(MacTheme.inkDim))
                .textFieldStyle(.plain)
                .font(MacTheme.mono(13)).foregroundColor(MacTheme.ink)
                .focused($composerFocused)
                .onSubmit(send)
            HStack(spacing: 8) {
                pill(scopeTitle.map { "◎ \($0)" } ?? "◎ all 58 books",
                     active: scopeSlug != nil) { showScopePicker = true }
                    .popover(isPresented: $showScopePicker, arrowEdge: .top) { scopePicker }
                pill("fast", active: depth == .fast) { setDepth(.fast) }
                pill("agent", active: depth == .agent) { setDepth(.agent) }
                pill("quotes", active: quotes) { quotes.toggle() }
                Spacer()
                Button(action: send) {
                    Text("↑")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(MacTheme.bg)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(MacTheme.accent))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(MacTheme.surfaceHi)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacTheme.edgeStrong))
        .cornerRadius(12)
        .frame(maxWidth: 720)
        .padding(.bottom, 22)
    }

    /// iOS-parity book scope: one click, every book, hard filter on the ask.
    private var scopePicker: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                scopeRow(title: "All books", slug: nil)
                ForEach(books.books) { book in
                    scopeRow(title: book.title, slug: book.slug)
                }
            }
            .padding(10)
        }
        .frame(width: 300, height: 360)
        .background(MacTheme.surfaceHi)
    }

    private func scopeRow(title: String, slug: String?) -> some View {
        Button {
            scopeSlug = slug
            scopeTitle = slug == nil ? nil : title
            showScopePicker = false
            Track.event("book_scoped", ["slug": slug ?? "all", "from": "ask"])
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 12))
                    .foregroundColor(scopeSlug == slug ? MacTheme.ink : MacTheme.inkSoft)
                    .lineLimit(1)
                Spacer()
                if scopeSlug == slug {
                    Circle().fill(MacTheme.accent).frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func pill(_ label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(MacTheme.mono(10))
                .foregroundColor(active ? MacTheme.ink : MacTheme.inkSoft)
                .padding(.horizontal, 11).padding(.vertical, 5)
                .overlay(Capsule().stroke(active ? MacTheme.accent.opacity(0.55) : MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
    }

    private func setDepth(_ newDepth: AskDepth) {
        guard depth != newDepth else { return }
        depth = newDepth
        Track.event("mode_switched", ["to": newDepth.rawValue])
    }

    private func send() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        query = ""
        let started = Date()
        chat.ask(text, depth: depth, bookSlug: scopeSlug, extractive: quotes)
        Track.event("query_submitted", ["depth": depth.rawValue, "scope": scopeSlug ?? "all"])
        // Client-side elapsed for the summary line: stamped when the streaming
        // message flips to done.
        Task { [started] in
            while let last = chat.messages.last, last.role == .assistant, last.status == .streaming {
                try? await Task.sleep(nanoseconds: 200_000_000)
            }
            if let last = chat.messages.last, last.role == .assistant {
                elapsedByMessage[last.id] = Int(Date().timeIntervalSince(started) * 1000)
                persistThread(lastAssistant: last)
                if last.status == .done {
                    relatedByMessage[last.id] = (try? await KGClient.shared
                        .relatedConcepts(query: String(text.prefix(240)), limit: 6)) ?? []
                }
            }
        }
    }

    /// The iOS Ask tab's upsert behavior, ported: finished threads persist so
    /// History (and the sidebar recents) have something real to show.
    private func persistThread(lastAssistant: Message) {
        guard lastAssistant.status == .done,
              let firstQuestion = chat.messages.first(where: { $0.role == .user })?.text else { return }
        let turns = chat.messages.map { message in
            SavedTurn(role: message.role == .user ? "user" : "assistant",
                      text: message.text,
                      citation: message.citations.first?.label,
                      citeChunkId: message.citations.first?.chunkId)
        }
        history.upsert(id: chat.threadId,
                       title: String(firstQuestion.prefix(90)),
                       turns: turns,
                       citeCount: lastAssistant.citations.count,
                       depth: lastAssistant.steps.isEmpty ? "fast" : "agent")
    }
}

/// Minimal wrapping layout for citation chips (Layout protocol, macOS 13+).
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 600
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > width, x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: .unspecified)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
