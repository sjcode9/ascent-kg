import SwiftUI

/// A book's detail — cover, community, size. The in-app reader (table of
/// contents + chapter scroll) needs a source endpoint that doesn't exist yet;
/// shown here as an honest pending affordance until that's added.
struct BookDetailView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State private var showReader = false

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .medium))
                            .foregroundStyle(p.inkSoft).frame(width: 44, height: 44).contentShape(Circle())
                    }.accessibilityLabel("Close")
                }
                .padding(.horizontal, 14).padding(.top, 6)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .top, spacing: 16) {
                            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(p.accent.opacity(0.85))
                                .frame(width: 64, height: 88)
                                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(p.edge, lineWidth: 1))
                            VStack(alignment: .leading, spacing: 8) {
                                Text(book.title).font(.kgGreeting).foregroundStyle(p.ink)
                                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                                Text(KGDomain.name(book.domain)).font(.kgChip).foregroundStyle(p.secondary)
                                    .padding(.horizontal, 10).padding(.vertical, 4).background(p.surfaceHi, in: Capsule())
                                if let c = book.chunkCount {
                                    Text("\(c) passages").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                                }
                            }
                            Spacer(minLength: 0)
                        }

                        Divider().overlay(p.edge)

                        Button { showReader = true; Track.event("book_read_tapped", ["slug": book.slug]) } label: {
                            Label("Read this book", systemImage: "book")
                                .font(.kgTitle).foregroundStyle(p.bg)
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(p.accent, in: RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous))
                        }
                        Text("Sequential read-through, page by page — text is selectable. (No chapter list: the corpus carries no heading data.)")
                            .font(.kgCaption).foregroundStyle(p.inkMuted).lineSpacing(3)
                    }
                    .padding(20)
                }
            }
        }
        .sheet(isPresented: $showReader) { BookReaderView(book: book) }
        .presentationDragIndicator(.visible)
    }
}
