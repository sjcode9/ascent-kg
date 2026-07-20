import SwiftUI

/// The collection. Layout contract: docs/ascent-desktop/design/ascent-library.png
/// (shortcut-free), with honesty deviations logged in the build notes: only
/// live stats render (chunk counts from /healthz books; no invented concept
/// counts), and Resume waits for the reader (F12) — a reading badge shows
/// instead. Saved items keep their notes editable in place (the collection is
/// personally owned — DI p.659).
nonisolated enum LibraryFilter {
    static func apply(books: [Book], domain: String?) -> [Book] {
        guard let domain else { return books }
        return books.filter { $0.domain == domain }
    }

    static func domains(of books: [Book]) -> [String] {
        Array(Set(books.compactMap(\.domain))).sorted()
    }
}

struct LibraryPane: View {
    @State private var store = BooksStore()
    @State private var library = LibraryStore()
    @State private var progress = ReadingProgressStore()
    @State private var domain: String?
    @State private var selected: Book?
    @State private var editingNoteId: UUID?
    @State private var noteDraft = ""

    @State private var router = PaneRouter.shared

    var body: some View {
        Group {
            if let target = router.readerTarget {
                ReaderPane(target: target, progress: progress) {
                    router.readerTarget = nil
                }
            } else if let book = selected {
                BookDetailPane(book: book, library: library, progress: progress) {
                    selected = nil
                }
            } else {
                collection
            }
        }
        .background(MacTheme.bg)
        .task { await store.loadIfNeeded() }
    }

    private var collection: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                if store.failed {
                    HStack(spacing: 10) {
                        Text("Couldn't load the library.")
                            .font(.system(size: 12)).foregroundColor(MacTheme.warn)
                        Button("Retry") { Task { await store.retry() } }
                            .buttonStyle(.plain)
                            .font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(MacTheme.edgeStrong))
                    }
                } else if store.books.isEmpty {
                    Text("loading library…")
                        .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkMuted)
                } else {
                    grid
                }
                savedSection
            }
            .padding(EdgeInsets(top: 26, leading: 30, bottom: 26, trailing: 30))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                Text("Library").font(MacTheme.display(24)).foregroundColor(MacTheme.ink)
                    .fixedSize()
                Text(headerCount).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                Spacer()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    facetPill(nil, label: "all domains")
                    ForEach(LibraryFilter.domains(of: store.books), id: \.self) { name in
                        facetPill(name, label: name)
                    }
                }
            }
        }
    }

    private var headerCount: String {
        let chunks = store.books.compactMap(\.chunkCount).reduce(0, +)
        return "\(store.books.count) books · \(chunks.formatted()) chunks"
    }

    private func facetPill(_ value: String?, label: String) -> some View {
        Button { domain = value } label: {
            Text(label)
                .font(MacTheme.mono(10))
                .foregroundColor(domain == value ? MacTheme.ink : MacTheme.inkSoft)
                .padding(.horizontal, 11).padding(.vertical, 5)
                .overlay(Capsule().stroke(domain == value ? MacTheme.accent.opacity(0.55)
                                                          : MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 14)],
                  spacing: 14) {
            ForEach(LibraryFilter.apply(books: store.books, domain: domain)) { book in
                bookCard(book)
            }
        }
    }

    private func bookCard(_ book: Book) -> some View {
        Button {
            selected = book
            Track.event("book_opened", ["slug": book.slug, "from": "library"])
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text(book.title)
                    .font(MacTheme.display(15)).foregroundColor(MacTheme.ink)
                    .lineSpacing(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                if let chunks = book.chunkCount {
                    Text("\(chunks.formatted()) chunks")
                        .font(MacTheme.mono(9)).foregroundColor(MacTheme.inkMuted)
                }
                HStack {
                    if let bookDomain = book.domain {
                        Text(bookDomain.uppercased())
                            .font(MacTheme.mono(8)).tracking(0.8)
                            .foregroundColor(MacTheme.inkDim)
                    }
                    Spacer()
                    if progress.resume(slug: book.slug) != nil {
                        Text("reading")
                            .font(MacTheme.mono(8)).foregroundColor(MacTheme.accent)
                    }
                }
            }
            .padding(16)
            .frame(minHeight: 116)
            .background(MacTheme.surface)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(MacTheme.edgeStrong))
            .cornerRadius(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var savedSection: some View {
        if !library.items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                Text("SAVED")
                    .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                    .padding(.bottom, 6)
                ForEach(library.items) { item in
                    savedRow(item)
                }
            }
            .padding(.top, 10)
            .overlay(alignment: .top) { Rectangle().fill(MacTheme.edge).frame(height: 1) }
        }
    }

    private func savedRow(_ item: SavedItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(item.kind.rawValue.uppercased())
                    .font(MacTheme.mono(8)).tracking(0.7).foregroundColor(MacTheme.inkDim)
                    .padding(.horizontal, 6).padding(.vertical, 1)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(MacTheme.edgeStrong))
                Text(item.kind == .answer ? item.title : "“\(item.body.prefix(110))”")
                    .font(.system(size: 12)).foregroundColor(MacTheme.inkSoft)
                    .lineLimit(1)
                Spacer()
                if let citation = item.citation {
                    Text(citation).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { Track.event("saved_item_opened", ["kind": item.kind.rawValue]) }

            if editingNoteId == item.id {
                TextField("", text: $noteDraft,
                          prompt: Text("add a note").foregroundColor(MacTheme.inkDim))
                    .textFieldStyle(.plain)
                    .font(.system(size: 11).italic()).foregroundColor(MacTheme.inkSoft)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(MacTheme.secondary).frame(width: 2)
                    }
                    .onSubmit {
                        library.updateNote(item.id, noteDraft.isEmpty ? nil : noteDraft)
                        Track.event("note_edited", ["len": String(noteDraft.count)])
                        editingNoteId = nil
                    }
            } else {
                Button {
                    noteDraft = item.note ?? ""
                    editingNoteId = item.id
                } label: {
                    Text(item.note.map { "note · \($0)" } ?? "add a note")
                        .font(.system(size: 11).italic())
                        .foregroundColor(item.note == nil ? MacTheme.inkDim : MacTheme.inkSoft)
                        .padding(.leading, 12)
                        .overlay(alignment: .leading) {
                            Rectangle()
                                .fill(MacTheme.secondary.opacity(item.note == nil ? 0.3 : 1))
                                .frame(width: 2)
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(MacTheme.edge).frame(height: 1) }
    }
}
