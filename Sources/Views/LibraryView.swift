import SwiftUI

/// Library tab — two collections: BOOKS (all 43, grouped by community/domain) and
/// SAVED (your kept answers + clipped passages, persisted). Segmented so each is
/// distinct (Designing Interfaces p.467 sectioning; p.285 grouped navigation).
struct LibraryView: View {
    @Environment(\.kgPalette) private var p
    @Environment(LibraryStore.self) private var lib
    @Environment(BooksStore.self) private var booksStore
    @Environment(ReadingProgressStore.self) private var rp
    @Environment(AskRouter.self) private var router
    @State private var seg = 0   // 0 = Books, 1 = Saved
    @State private var openCite: Cite?
    @State private var openAnswer: SavedItem?
    @State private var openBook: Book?
    @State private var openReaderBook: Book?
    @State private var openNote: SavedItem?
    // F9 — remote lessons/recipes (read side of the memory Keep writes into).
    @State private var lessons: [Lesson] = []
    @State private var lessonsFailed = false
    @State private var openLesson: Lesson?

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                Picker("", selection: $seg) {
                    Text("Books").tag(0)
                    Text("Saved").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)

                if seg == 0 { booksView } else { savedView }
            }
        }
        .sheet(item: $openCite) { ReadingView(cite: $0) }
        .sheet(item: $openAnswer) { SavedAnswerView(item: $0) }
        .sheet(item: $openBook) { BookDetailView(book: $0) }
        .sheet(item: $openReaderBook) { BookReaderView(book: $0) }
        .sheet(item: $openNote) { NoteEditorView(item: $0) }
        // An ask-about-passage intent dismisses the reading sheets so the user
        // lands on the Ask tab (clearing openBook cascades to its child reader).
        .onChange(of: router.pending?.id) { _, newId in
            if newId != nil { openBook = nil; openReaderBook = nil }
        }
        .sheet(item: $openLesson) { LessonDetailView(lesson: $0) }
        .task { await booksStore.loadIfNeeded() }
        .task { await loadLessons() }
        .onChange(of: seg) { Track.event("library_segment_changed", ["seg": seg == 0 ? "books" : "saved"]) }
    }

    private func loadLessons() async {
        lessonsFailed = false
        do { lessons = try await KGClient.shared.lessons() } catch { lessonsFailed = true }
    }

    // ── Books, grouped by community ───────────────────────────────────────────
    @ViewBuilder private var booksView: some View {
        if booksStore.books.isEmpty {
            if booksStore.failed {
                // Named error + retry, NOT an endless spinner (Designing Interfaces
                // p.796/799 — a stateless spinner can't say what went wrong; PME p.116
                // — give context + an action). The likely cause is an unreachable graph.
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark").font(.system(size: 30)).foregroundStyle(p.warn)
                    Text("Couldn't load the shelf").font(.kgTitle).foregroundStyle(p.ink)
                    Text("The graph is unreachable. Check the connection under Settings → Graph connection, then retry.")
                        .font(.kgCaption).foregroundStyle(p.inkSoft).multilineTextAlignment(.center).frame(maxWidth: 280)
                    Button {
                        Track.event("books_shelf_retry")
                        Task { await booksStore.retry() }
                    } label: {
                        Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                            .padding(.horizontal, 16).padding(.vertical, 8).background(p.accentSoft, in: Capsule())
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
            } else {
                VStack(spacing: 10) { ProgressView().tint(p.accent); Text("Loading the shelf…").font(.kgCaption).foregroundStyle(p.inkMuted) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    continueReading
                    ForEach(booksStore.grouped, id: \.domain) { group in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Circle().fill(p.accent).frame(width: 7, height: 7)
                                Text(KGDomain.name(group.domain).uppercased())
                                    .font(.system(.caption2).weight(.bold)).tracking(0.6).foregroundStyle(p.inkSoft)
                                Text("\(group.books.count)").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                            ForEach(group.books) { book in
                                Button { openBook = book; Track.event("book_opened", ["slug": book.slug, "domain": book.domain ?? ""]) } label: {
                                    bookRow(book)
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
            }
        }
    }

    // ── Continue reading (resume shelf) — Designing Interfaces p.58 reentrance ──
    @ViewBuilder private var continueReading: some View {
        let inProg = rp.inProgressSlugs().compactMap { slug in booksStore.books.first { $0.slug == slug } }.prefix(6)
        if !inProg.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle().fill(p.accent).frame(width: 7, height: 7)
                    Text("CONTINUE READING").font(.system(.caption2).weight(.bold)).tracking(0.6).foregroundStyle(p.inkSoft)
                }
                ForEach(Array(inProg), id: \.slug) { book in
                    Button {
                        openReaderBook = book
                        Track.event("continue_reading_tapped", ["slug": book.slug])
                    } label: { continueRow(book) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Continue reading \(book.title)")
                }
            }
        }
    }

    private func continueRow(_ book: Book) -> some View {
        let pct = rp.progress(slug: book.slug, total: book.chunkCount) ?? 0
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(p.accent.opacity(0.85))
                .frame(width: 28, height: 38)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.edge, lineWidth: 1))
            VStack(alignment: .leading, spacing: 6) {
                Text(book.title).font(.kgBody).foregroundStyle(p.ink).lineLimit(1)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(p.surfaceHi).frame(height: 4)
                        Capsule().fill(p.accent).frame(width: max(4, geo.size.width * pct), height: 4)
                    }
                }.frame(height: 4)
                Text("~\(Int(pct * 100))%").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
            }
            Image(systemName: "arrow.right.circle.fill").font(.system(size: 20)).foregroundStyle(p.accent)
        }
        .padding(12).frame(minHeight: 48)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    private func bookRow(_ book: Book) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(p.accent.opacity(0.85))
                .frame(width: 28, height: 38)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(p.edge, lineWidth: 1))
            VStack(alignment: .leading, spacing: 3) {
                Text(book.title).font(.kgBody).foregroundStyle(p.ink).lineLimit(2)
                if let c = book.chunkCount {
                    Text("\(c) passages").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(p.inkMuted)
        }
        .padding(12).frame(minHeight: 48)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    // ── Saved (kept) ──────────────────────────────────────────────────────────
    @ViewBuilder private var savedView: some View {
        if lib.items.isEmpty && lessons.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "bookmark").font(.system(size: 30)).foregroundStyle(p.accent)
                Text("Nothing saved yet").font(.kgTitle).foregroundStyle(p.ink)
                Text("Bookmark an answer, or save a passage from the reading view.")
                    .font(.kgCaption).foregroundStyle(p.inkSoft).multilineTextAlignment(.center).frame(maxWidth: 280)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
        } else {
            List {
                if let review = SpacedReview.due(from: lib.passages) {
                    Section {
                        Button {
                            openCite = Cite(n: nil, book: nil, bookTitle: review.title, page: nil, pageStart: nil,
                                            auditStatus: nil, chunkId: review.chunkId, snippet: review.body)
                            Track.event("review_opened", ["chunkId": "\(review.chunkId ?? 0)"])
                        } label: { reviewRow(review) }
                        .buttonStyle(.plain).listRowBackground(p.surface).listRowSeparatorTint(p.edge)
                    } header: { sectionHeader("REVIEW · LEAST RECENTLY SEEN") }
                }
                if !lib.answers.isEmpty {
                    Section { ForEach(lib.answers) { savedRow($0) }.onDelete { lib.remove(.answer, at: $0) } }
                        header: { sectionHeader("SAVED ANSWERS") }
                }
                if !lib.passages.isEmpty {
                    Section { ForEach(lib.passages) { savedRow($0) }.onDelete { lib.remove(.passage, at: $0) } }
                        header: { sectionHeader("PASSAGES") }
                }
                // F9 — the backend memory this device feeds (Keep → lesson;
                // clusters → recipes). Absent entirely when there are none;
                // a failed fetch shows a named retry, never a silent gap.
                if !lessons.isEmpty || lessonsFailed {
                    Section {
                        if lessonsFailed {
                            Button { Task { await loadLessons() } } label: {
                                Label("Couldn't load lessons — retry", systemImage: "arrow.clockwise")
                                    .font(.kgCaption).foregroundStyle(p.accent)
                            }
                            .buttonStyle(.plain).listRowBackground(p.surface)
                        } else {
                            ForEach(lessons) { lessonRow($0) }
                        }
                    } header: { sectionHeader("LESSONS & RECIPES") }
                }
            }
            .listStyle(.plain).scrollContentBackground(.hidden)
        }
    }

    private func sectionHeader(_ t: String) -> some View {
        Text(t).font(.system(.caption2).weight(.semibold)).tracking(0.6).foregroundStyle(p.inkMuted)
    }

    /// Spotlight on the least-recently-seen saved passage (spaced resurfacing).
    private func reviewRow(_ item: SavedItem) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.clockwise.circle.fill").font(.system(size: 22)).foregroundStyle(p.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.kgChip).foregroundStyle(p.accent).lineLimit(1)
                Text(item.body).font(.kgCaption).foregroundStyle(p.inkSoft).lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }

    /// F9 — one lesson/recipe row: kind as glyph+word (never color alone),
    /// first content line as the title, honest yyyy-mm-dd date.
    private func lessonRow(_ l: Lesson) -> some View {
        Button {
            openLesson = l
            Track.event("lesson_opened", ["kind": l.kind])
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Label(l.isRecipe ? "recipe" : "lesson",
                          systemImage: l.isRecipe ? "list.bullet.rectangle" : "brain")
                        .font(.kgMonoTiny)
                        .foregroundStyle(l.isRecipe ? p.secondary : p.inkMuted)
                    Spacer()
                    if let d = l.dateLabel {
                        Text(d).font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                    }
                }
                Text(l.title).font(.kgChip).foregroundStyle(p.accent).lineLimit(2)
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain).listRowBackground(p.surface).listRowSeparatorTint(p.edge)
        .accessibilityIdentifier("lessonRow")
    }

    private func savedRow(_ item: SavedItem) -> some View {
        Button {
            if item.kind == .passage {
                openCite = Cite(n: nil, book: nil, bookTitle: item.title, page: nil, pageStart: nil,
                                auditStatus: nil, chunkId: item.chunkId, snippet: item.body)
            } else { openAnswer = item }
            Track.event("library_item_opened", ["kind": item.kind.rawValue])
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(item.title).font(.kgChip).foregroundStyle(p.accent).lineLimit(1)
                Text(item.body).font(.kgCaption).foregroundStyle(p.inkSoft).lineLimit(2)
                if let c = item.citation { Text(c).font(.kgMonoTiny).foregroundStyle(p.inkMuted) }
                if let note = item.note, !note.isEmpty {
                    Label(note, systemImage: "note.text").font(.kgCaption).foregroundStyle(p.accent)
                        .italic().lineLimit(3).labelStyle(.titleAndIcon)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain).listRowBackground(p.surface).listRowSeparatorTint(p.edge)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if item.kind == .passage {
                Button { openNote = item } label: { Label("Note", systemImage: "note.text") }.tint(p.accent)
            }
        }
    }
}

