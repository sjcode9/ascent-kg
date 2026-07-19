import SwiftUI

/// In-app book reader — sequential page-by-page read-through (serif body for
/// sustained reading, Designing Interfaces p.544; load-more on scroll for the
/// ~1000-chunk books, p.603 infinite list). Page-number markers as wayfinding;
/// text is selectable/copyable. (No chapter TOC: the corpus has no heading data.)
///
/// Save-a-passage (Designing Interfaces p.1090 save-clip — recessed, reopenable):
/// long-press a passage → context menu → clip it into Library ▸ Saved, with a
/// quiet inline toast + success haptic. The reading surface stays uncluttered;
/// already-clipped passages carry a small bookmark glyph (recognition, not recall).
struct BookReaderView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var lib
    @Environment(ReadingProgressStore.self) private var progress
    @Environment(ReaderSettingsStore.self) private var typo
    @Environment(AskRouter.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let book: Book

    // Reading-surface colors: the chosen reading theme overrides bg/ink/muted for
    // the reader ONLY (app chrome stays app-themed). `.system` falls back to palette.
    private var rbg: Color { typo.theme.bg(p) }
    private var rink: Color { typo.theme.ink(p) }
    private var rmuted: Color { typo.theme.muted(p) }

    @State private var chunks: [BookChunk] = []
    @State private var from = 0
    @State private var loading = false
    @State private var atEnd = false
    @State private var failed = false
    @State private var toast: String?
    @State private var savedTick = 0
    @State private var showTypography = false
    @State private var editingItem: SavedItem?
    @State private var relatedPassage: BookChunk?
    // Resume: chunks[i] has ABSOLUTE index originIndex + i (we may start a deep
    // book at a page-aligned offset so resume is one fetch, not N pages).
    @State private var originIndex = 0
    @State private var resumeTarget: Int?
    @State private var pendingScrollTo: Int?
    @State private var toc: [TocChapter] = []
    @State private var showToc = false
    @State private var currentPage: Int?     // topmost on-screen page → TOC "you are here"
    private let pageSize = 25

    var body: some View {
        ZStack {
            rbg.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                Divider().overlay(p.edge)
                content
            }
            if let toast { toastBanner(toast) }
        }
        .sensoryFeedback(.success, trigger: savedTick)
        .sheet(isPresented: $showTypography) {
            ReaderControlsView()
                .presentationDetents([.height(350)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showToc) {
            TocSheet(chapters: toc, currentPage: currentPage) { jumpToChapter($0) }
        }
        .sheet(item: $editingItem) { NoteEditorView(item: $0) }
        .sheet(item: $relatedPassage) { RelatedConceptsView(query: $0.text ?? "") }
        .task {
            guard chunks.isEmpty else { return }
            Track.event("book_read_opened", ["slug": book.slug])
            if toc.isEmpty { toc = (try? await KGClient.shared.toc(slug: book.slug)) ?? [] }
            // Silent reentrance (Designing Interfaces p.58): start at the saved
            // position's page boundary so resume is ONE fetch, not N pages; then
            // jump to the exact chunk (which is guaranteed to be in this first page).
            if let mark = progress.resume(slug: book.slug), mark.index > 0 {
                originIndex = (mark.index / pageSize) * pageSize
                from = originIndex
                resumeTarget = mark.chunkId
            }
            await loadMore()
            if let target = resumeTarget {
                pendingScrollTo = target
                let pct = Int((progress.progress(slug: book.slug, total: book.chunkCount) ?? 0) * 100)
                Track.event("reading_resumed", ["slug": book.slug, "pct": "\(pct)"])
            }
        }
    }

    private var header: some View {
        HStack {
            Text(book.title).font(.kgTitle).foregroundStyle(rink).lineLimit(1)
            Spacer()
            if !toc.isEmpty {
                Button { showToc = true; Track.event("book_toc_opened", ["slug": book.slug]) } label: {
                    Image(systemName: "list.bullet").font(.system(size: 15, weight: .medium))
                        .foregroundStyle(rmuted).frame(width: 44, height: 44).contentShape(Circle())
                }.accessibilityLabel("Table of contents")
            }
            Button { showTypography = true } label: {
                Image(systemName: "textformat.size").font(.system(size: 15, weight: .medium))
                    .foregroundStyle(rmuted).frame(width: 44, height: 44).contentShape(Circle())
            }.accessibilityLabel("Text settings")
            if originIndex > 0 {
                Button { startOver() } label: {
                    Image(systemName: "arrow.counterclockwise").font(.system(size: 14, weight: .medium))
                        .foregroundStyle(rmuted).frame(width: 44, height: 44).contentShape(Circle())
                }.accessibilityLabel("Start from the beginning")
            }
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .medium))
                    .foregroundStyle(rmuted).frame(width: 44, height: 44).contentShape(Circle())
            }.accessibilityLabel("Close")
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
    }

    @ViewBuilder private var content: some View {
        if chunks.isEmpty && loading {
            VStack(spacing: 10) { ProgressView().tint(p.accent); Text("Opening the book…").font(.kgCaption).foregroundStyle(rmuted) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if chunks.isEmpty && failed {
            VStack(spacing: 12) {
                Label("Couldn't open this book", systemImage: "exclamationmark.triangle").font(.kgChip).foregroundStyle(p.warn)
                Button { failed = false; Task { await loadMore() } } label: {
                    Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                        .padding(.horizontal, 14).padding(.vertical, 7).background(p.accentSoft, in: Capsule())
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(Array(chunks.enumerated()), id: \.element.id) { i, c in
                            if let h = c.heading, !h.isEmpty, i == 0 || chunks[i - 1].heading != h {
                                Text(h).font(.kgMonoSmall).foregroundStyle(p.accent)
                                    .padding(.top, i == 0 ? 0 : 10)
                                    .accessibilityAddTraits(.isHeader)
                            }
                            passage(c)
                                .id(c.id)
                                // advance-only progress + track the on-screen page (TOC "you are here").
                                .onAppear {
                                    progress.mark(slug: book.slug, chunkId: c.id, index: originIndex + i, page: c.pageStart, heading: c.heading)
                                    if let pg = c.pageStart { currentPage = pg }
                                }
                        }
                        if atEnd {
                            Text("— end —").font(.kgCaption).foregroundStyle(rmuted)
                                .frame(maxWidth: .infinity).padding(.vertical, 16)
                        } else if failed {
                            // Mid-scroll load failure → inline recovery at the failure site
                            // (Designing Interfaces p.1012: error where it happened, not a dialog;
                            // p.58: an escape hatch to retry). Tap-only — no auto-retry storm.
                            VStack(spacing: 8) {
                                Text("Couldn't load more").font(.kgCaption).foregroundStyle(p.warn)
                                Button {
                                    Track.event("book_page_retry", ["slug": book.slug])
                                    failed = false
                                    Task { await loadMore() }
                                } label: {
                                    Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                                        .padding(.horizontal, 14).padding(.vertical, 7).background(p.accentSoft, in: Capsule())
                                }
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 16)
                        } else {
                            ProgressView().tint(p.accent).frame(maxWidth: .infinity).padding(.vertical, 16)
                                .onAppear { Task { await loadMore() } }
                        }
                    }
                    .padding(.horizontal, 20).padding(.vertical, 16)
                }
                // Silent jump to the saved passage once the resume page is rendered
                // (instant, no animation — reduce-motion friendly).
                .onChange(of: pendingScrollTo) { _, target in
                    guard let target else { return }
                    proxy.scrollTo(target, anchor: .top)
                    pendingScrollTo = nil
                }
            }
        }
    }

    /// One passage row. A recessed save-clip control sits in the page-marker row
    /// (Designing Interfaces p.1090 — the clip is small and beside the content,
    /// not a long-press: the body's `.textSelection` already owns long-press for
    /// fine-grained copy, so a tap-target is the only conflict-free save gesture).
    @ViewBuilder private func passage(_ c: BookChunk) -> some View {
        let item = savedItem(c)
        let hasNote = (item?.note?.isEmpty == false)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                if let pg = c.pageStart {
                    Text("p.\(pg)").font(.kgMonoTiny).foregroundStyle(rmuted)
                }
                Button { relatedPassage = c } label: {
                    Image(systemName: "point.3.connected.trianglepath.dotted").font(.system(size: 12, weight: .medium))
                        .foregroundStyle(rmuted).frame(width: 36, height: 28).contentShape(Rectangle())
                }.accessibilityLabel("Related concepts")
                Spacer(minLength: 0)
                Button { router.ask(passage: c.text ?? "", bookSlug: book.slug, bookTitle: book.title) } label: {
                    Image(systemName: "sparkles").font(.system(size: 13, weight: .medium))
                        .foregroundStyle(rmuted).frame(width: 40, height: 28).contentShape(Rectangle())
                }.accessibilityLabel("Ask about this passage")
                if let item {
                    Button { editingItem = item } label: {
                        Image(systemName: hasNote ? "note.text" : "square.and.pencil")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(hasNote ? p.accent : rmuted)
                            .frame(width: 40, height: 28).contentShape(Rectangle())
                    }.accessibilityLabel(hasNote ? "Edit note" : "Add note")
                    Button {
                        lib.remove(item); Track.event("highlight_removed", ["slug": book.slug])
                    } label: {
                        Image(systemName: "bookmark.fill").font(.system(size: 13, weight: .medium))
                            .foregroundStyle(p.accent).frame(width: 40, height: 28).contentShape(Rectangle())
                    }.accessibilityLabel("Saved to Library")
                } else {
                    Button { save(c) } label: {
                        Image(systemName: "bookmark").font(.system(size: 13, weight: .medium))
                            .foregroundStyle(rmuted).frame(width: 44, height: 28).contentShape(Rectangle())
                    }.accessibilityLabel("Save passage")
                }
            }
            Text(c.text ?? "")
                .font(.system(size: typo.fontSize, design: .serif)).foregroundStyle(rink)
                .lineSpacing(typo.lineSpacing).textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            if hasNote, let note = item?.note {
                Text(note).font(.kgCaption).foregroundStyle(p.accent)
                    .italic().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        // a saved passage IS a highlight — a restrained accent band (not highlighter-yellow)
        .padding(item != nil ? 10 : 0)
        .background(item != nil ? p.accentSoft : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func toastBanner(_ text: String) -> some View {
        VStack {
            Spacer()
            Label(text, systemImage: "bookmark.fill")
                .font(.kgChip).foregroundStyle(p.bg)
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(p.accent, in: Capsule())
                .padding(.bottom, 28)
        }
        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        .allowsHitTesting(false)
    }

    // ── save-clip ────────────────────────────────────────────────────────────
    private func savedItem(_ c: BookChunk) -> SavedItem? {
        lib.passages.first { $0.chunkId == c.id }
    }

    private func save(_ c: BookChunk) {
        let citation = c.pageStart.map { "\(book.title), p.\($0)" } ?? book.title
        lib.save(SavedItem(kind: .passage, title: book.title,
                           body: c.text ?? "", citation: citation, chunkId: c.id))
        Track.event("passage_saved", ["slug": book.slug, "chunkId": "\(c.id)", "page": "\(c.pageStart ?? 0)"])
        savedTick += 1
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { toast = "Saved to Library" }
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            withAnimation(reduceMotion ? nil : .easeIn(duration: 0.25)) { toast = nil }
        }
    }

    /// Re-read from page 1 (the saved furthest mark is kept; this just reloads the
    /// start so the user can scroll up past where they resumed).
    private func startOver() {
        Track.event("book_read_restart", ["slug": book.slug])
        originIndex = 0; from = 0; atEnd = false; failed = false; resumeTarget = nil
        chunks = []
        Task { await loadMore() }
    }

    /// Jump to a chapter: reload from its first-chunk idx (the opener becomes
    /// chunks[0]) and scroll to the top of the freshly-loaded page.
    private func jumpToChapter(_ ch: TocChapter) {
        showToc = false
        Track.event("book_chapter_jumped", ["slug": book.slug, "page": "\(ch.pageStart ?? 0)"])
        originIndex = ch.idx; from = ch.idx; atEnd = false; failed = false; resumeTarget = nil
        chunks = []
        Task { await loadMore(); pendingScrollTo = chunks.first?.id }
    }

    private func loadMore() async {
        guard !loading, !atEnd else { return }
        loading = true
        defer { loading = false }
        do {
            let batch = try await KGClient.shared.bookChunks(slug: book.slug, from: from, limit: pageSize)
            if batch.isEmpty {
                atEnd = true
            } else {
                chunks.append(contentsOf: batch)
                from += batch.count
                if batch.count < pageSize { atEnd = true }
                Track.event("book_page_loaded", ["slug": book.slug, "loaded": "\(chunks.count)"])
            }
            failed = false
        } catch {
            failed = true
            Track.event("book_page_load_failed", ["slug": book.slug, "from": "\(from)"])
        }
    }
}

/// The "Aa" reader controls — a compact bottom sheet that live-previews against
/// the reader behind it (Designing Interfaces p.537: a comfortable default the
/// user can adjust, never locked). Buttons mutate the @Observable store directly.
private struct ReaderControlsView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    @Environment(ReaderSettingsStore.self) private var typo

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Reading").font(.kgTitle).foregroundStyle(p.ink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .medium))
                        .foregroundStyle(p.inkSoft).frame(width: 36, height: 36).contentShape(Circle())
                }.accessibilityLabel("Done")
            }

            HStack(spacing: 12) {
                Text("Text size").font(.kgChip).foregroundStyle(p.inkSoft)
                Spacer()
                sizeButton("A", 13, enabled: typo.canShrink) { typo.bumpSize(-ReaderSettingsStore.sizeStep); track("size") }
                    .accessibilityLabel("Smaller text")
                Text("\(Int(typo.fontSize))").font(.kgMonoTiny).foregroundStyle(p.inkMuted).frame(minWidth: 26)
                sizeButton("A", 19, enabled: typo.canEnlarge) { typo.bumpSize(ReaderSettingsStore.sizeStep); track("size") }
                    .accessibilityLabel("Larger text")
            }

            HStack(spacing: 8) {
                Text("Spacing").font(.kgChip).foregroundStyle(p.inkSoft)
                Spacer()
                ForEach(ReaderSettingsStore.spacings, id: \.label) { opt in
                    chip(opt.label, active: abs(typo.lineSpacing - opt.value) < 0.5) {
                        typo.lineSpacing = opt.value; track("spacing")
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Theme").font(.kgChip).foregroundStyle(p.inkSoft)
                HStack(spacing: 10) {
                    ForEach(ReaderTheme.allCases) { t in themeSwatch(t) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(p.surface.ignoresSafeArea())
    }

    private func track(_ prop: String) { Track.event("reader_typography_changed", ["prop": prop]) }

    private func sizeButton(_ letter: String, _ size: CGFloat, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(letter).font(.system(size: size, weight: .semibold)).foregroundStyle(enabled ? p.ink : p.inkMuted)
                .frame(width: 44, height: 36).background(p.surfaceHi, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }.disabled(!enabled)
    }

    private func chip(_ label: String, active: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).font(.kgChip).foregroundStyle(active ? p.bg : p.ink)
                .padding(.horizontal, 14).padding(.vertical, 8)
                .background(active ? p.accent : p.surfaceHi, in: Capsule())
        }
    }

    private func themeSwatch(_ t: ReaderTheme) -> some View {
        let active = typo.theme == t
        return Button { typo.theme = t; track("theme") } label: {
            VStack(spacing: 5) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(t.bg(p))
                    Text("Aa").font(.system(size: 16, weight: .semibold, design: .serif)).foregroundStyle(t.ink(p))
                }
                .frame(width: 56, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(active ? p.accent : p.edge, lineWidth: active ? 2 : 1))
                Text(t.label).font(.caption2).foregroundStyle(active ? p.accent : p.inkMuted)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(t.label) reading theme")
    }
}

/// Table of contents — tap a chapter to jump; the current chapter carries an
/// accent "you are here" dot (Designing Interfaces p.272 wayfinding / p.728 jump).
private struct TocSheet: View {
    @Environment(\.kgPalette) private var p
    let chapters: [TocChapter]
    let currentPage: Int?
    let onJump: (TocChapter) -> Void

    private func isCurrent(_ ch: TocChapter) -> Bool {
        guard let cp = currentPage, let i = chapters.firstIndex(where: { $0.id == ch.id }) else { return false }
        let start = ch.pageStart ?? 0
        let end = (i + 1 < chapters.count ? chapters[i + 1].pageStart : nil) ?? Int.max
        return cp >= start && cp < end
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Contents").font(.system(.title2, design: .serif)).foregroundStyle(p.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(chapters.count) chapters").font(.kgMonoSmall).foregroundStyle(p.inkMuted)
            }
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 10)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(chapters) { ch in
                        Button { onJump(ch) } label: { row(ch, current: isCurrent(ch)) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .background(p.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ ch: TocChapter, current: Bool) -> some View {
        HStack(spacing: 12) {
            Circle().fill(current ? p.accent : Color.clear).frame(width: 7, height: 7)
            Text(ch.heading).font(.kgBody).foregroundStyle(current ? p.accent : p.ink).lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let pg = ch.pageStart { Text("p.\(pg)").font(.kgMonoTiny).foregroundStyle(p.inkMuted) }
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .contentShape(Rectangle())
        .overlay(alignment: .bottom) { Rectangle().fill(p.edge).frame(height: 1).padding(.leading, 39) }
        .accessibilityLabel("\(ch.heading)\(current ? ", current chapter" : "")")
        .accessibilityHint("Jump to this chapter")
    }
}
