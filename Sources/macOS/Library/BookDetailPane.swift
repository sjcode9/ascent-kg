import SwiftUI

/// One book's record. Layout contract: docs/ascent-desktop/design/
/// ascent-book-detail.png (shortcut-free). Honesty deviations: only live data
/// renders — chapter TOC from /books/{slug}/toc (display-only ** stripping),
/// top concepts from relatedConcepts, chunk count from the books payload,
/// saved-count from the local library. Read/Resume and chapter rows open the
/// real reader via PaneRouter.
struct BookDetailPane: View {
    let book: Book
    let library: LibraryStore
    let progress: ReadingProgressStore
    var onBack: () -> Void

    @State private var chapters: [TocChapter] = []
    @State private var topConcepts: [RelatedConcept] = []
    @State private var tocFailed = false
    @State private var scoped = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Button(action: onBack) {
                    (Text("library › ").foregroundColor(MacTheme.inkMuted)
                        + Text(book.title).foregroundColor(MacTheme.ink))
                        .font(MacTheme.mono(11))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 10) {
                    Text(book.title).font(MacTheme.display(26)).foregroundColor(MacTheme.ink)
                    Text(meta).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    HStack(spacing: 10) {
                        readButton
                        scopeButton
                    }
                }

                HStack(alignment: .top, spacing: 34) {
                    chaptersColumn.frame(maxWidth: .infinity, alignment: .leading)
                    sideColumn.frame(width: 300, alignment: .leading)
                }
            }
            .padding(EdgeInsets(top: 24, leading: 34, bottom: 26, trailing: 34))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task {
            do { chapters = try await KGClient.shared.toc(slug: book.slug) }
            catch { tocFailed = true }
            topConcepts = (try? await KGClient.shared.relatedConcepts(query: book.title, limit: 8)) ?? []
        }
    }

    private var meta: String {
        var parts: [String] = []
        if let chunks = book.chunkCount { parts.append("\(chunks.formatted()) chunks") }
        if let domain = book.domain { parts.append(domain) }
        return parts.joined(separator: " · ")
    }

    private var resumeLabel: String {
        if let mark = progress.resume(slug: book.slug), let page = mark.page {
            return "Resume · p.\(page)"
        }
        return "Read"
    }

    private var readButton: some View {
        Button {
            let mark = progress.resume(slug: book.slug)
            PaneRouter.shared.openReader(ReaderTarget(
                slug: book.slug, title: book.title,
                fromIndex: mark?.index ?? 0,
                totalChunks: book.chunkCount))
        } label: {
            Text(resumeLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(MacTheme.bg)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(MacTheme.accent)
                .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }

    private var scopeButton: some View {
        Button {
            KGStore.set("search.scope.slug", book.slug)
            KGStore.set("search.scope.title", book.title)
            scoped = true
            Track.event("book_scoped", ["slug": book.slug])
        } label: {
            Text(scoped ? "Searches scoped to this book" : "Scope searches here")
                .font(MacTheme.mono(10))
                .foregroundColor(scoped ? MacTheme.pass : MacTheme.inkSoft)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .stroke(scoped ? MacTheme.pass.opacity(0.6) : MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
    }

    private var chaptersColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("CHAPTERS")
                .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                .padding(.bottom, 8)
            if tocFailed {
                Text("Couldn't load the chapter list.")
                    .font(.system(size: 12)).foregroundColor(MacTheme.warn)
            } else if chapters.isEmpty {
                Text("loading chapters…")
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
            } else {
                ForEach(chapters) { chapter in
                    chapterRow(chapter)
                }
            }
        }
    }

    private func chapterRow(_ chapter: TocChapter) -> some View {
        Button {
            PaneRouter.shared.openReader(ReaderTarget(
                slug: book.slug, title: book.title,
                fromIndex: chapter.idx,
                totalChunks: book.chunkCount))
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text("\(chapter.idx)")
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkDim)
                    .frame(width: 26, alignment: .leading)
                Text(chapter.heading.replacingOccurrences(of: "**", with: ""))
                    .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                    .lineLimit(1)
                Spacer()
                if let page = chapter.pageStart {
                    Text("p.\(page)")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
            }
            .padding(.vertical, 9)
            .overlay(alignment: .bottom) {
                Rectangle().fill(MacTheme.edge).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var sideColumn: some View {
        VStack(alignment: .leading, spacing: 22) {
            if !topConcepts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("TOP CONCEPTS")
                        .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                    FlowLayout(spacing: 6) {
                        ForEach(topConcepts) { concept in
                            Text(concept.name ?? "—")
                                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                                .padding(.horizontal, 10).padding(.vertical, 4)
                                .overlay(Capsule().stroke(MacTheme.edgeStrong))
                        }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("IN THE GRAPH")
                    .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                    .padding(.bottom, 6)
                statRow("Chunks", book.chunkCount.map { $0.formatted() } ?? "—")
                statRow("Saved from this book", "\(savedCount)")
            }
        }
    }

    private var savedCount: Int {
        library.items.filter { $0.citation?.contains(book.title) == true }.count
    }

    private func statRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.system(size: 12)).foregroundColor(MacTheme.inkSoft)
            Spacer()
            Text(value).font(MacTheme.mono(10)).foregroundColor(MacTheme.ink)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(MacTheme.edge).frame(height: 1) }
    }
}