/// Read a saved answer (stored, no network).
struct SavedAnswerView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    let item: SavedItem
    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Saved answer").font(.kgTitle).foregroundStyle(p.ink)
                    Spacer()
                    ShareLink(item: ShareText.compose(item.body, citation: item.citation)) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 16))
                            .foregroundStyle(p.accent).frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .accessibilityLabel("Share")
                    .simultaneousGesture(TapGesture().onEnded { Track.event("shared", ["kind": "answer"]) })
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .medium))
                            .foregroundStyle(p.inkSoft).frame(width: 44, height: 44).contentShape(Circle())
                    }.accessibilityLabel("Close")
                }
                .padding(.horizontal, 18).padding(.vertical, 10)
                Divider().overlay(p.edge)
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(item.body).font(.kgBody).foregroundStyle(p.ink).lineSpacing(4).textSelection(.enabled)
                        if let c = item.citation {
                            Text(c).font(.kgChip).foregroundStyle(p.accent)
                                .padding(.horizontal, 10).padding(.vertical, 5).background(p.accentSoft, in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}

/// F9 — full lesson/recipe content, read-only. Recipes lead with their
/// trigger ("when to use"); meta (importance, recall count) stays quiet mono.
struct LessonDetailView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    let lesson: Lesson

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(lesson.isRecipe ? "Recipe" : "Lesson",
                              systemImage: lesson.isRecipe ? "list.bullet.rectangle" : "brain")
                            .font(.kgTitle).foregroundStyle(p.ink)
                        if let d = lesson.dateLabel {
                            Text(d).font(.kgCaption).foregroundStyle(p.inkMuted)
                        }
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .medium))
                            .foregroundStyle(p.inkSoft).frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .accessibilityLabel("Close")
                }
                .padding(.horizontal, 18).padding(.vertical, 10)
                Divider().overlay(p.edge)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if lesson.isRecipe, let t = lesson.metadata?.trigger, !t.isEmpty {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("WHEN TO USE").font(.kgMonoTiny).tracking(1.2).foregroundStyle(p.inkMuted)
                                    .accessibilityAddTraits(.isHeader)
                                Text(t).font(.kgCaption).foregroundStyle(p.inkSoft).lineSpacing(3)
                            }
                        }
                        Text(lesson.content)
                            .font(.system(.body, design: .serif)).foregroundStyle(p.ink)
                            .lineSpacing(6).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        HStack(spacing: 10) {
                            if let i = lesson.importance {
                                Text(String(format: "importance %.2f", i)).font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                            if let h = lesson.hits, h > 0 {
                                Text("recalled \(h)×").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 18)
                }
            }
        }
        .presentationDragIndicator(.visible)
    }
}
