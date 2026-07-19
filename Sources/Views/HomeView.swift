import SwiftUI

/// Feature 3 — Ask → Answer, backend-wired. Claude-style hero + the KG
/// instrument composer (scope + depth + send); a sent question streams a real
/// grounded answer from the backend with (Book, p.N) citation chips. Errors are
/// named with a retry. No backend reachable → an honest, named banner.
struct HomeView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LibraryStore.self) private var lib
    @Environment(HistoryStore.self) private var history
    @Environment(BooksStore.self) private var booksStore
    @Environment(ReadingProgressStore.self) private var progress
    @Environment(AskRouter.self) private var router

    @State private var savedIds: Set<UUID> = []
    @State private var speech = SpeechService()
    @State private var chat = ChatModel()
    @State private var query = ""
    @State private var scopeSlug: String? = nil
    @State private var depth: AskDepth = .fast
    @State private var quoteMode = false   // F4 — extractive verbatim answers
    @State private var settingsOpen = false
    @State private var openCite: Cite?
    @State private var sourcesSheet: SourcesPayload?   // "view all sources" → slide-up sheet
    @State private var openReaderBook: Book?       // resume card → in-app reader
    @State private var lastLoggedHomeState: String?  // impression latch (HomeView is a persistent tab)
    @State private var threadDirty = false   // true once the user adds a turn → persist; a bare resume must NOT re-save (it would degrade the saved cite-count/depth)
    @State private var trainMemory = true    // refine dock — train-memory toggle (default on, per design)
    @State private var keptThread = false    // refine dock — "Keep" confirmation for the latest answer
    @ScaledMetric private var spineHeight: CGFloat = 58   // book spine tracks Dynamic Type
    @FocusState private var composerFocused: Bool

    private let suggestions = ["How does RAG differ from fine-tuning?", "What is hybrid search?",
                               "What is chain-of-verification?", "Perlin noise, simply"]

    // nil until the book manifest loads — copy drops the count rather than
    // flashing a stale hardcoded one.
    private var bookCount: Int? { booksStore.books.isEmpty ? nil : booksStore.books.count }
    private var scopeLabel: String {
        guard let s = scopeSlug else { return bookCount.map { "all \($0) books" } ?? "all books" }
        return booksStore.books.first { $0.slug == s }?.title ?? s
    }

    var body: some View {
        ZStack {
            // Tap-outside-to-dismiss rides the bg layer (behind content) so it
            // can't steal taps from chips / citations / composer controls.
            p.bg.ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture {
                    if composerFocused {
                        composerFocused = false
                        Track.event("keyboard_dismissed", ["method": "tap_outside"])
                    }
                }
            VStack(spacing: 0) {
                topBar
                if chat.messages.isEmpty { homeContent } else { thread }
            }
        }
        .safeAreaInset(edge: .bottom) { composer }
        .sheet(isPresented: $settingsOpen) { SettingsView() }
        .sheet(item: $openCite) { ReadingView(cite: $0) }
        .sheet(item: $sourcesSheet) { SourcesSheet(cites: $0.cites) }
        .sheet(item: $openReaderBook) { BookReaderView(book: $0) }
        .onChange(of: chat.messages.count) { persistThread() }
        .onChange(of: chat.messages.last?.status) { persistThread() }
        .onChange(of: speech.transcript) { if !speech.transcript.isEmpty { query = speech.transcript } }
        .onChange(of: router.pending?.id) { consumeAsk() }
        .onChange(of: router.resumeThread?.id) { consumeResume() }
        .task { await booksStore.loadIfNeeded() }
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-seedThread"), chat.messages.isEmpty {
                chat.messages = [
                    Message(role: .user, text: "What is reflexive retrieval?", status: .done),
                    Message(role: .assistant,
                        text: "Reflexive retrieval re-checks weak evidence: when the first pass scores poorly, the system diagnoses why, re-retrieves against a refined query, and re-grades — keeping the new context only if it actually improves on what it replaced.",
                        citations: [
                            Cite(n: 1, book: "ai-engineering", bookTitle: "AI Engineering", page: 980, pageStart: nil,
                                 auditStatus: "verbatim", chunkId: 6158, snippet: "The reader critiques its own retrieved context and re-queries when the grounding is weak.",
                                 heading: "Chapter 10. AI Engineering Architecture and User Feedback"),
                            Cite(n: 2, book: "ai-engineering", bookTitle: "AI Engineering", page: 513, pageStart: nil,
                                 auditStatus: "paraphrase", chunkId: 6064, snippet: "The retrieve-then-generate pattern grades each retrieved chunk before it is read.",
                                 heading: "Chapter 6. RAG and Agents"),
                            Cite(n: 3, book: "building-applications-with-ai-agents", bookTitle: "Building Apps w/ AI Agents", page: 143, pageStart: nil,
                                 auditStatus: "unverified", chunkId: 27632, snippet: "Efficient retrieval mechanisms quickly identify passages relevant to the query."),
                        ],
                        status: .done,
                        signals: [
                            AnswerSignal(kind: .intent, detail: "definition · 75%"),
                            AnswerSignal(kind: .retrieval, detail: "8 chunks · 1686 context tokens"),
                            AnswerSignal(kind: .grounding, detail: "high · cites valid"),
                            AnswerSignal(kind: .faithfulness, detail: "faithful"),
                            AnswerSignal(kind: .verification, detail: "CoVe skipped — faithfulness verdict was faithful"),
                            AnswerSignal(kind: .model, detail: "claude-sonnet-5 · 15.7s"),
                        ]),
                ]
            }
            // Seed a populated "Continue first" home (reading position + recent
            // answers) so the redesign can be screenshot-verified without a manual
            // read/ask session. Seeds once; leaves chat empty so the home shows.
            if ProcessInfo.processInfo.arguments.contains("-seedHome") {
                if progress.inProgressSlugs().isEmpty {
                    progress.mark(slug: "ai-engineering", chunkId: 812, index: 640, page: 508, heading: "Chapter 6. RAG and Agents")
                }
                if history.threads.isEmpty {
                    history.upsert(id: UUID(), title: "What does the corpus say about chunking?",
                        turns: [SavedTurn(role: "user", text: "What does the corpus say about chunking?"),
                                SavedTurn(role: "assistant", text: "Chunking trades recall against precision; smaller chunks raise precision but fragment context.", citation: "AI Engineering, p.211")],
                        citeCount: 6, depth: "agent")
                    history.upsert(id: UUID(), title: "Explain contextual retrieval",
                        turns: [SavedTurn(role: "user", text: "Explain contextual retrieval"),
                                SavedTurn(role: "assistant", text: "Contextual retrieval prepends a short, chunk-specific context before embedding so retrieval keeps document grounding.", citation: "AI Engineering, p.198")],
                        citeCount: 5, depth: "agent")
                    history.upsert(id: UUID(), title: "What is reflexive retrieval?",
                        turns: [SavedTurn(role: "user", text: "What is reflexive retrieval?"),
                                SavedTurn(role: "assistant", text: "Reflexive retrieval re-checks weak evidence: diagnose, re-retrieve, re-grade, keep only if improved.", citation: "AI Engineering, p.273")],
                        citeCount: 3, depth: "fast")
                }
            }
            #endif
        }
    }

    // ── Top chrome ────────────────────────────────────────────────────────────
    private var topBar: some View {
        HStack {
            circleButton { settingsOpen = true; Track.event("settings_opened") } label: {
                Image(systemName: "gearshape").font(.system(size: 17)).foregroundStyle(p.ink)
            }
            .accessibilityLabel("Settings")
            Spacer()
            circleButton {
                guard !chat.messages.isEmpty else { return }
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { chat.reset() }
                query = ""; threadDirty = false; Track.event("new_chat_started")
            } label: {
                Image(systemName: "square.and.pencil").font(.system(size: 17))
                    .foregroundStyle(chat.messages.isEmpty ? p.inkMuted : p.ink)
            }
            .accessibilityLabel("New chat")
        }
        .padding(.horizontal, 18).padding(.top, 6)
    }

    private func circleButton<L: View>(_ action: @escaping () -> Void, @ViewBuilder label: () -> L) -> some View {
        Button(action: action) { label().frame(width: 44, height: 44).contentShape(Circle()) }
            .kgGlass(KGRadius.circle, p).clipShape(Circle())
    }

    // ── Home (no active thread) ───────────────────────────────────────────────
    // "Continue first" (the chosen direction): resume where you left off + a recent-
    // answers timeline. A first-run user with no position and no history sees the
    // onboarding hero instead, so the screen is never an empty worklist
    // (Designing Interfaces p.313/96 — instant value, never a blank state).
    @ViewBuilder private var homeContent: some View {
        if resumeBook != nil || !history.threads.isEmpty { continueFirstHome }
        else { onboardingHome }
    }

    /// Most-recently-read book that we can resolve a title for (nil until the shelf
    /// loads from /healthz, or when nothing is in progress).
    private var resumeBook: Book? {
        guard let slug = progress.inProgressSlugs().first else { return nil }
        return booksStore.books.first { $0.slug == slug }
    }

    private var recentThreads: [SavedThread] { Array(history.threads.prefix(3)) }   // always at most 3 (per design)

    // ── Continue first ────────────────────────────────────────────────────────
    private var continueFirstHome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                Text(greeting).font(.kgGreeting).foregroundStyle(p.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 10)
                if let book = resumeBook { continueSection(book) }
                if !recentThreads.isEmpty { recentSection }
            }
            .padding(.horizontal, 20).padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .onTapGesture { if composerFocused { composerFocused = false; Track.event("keyboard_dismissed", ["method": "tap_home"]) } }
        .onAppear { logHomeStateIfChanged("continue") }
    }

    /// Fire one `home_state_shown` per state per session — NOT on every Ask-tab
    /// re-selection (HomeView is the persistent center tab, so a bare .onAppear
    /// re-fires on every return and would inflate the impression denominator).
    private func logHomeStateIfChanged(_ state: String) {
        guard lastLoggedHomeState != state else { return }
        lastLoggedHomeState = state
        Track.event("home_state_shown", ["state": state])
    }

    private func eyebrow(_ s: String) -> some View {
        Text(s).font(.kgMonoTiny).tracking(1.4).foregroundStyle(p.inkMuted)
            .accessibilityAddTraits(.isHeader)
    }

    /// Resume card — restores the saved chunk + page silently (Designing Interfaces
    /// p.58 reentrance / p.1118 resumable marker). Spine + honest page/percent; tap
    /// reopens the reader at that position.
    private func continueSection(_ book: Book) -> some View {
        let mark = progress.resume(slug: book.slug)
        let pct = progress.progress(slug: book.slug, total: book.chunkCount) ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            eyebrow("CONTINUE READING")
            Button {
                openReaderBook = book
                Track.event("home_continue_reading_tapped", ["slug": book.slug, "pct": "\(Int(pct * 100))"])
            } label: {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous).fill(p.accent.opacity(0.92))
                        .frame(width: 44, height: spineHeight)
                        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(book.title).font(.kgBody).foregroundStyle(p.ink).lineLimit(1)
                                Text(positionLabel(mark, book)).font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                            Spacer(minLength: 8)
                            Text("~\(Int(pct * 100))%").font(.kgMonoSmall).foregroundStyle(p.accent)
                        }
                        progressBar(pct)
                    }
                }
                .padding(16)
                .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Continue reading \(book.title), \(Int(pct * 100)) percent")
        }
    }

    private func progressBar(_ pct: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(p.surfaceHi).frame(height: 4)
                Capsule().fill(p.accent).frame(width: max(4, geo.size.width * pct), height: 4)
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }

    /// Honest position: page when the mark captured one, else passage-of-total. No
    /// chapter — the corpus carries no heading data (see BookReaderView).
    private func positionLabel(_ mark: ReadingMark?, _ book: Book) -> String {
        guard let mark else { return "Tap to start" }
        let chapter = mark.heading.flatMap(chapterShort)
        let page = mark.page.map { "p.\($0)" }
        let parts = [chapter, page].compactMap { $0 }
        if !parts.isEmpty { return parts.joined(separator: " · ") }
        if let total = book.chunkCount { return "passage \(mark.index + 1) of \(total)" }
        return "passage \(mark.index + 1)"
    }

    /// "Chapter 6. RAG and Agents" → "Chapter 6" (compact for the resume card).
    private func chapterShort(_ h: String) -> String? {
        guard !h.isEmpty else { return nil }
        if let r = h.range(of: #"^Chapter \d+"#, options: .regularExpression) { return String(h[r]) }
        return h
    }

    // ── Recent answers (timeline) ─────────────────────────────────────────────
    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            eyebrow("RECENT ANSWERS").padding(.bottom, 6)
            ForEach(recentThreads) { t in
                Button {
                    router.resume(t)
                    Track.event("home_recent_answer_tapped", ["turns": "\(t.turns.count)"])
                } label: { recentRow(t) }
                .buttonStyle(.plain)
                .accessibilityLabel("Reopen: \(t.title), \(metaLine(t)), \(shortTime(t.savedAt))")
            }
        }
    }

    private func recentRow(_ t: SavedThread) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(t.title).font(.kgBody).foregroundStyle(p.ink).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(shortTime(t.savedAt)).font(.kgMonoTiny).foregroundStyle(p.inkMuted)
            }
            Text(metaLine(t)).font(.kgMonoTiny).foregroundStyle(p.inkMuted)
        }
        .padding(.vertical, 13)
        .overlay(alignment: .bottom) { Rectangle().fill(p.edge).frame(height: 1) }
        .contentShape(Rectangle())
    }

    /// "3 cites · fast" for instrumented threads; an honest turn count for threads
    /// saved before that metadata existed.
    private func metaLine(_ t: SavedThread) -> String {
        if let n = t.citeCount {
            let cites = "\(n) cite\(n == 1 ? "" : "s")"
            if let d = t.depth { return "\(cites) · \(d)" }
            return cites
        }
        return "\(t.turns.count) turn\(t.turns.count == 1 ? "" : "s")"
    }

    /// Glanceable stamp: today → time, this week → weekday, older → month/day.
    private func shortTime(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return date.formatted(.dateTime.hour().minute()) }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: Date())).day ?? 0
        if days < 7 { return date.formatted(.dateTime.weekday(.abbreviated)) }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    // ── Onboarding (first run — no position, no history) ──────────────────────
    private var onboardingHome: some View {
        VStack(spacing: 18) {
            Spacer()
            AscentMark().frame(width: 46, height: 46)
            Text(greeting).font(.kgGreeting).foregroundStyle(p.ink).multilineTextAlignment(.center)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) { ForEach(suggestions, id: \.self) { suggestionChip($0) } }
                    .padding(.horizontal, 18)
            }
            .padding(.top, 6)
            dailyConceptCard
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .onAppear { logHomeStateIfChanged("onboarding") }
    }

    /// Featured actionable content on the empty home — instant value, not a blank
    /// state (Designing Interfaces p.313/96); a date-stable external trigger
    /// (Hooked p.31) applied for learning. Tap → ask the graph about it.
    private var dailyConceptCard: some View {
        let concept = DailyConcept.today()
        return Button {
            Track.event("daily_concept_tapped", ["concept": concept])
            ask("What is \(concept)?", source: "daily_concept")
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "sparkle").font(.system(size: 14)).foregroundStyle(p.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("CONCEPT OF THE DAY").font(.system(.caption2).weight(.bold)).tracking(0.6).foregroundStyle(p.inkMuted)
                    Text(concept).font(.kgBody).foregroundStyle(p.ink).lineLimit(1)
                }
                Spacer()
                Image(systemName: "arrow.right.circle.fill").font(.system(size: 18)).foregroundStyle(p.accent)
            }
            .padding(14)
            .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.accent.opacity(0.4), lineWidth: 1))
            .padding(.horizontal, 18)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Concept of the day: \(concept)")
    }

    private func suggestionChip(_ s: String) -> some View {
        Button {
            Track.event("home_suggestion_tapped", ["suggestion_len": "\(s.count)"])
            ask(s, source: "chip")
        } label: {
            Text(s).font(.kgChip).foregroundStyle(p.inkSoft)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .background(p.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
        }
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return Greeting.line(hour: h, name: KGStore.get("profile.name"))
    }

    // ── Thread ────────────────────────────────────────────────────────────────
    private var thread: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(chat.messages) { m in bubble(m).id(m.id) }
                    if let last = chat.messages.last, last.role == .assistant, last.status == .done, !last.text.isEmpty {
                        RefineDock(trainMemory: $trainMemory, kept: keptThread,
                                   onRefine: { refine($0) }, onKeep: { keepAnswer() }, onDownvote: { downvoteAnswer() })
                            .id("refine-dock")
                    }
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onTapGesture { if composerFocused { composerFocused = false; Track.event("keyboard_dismissed", ["method": "tap_thread"]) } }
            .onChange(of: chat.messages.count) { scrollToEnd(proxy) }
            .onChange(of: chat.messages.last?.text) { scrollToEnd(proxy) }
        }
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        guard let last = chat.messages.last else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { proxy.scrollTo(last.id, anchor: .bottom) }
    }

    @ViewBuilder private func bubble(_ m: Message) -> some View {
        switch m.role {
        case .user:
            HStack { Spacer(minLength: 40)
                Text(m.text).font(.kgBody).foregroundStyle(p.bg)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(p.accent, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
            }
        case .assistant:
            assistantBubble(m)
        }
    }

    @ViewBuilder private func assistantBubble(_ m: Message) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if m.status == .error {
                Label(m.errorTitle ?? "Error", systemImage: "exclamationmark.triangle")
                    .font(.kgChip).foregroundStyle(p.warn)
                Text(m.text).font(.kgCaption).foregroundStyle(p.inkSoft).lineSpacing(3)
                Button { chat.retry(depth: depth, bookSlug: scopeSlug) } label: {
                    Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(p.accentSoft, in: Capsule())
                }
            } else {
                if !m.steps.isEmpty {
                    stepLedger(m.steps, running: m.status == .streaming)        // agent
                } else if let phase = m.phase {
                    phasePill(phase)                                            // fast
                } else if m.text.isEmpty && m.status == .streaming {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(p.accent)
                        Text("Searching the graph…").font(.kgCaption).foregroundStyle(p.inkMuted)
                    }
                }
                if !m.text.isEmpty {
                    Text(m.text + (m.status == .streaming && m.steps.isEmpty ? " ▍" : ""))
                        .font(.kgBody).foregroundStyle(p.ink).lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
                if !m.citations.isEmpty {
                    SourceCards(cites: m.citations,
                                onOpen: { c in openCite = c; Track.event("source_card_tapped", ["page": c.pageNumber.map(String.init) ?? ""]) },
                                onShowAll: { sourcesSheet = SourcesPayload(cites: m.citations); Track.event("sources_sheet_opened", ["cites": "\(m.citations.count)"]) })
                }
                // F3 — transparency drawer (sibling of the ledger, fast-path signals only)
                if !m.signals.isEmpty {
                    AnswerDetails(signals: m.signals)
                }
                if m.status == .done && !m.text.isEmpty {
                    HStack(spacing: 16) {
                        Button {
                            guard !savedIds.contains(m.id) else { return }
                            lib.save(SavedItem(kind: .answer, title: String(m.text.prefix(48)),
                                               body: m.text, citation: m.citations.first?.label))
                            savedIds.insert(m.id)
                        } label: {
                            Label(savedIds.contains(m.id) ? "Saved" : "Save",
                                  systemImage: savedIds.contains(m.id) ? "bookmark.fill" : "bookmark")
                                .font(.kgChip).foregroundStyle(p.accent)
                        }
                        ShareLink(item: ShareText.compose(m.text, citation: m.citations.first?.label)) {
                            Label("Share", systemImage: "square.and.arrow.up").font(.kgChip).foregroundStyle(p.accent)
                        }
                        .simultaneousGesture(TapGesture().onEnded { Track.event("shared", ["kind": "answer_live"]) })
                    }
                    .padding(.top, 2)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    // ── Agent step ledger (live) ──────────────────────────────────────────────
    @ViewBuilder private func stepLedger(_ steps: [AgentStep], running: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "point.3.connected.trianglepath.dotted").font(.system(size: 12))
                Text(running ? "agent · running" : "agent · done").font(.kgMonoSmall)
            }
            .foregroundStyle(p.accent)
            ForEach(steps) { s in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: stepIcon(s)).font(.system(size: 13))
                        .foregroundStyle(s.ok == false ? p.warn : (s.kind == .rescue ? p.secondary : p.inkSoft))
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(s.label + (s.ok == false ? " · not useful" : "")).font(.kgChip).foregroundStyle(p.ink)
                            Spacer()
                            if let ms = s.elapsedMs {
                                Text(fmtMs(ms)).font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                        }
                        if let d = s.detail, !d.isEmpty {
                            Text(d).font(.kgCaption).foregroundStyle(p.inkMuted).lineLimit(2)
                        }
                    }
                }
            }
            if running {
                HStack(spacing: 8) { ProgressView().controlSize(.small).tint(p.accent); Text("working…").font(.kgCaption).foregroundStyle(p.inkMuted) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(p.surfaceHi, in: RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    private func stepIcon(_ s: AgentStep) -> String {
        switch s.kind {
        case .plan: return "list.bullet.clipboard"
        case .think: return "brain"
        case .retrieve: return "magnifyingglass"
        case .observe: return "eye"
        case .grade: return s.ok == false ? "exclamationmark.triangle" : "checkmark.seal"
        case .rescue: return "arrow.triangle.2.circlepath"
        case .synthesize: return "sparkles"
        case .done: return "checkmark.circle"
        }
    }

    private func fmtMs(_ ms: Int) -> String {
        ms < 1000 ? "\(ms)ms" : String(format: "%.1fs", Double(ms) / 1000)
    }

    // ── Fast phase pill (truthful: retrieve → synthesize → verify) ────────────
    private func phasePill(_ phase: FastPhase) -> some View {
        let order: [FastPhase] = [.retrieve, .synthesize, .verify]
        let names = ["retrieve", "synthesize", "verify"]
        let idx = order.firstIndex(of: phase) ?? 0
        return HStack(spacing: 6) {
            ForEach(Array(names.enumerated()), id: \.offset) { i, name in
                if i > 0 { Image(systemName: "chevron.right").font(.system(size: 9)).foregroundStyle(p.inkMuted) }
                HStack(spacing: 4) {
                    if i == idx { ProgressView().controlSize(.mini).tint(p.accent) }
                    else if i < idx { Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)) }
                    Text(name).font(.system(.caption, design: .monospaced).weight(i == idx ? .semibold : .regular))
                }
                .foregroundStyle(i == idx ? p.accent : (i < idx ? p.inkSoft : p.inkMuted))
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(p.surfaceHi, in: Capsule())
    }

    // ── Composer — scope · depth · send ───────────────────────────────────────
    private var composer: some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .topLeading) {
                if query.isEmpty {
                    Text(bookCount.map { "Ask the \($0)-book graph…" } ?? "Ask the graph…").font(.kgMono).foregroundStyle(p.inkMuted)
                }
                TextField("", text: $query, axis: .vertical)
                    .font(.kgMono).foregroundStyle(p.ink).tint(p.accent)
                    .lineLimit(1...5).focused($composerFocused)
                    .accessibilityLabel("Ask the knowledge graph")
                    .accessibilityIdentifier("composerField")
                    .onSubmit { send() }
            }
            HStack(spacing: 8) {
                scopePill
                depthPill
                quotePill
                Spacer(minLength: 2)
                micButton
                sendButton
            }
        }
        .padding(14)
        .kgGlass(KGRadius.composer, p)
        .clipShape(RoundedRectangle(cornerRadius: KGRadius.composer, style: .continuous))
        .padding(.horizontal, 16).padding(.bottom, 6)
    }

    private var scopePill: some View {
        Menu {
            Button("All books") { scopeSlug = nil }
            Divider()
            ForEach(booksStore.byTitle) { b in Button(b.title) { scopeSlug = b.slug } }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "scope").font(.system(size: 13))
                Text(scopeLabel).font(.kgMonoSmall).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 11))
            }
            .foregroundStyle(p.inkSoft)
            .padding(.horizontal, 12).frame(minHeight: 40)
            .background(p.surfaceHi, in: Capsule())
            .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
        }
        .accessibilityLabel("Scope: \(scopeLabel)")
    }

    private var depthPill: some View {
        Button {
            depth = depth == .fast ? .agent : .fast
            // F4 mutual exclusion — quote mode is a /rag flag; agent depth turns it off.
            if depth == .agent { quoteMode = false }
            Track.event("depth_toggled", ["depth": depth.rawValue])
        } label: {
            Text(depth.rawValue).font(.kgMonoSmall).foregroundStyle(p.inkSoft)
                .padding(.horizontal, 13).frame(minHeight: 40)
                .background(p.surfaceHi, in: Capsule())
                .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
        }
        .accessibilityLabel("Depth: \(depth.rawValue), tap to toggle")
    }

    /// F4 — quote-only (extractive) mode: verbatim source spans, zero synthesis.
    /// Icon-only 40pt instrument (three labeled pills overflow 390pt — verified
    /// in-sim); state = outlined vs SOLID-FILL capsule (shape cue, not color
    /// alone) + the spoken on/off in the accessibility label.
    private var quotePill: some View {
        Button {
            quoteMode.toggle()
            // Extractive rides /rag only — turning it on visibly forces fast depth.
            if quoteMode && depth == .agent { depth = .fast }
            Track.event("quote_mode_toggled", ["on": quoteMode ? "1" : "0"])
        } label: {
            Image(systemName: "text.quote").font(.system(size: 14, weight: .medium))
                .foregroundStyle(quoteMode ? p.bg : p.inkSoft)
                .frame(width: 40, height: 40)
                .background(quoteMode ? AnyShapeStyle(p.accent) : AnyShapeStyle(p.surfaceHi), in: Capsule())
                .overlay(Capsule().strokeBorder(quoteMode ? Color.clear : p.edge, lineWidth: 1))
        }
        .accessibilityLabel("Quote-only mode \(quoteMode ? "on" : "off"), tap to toggle")
    }

    private var micButton: some View {
        Button {
            Track.event("voice_dictation_toggled")
            speech.toggle()
        } label: {
            Image(systemName: speech.listening ? "mic.fill" : "mic")
                .font(.system(size: 17))
                .foregroundStyle(speech.listening ? p.accent : p.inkSoft)
                .frame(width: 40, height: 40)
        }
        .accessibilityLabel(speech.listening ? "Stop dictation" : "Dictate")
    }

    private var sendButton: some View {
        let ready = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return Button { send() } label: {
            Image(systemName: "arrow.up").font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ready ? p.bg : p.inkMuted)
                .frame(width: 44, height: 44)
                .background(ready ? p.accent : p.surfaceHi, in: Circle())
        }
        .disabled(!ready)
        .accessibilityLabel("Send")
        .accessibilityIdentifier("sendButton")
    }

    private func send() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        ask(text, source: "composer")
        query = ""
        composerFocused = false
    }

    private func ask(_ text: String, source: String) {
        threadDirty = true   // a real user turn → this thread may now be persisted
        Track.event("query_submitted", [
            "source": source, "len_bucket": bucket(text.count),
            "scope": scopeSlug == nil ? "all" : "book", "depth": depth.rawValue,
            "quotes": quoteMode ? "1" : "0",
        ])
        chat.ask(text, depth: depth, bookSlug: scopeSlug, extractive: quoteMode)
    }

    /// Consume a cross-tab "ask about this passage" intent: set the book scope,
    /// run it, then clear the router async so every observer sees the change first.
    private func consumeAsk() {
        guard let req = router.pending else { return }
        scopeSlug = req.bookSlug
        ask(req.query, source: "passage")
        query = ""
        composerFocused = false
        Task { @MainActor in router.pending = nil }
    }

    /// Reopen a saved thread as the live chat to continue it (home Recent rows +
    /// the History tab). Clears the router async so RootTabView's tab switch lands first.
    private func consumeResume() {
        guard let thread = router.resumeThread else { return }
        chat.resume(thread)
        threadDirty = false   // loading is not editing — don't let the resume's onChange re-persist (degrades cites/depth)
        query = ""
        composerFocused = false
        Track.event("thread_resumed", ["turns": "\(thread.turns.count)"])
        Task { @MainActor in router.resumeThread = nil }
    }

    private func bucket(_ n: Int) -> String { n < 20 ? "xs" : n < 60 ? "s" : n < 140 ? "m" : "l" }

    // ── Refine + feedback (post-answer dock) ──────────────────────────────────
    /// Re-run the answer in place. The composer sends no history, so a refine
    /// re-sends the ORIGINAL question + a modifier; "go deeper" runs at agent depth
    /// WITHOUT mutating the composer's depth pill.
    private func refine(_ kind: RefineKind) {
        guard let lastQ = chat.messages.last(where: { $0.role == .user })?.text else { return }
        let text: String
        let d: AskDepth
        switch kind {
        case .concise:  (text, d) = ("\(lastQ)\n\n(Answer more concisely.)", depth)
        case .evidence: (text, d) = ("\(lastQ)\n\n(Give more supporting evidence and cite more sources.)", depth)
        case .deeper:   (text, d) = (lastQ, .agent)
        }
        keptThread = false
        threadDirty = true
        Track.event("answer_refined", ["kind": kind.rawValue, "depth": d.rawValue])
        chat.ask(text, depth: d, bookSlug: scopeSlug)
        composerFocused = false
    }

    /// Keep the latest answer: positive feedback + (if Train memory is on) persist
    /// it as a recallable lesson (ADR-069). Best-effort — the event fires regardless.
    private func keepAnswer() {
        guard let a = chat.messages.last(where: { $0.role == .assistant && $0.status == .done }) else { return }
        let q = chat.messages.first(where: { $0.role == .user })?.text ?? "Conversation"
        keptThread = true
        Track.event("answer_kept", ["train_memory": trainMemory ? "1" : "0", "cites": "\(a.citations.count)"])
        let tid = chat.threadId.uuidString
        let mode = a.steps.isEmpty ? "fast" : "agent"
        // F6 — thumbs-up lands in the backend feedback table (independent of
        // Train memory: feedback is telemetry, the lesson is opt-in curation).
        let lastQ = chat.messages.last(where: { $0.role == .user })?.text ?? q
        Task { try? await KGClient.shared.sendFeedback(kind: "answer", rating: 1, query: lastQ,
                                                       answer: a.text, mode: mode, threadId: tid) }
        guard trainMemory else { return }
        Task { try? await KGClient.shared.saveLesson(threadId: tid, question: q, answer: a.text, citations: a.citations, mode: mode) }
    }

    private func downvoteAnswer() {
        keptThread = false
        Track.event("answer_downvoted")
        // F6 — the negative signal is the valuable one: the backend can distill
        // a reflexion lesson from it (KG_REFLEXION_ON_FEEDBACK).
        guard let a = chat.messages.last(where: { $0.role == .assistant && $0.status == .done }) else { return }
        let lastQ = chat.messages.last(where: { $0.role == .user })?.text ?? "Conversation"
        let mode = a.steps.isEmpty ? "fast" : "agent"
        Task { try? await KGClient.shared.sendFeedback(kind: "answer", rating: -1, query: lastQ,
                                                       answer: a.text, mode: mode, threadId: chat.threadId.uuidString) }
    }

    /// Persist the live thread to History (upsert by threadId; skips streaming/empty).
    private func persistThread() {
        guard threadDirty else { return }   // only write on real user activity; a bare resume must not re-save
        let turns: [SavedTurn] = chat.messages.compactMap { m in
            guard !m.text.isEmpty, m.status != .streaming else { return nil }
            return SavedTurn(role: m.role == .user ? "user" : "assistant", text: m.text,
                             citation: m.citations.first?.label, citeChunkId: m.citations.first?.chunkId)
        }
        let title = chat.messages.first(where: { $0.role == .user })?.text ?? "Conversation"
        // The latest finished answer's cite count + path (agent runs build a step
        // ledger; fast does not) — surfaced on the home recent-answers timeline.
        let lastAnswer = chat.messages.last { $0.role == .assistant && $0.status != .streaming }
        let citeCount = lastAnswer.map { $0.citations.count }
        let depthUsed = lastAnswer.map { $0.steps.isEmpty ? "fast" : "agent" }
        history.upsert(id: chat.threadId, title: String(title.prefix(60)), turns: turns,
                       citeCount: citeCount, depth: depthUsed)
    }

}
