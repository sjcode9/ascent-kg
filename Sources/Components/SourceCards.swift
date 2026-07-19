import SwiftUI

// ════════════════════════════════════════════════════════════════════════════
// SOURCE CARDS — the post-answer evidence surface (imported "KG Live Thread",
// direction 01 + 02). Canonical: stacked cards (book-spine swatch + accent title
// + mono page + italic-serif QUOTED passage), max 2 inline; a chevron opens the
// slide-up Sources sheet listing ALL cites with superscript numbers.
//
// HONEST DATA: the quote is `Cite.snippet` (backend quote/snippet) — shown ONLY
// when present; a cite with no snippet shows title+page (never a fabricated quote).
// Tapping a card opens the source chunk in ReadingView (needs Cite.chunkId).
// ════════════════════════════════════════════════════════════════════════════

/// Identifiable payload so the parent can present the sheet via `.sheet(item:)`.
struct SourcesPayload: Identifiable {
    let id = UUID()
    let cites: [Cite]
}

/// Stable per-book swatch color (same book → same spine color), cycling
/// accent → secondary in order of first appearance (matches the design).
func kgBookColors(_ cites: [Cite], accent: Color, secondary: Color) -> [String: Color] {
    let ramp = [accent, secondary]
    var map: [String: Color] = [:]
    var i = 0
    for c in cites {
        let key = c.bookTitle ?? c.book ?? "?"
        if map[key] == nil { map[key] = ramp[i % ramp.count]; i += 1 }
    }
    return map
}

/// One source card — a book-spine swatch + title/page header + the quoted passage.
/// `number` shows a superscript footnote index (sheet only); `sheet` enlarges it.
struct SourceCardRow: View {
    @Environment(\.kgPalette) private var p
    @Environment(BooksStore.self) private var booksStore
    let cite: Cite
    var number: Int? = nil
    let color: Color
    var sheet: Bool = false

    // Agent answers cite only a chunkId (no book/page), and NO path carries the
    // passage quote — so enrich from the chunk itself: title (slug→BooksStore),
    // page (pageStart), and an honest excerpt of the actual chunk text.
    @State private var fetched: ChunkText?

    private var displayTitle: String {
        if let t = cite.bookTitle, !t.isEmpty { return t }
        if let slug = fetched?.bookSlug, let title = booksStore.books.first(where: { $0.slug == slug })?.title { return title }
        if let b = cite.book, !b.isEmpty { return b }
        return "Source"
    }
    private var displayPage: Int? { cite.pageNumber ?? fetched?.pageStart }
    /// Compact chapter ("Ch 6") from the cite's own heading (done.cites[] now
    /// carries it — fast path included) or the enriched chunk's, when present.
    private var displayChapter: String? {
        guard let h = cite.heading ?? fetched?.heading, !h.isEmpty,
              let r = h.range(of: #"^Chapter \d+"#, options: .regularExpression) else { return nil }
        return String(h[r]).replacingOccurrences(of: "Chapter ", with: "Ch ")
    }
    private var displayQuote: String? {
        if let s = cite.snippet, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return s }
        if let t = fetched?.text, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return Self.excerpt(t) }
        return nil
    }
    private var needsEnrich: Bool { cite.bookTitle == nil || cite.pageNumber == nil || cite.snippet == nil }

    var body: some View {
        let radius: CGFloat = sheet ? 14 : 12
        return HStack(alignment: .top, spacing: sheet ? 13 : 12) {
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(color)
                .frame(width: sheet ? 34 : 30, height: sheet ? 48 : 42)
                .overlay(alignment: .leading) { Rectangle().fill(Color.black.opacity(0.18)).frame(width: 4) }
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(displayTitle)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(p.accent).lineLimit(1)
                    Spacer(minLength: 6)
                    // Meta stacks vertically (chapter·page / verdict) so the book
                    // title keeps its width — the instrument never crowds the subject.
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 3) {
                            if let number {
                                Text("\(number)").font(.system(size: 10, design: .monospaced))
                                    .baselineOffset(4).foregroundStyle(p.inkMuted)
                            }
                            if let ch = displayChapter {
                                Text("\(ch) ·").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                            if let pg = displayPage {
                                Text("p.\(pg)").font(.kgMonoTiny).foregroundStyle(p.inkMuted)
                            }
                        }
                        if let status = cite.auditStatus {
                            auditBadge(status)
                        }
                    }.fixedSize()
                }
                if let q = displayQuote {
                    Text("“\(q)”")
                        .font(.system(.subheadline, design: .serif)).italic(!sheet)
                        .foregroundStyle(p.inkSoft).lineSpacing(2)
                        .lineLimit(sheet ? 6 : 3).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(sheet ? 13 : 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(p.surfaceHi, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
        .task(id: cite.chunkId) {
            guard needsEnrich, fetched == nil, let id = cite.chunkId else { return }
            fetched = try? await KGClient.shared.chunkText(id: id)
        }
    }

    // F1 trust signal — the backend's per-citation audit verdict, always icon+word
    // (never color alone): verbatim = pass + checkmark; unverified = warn + dot;
    // paraphrase/synthesized = quiet muted text (normal RAG outcomes, not warnings).
    @ViewBuilder private func auditBadge(_ status: String) -> some View {
        let (icon, tint): (String?, Color) = switch status {
        case "verbatim":   ("checkmark", p.pass)
        case "unverified": ("circle.fill", p.warn)
        default:           (nil, p.inkMuted)
        }
        HStack(spacing: 3) {
            if let icon {
                Image(systemName: icon).font(.system(size: 7, weight: .bold))
                    .accessibilityHidden(true)   // decorative — the word is the name
            }
            Text(status).font(.kgMonoTiny)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, icon == nil ? 0 : 6).padding(.vertical, 2)
        .background(icon == nil ? Color.clear : tint.opacity(0.12), in: Capsule())
    }

    /// First ~180 chars of a chunk as an honest source excerpt (word-boundary cut).
    private static func excerpt(_ text: String, _ max: Int = 180) -> String {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\n", with: " ")
        if clean.count <= max { return clean }
        let cut = clean.prefix(max)
        if let space = cut.lastIndex(of: " ") { return cut[..<space] + "…" }
        return cut + "…"
    }
}

/// Inline sources under an answer: an eyebrow + up to `maxShown` cards + a
/// "View all N sources" chevron (shown only when there are more).
struct SourceCards: View {
    @Environment(\.kgPalette) private var p
    let cites: [Cite]
    var maxShown = 2
    let onOpen: (Cite) -> Void
    let onShowAll: () -> Void
    // Latch so the trust-exposure event fires once per answer, not per re-layout.
    @State private var trustLogged = false

    var body: some View {
        let colors = kgBookColors(cites, accent: p.accent, secondary: p.secondary)
        VStack(alignment: .leading, spacing: 8) {
            Text("SOURCES · \(cites.count) CITE\(cites.count == 1 ? "" : "S")")
                .font(.kgMonoTiny).tracking(1.2).foregroundStyle(p.inkMuted)
                .accessibilityAddTraits(.isHeader)
            ForEach(Array(cites.prefix(maxShown).enumerated()), id: \.offset) { _, c in
                Button { onOpen(c) } label: {
                    SourceCardRow(cite: c, color: colors[c.bookTitle ?? c.book ?? "?"] ?? p.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Source: \(c.label)")
            }
            if cites.count > maxShown {
                Button { onShowAll() } label: {
                    HStack(spacing: 6) {
                        Text("View all \(cites.count) sources").font(.kgChip).foregroundStyle(p.accent)
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(p.accent)
                    }
                    .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 40)
                    .background(p.surfaceHi, in: Capsule())
                    .overlay(Capsule().strokeBorder(p.edge, lineWidth: 1))
                }
                .accessibilityLabel("View all \(cites.count) sources")
            }
        }
        .onAppear {
            guard !trustLogged else { return }
            trustLogged = true
            var payload = Dictionary(grouping: cites.compactMap(\.auditStatus)) { $0 }
                .mapValues { String($0.count) }
            payload["cites"] = String(cites.count)
            Track.event("source_trust_rendered", payload)
        }
    }
}

/// The slide-up "Sources" sheet (direction 02): all cites as superscript-numbered
/// cards; tapping one opens the source. Native detents give the scrim + handle.
struct SourcesSheet: View {
    @Environment(\.kgPalette) private var p
    let cites: [Cite]
    @State private var openCite: Cite?

    var body: some View {
        let colors = kgBookColors(cites, accent: p.accent, secondary: p.secondary)
        let books = Set(cites.map { $0.bookTitle ?? $0.book ?? "?" }).count
        return VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Sources").font(.system(.title2, design: .serif)).foregroundStyle(p.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(cites.count) cite\(cites.count == 1 ? "" : "s") · \(books) book\(books == 1 ? "" : "s")")
                    .font(.kgMonoSmall).foregroundStyle(p.inkMuted)
            }
            .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 12)
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(cites.enumerated()), id: \.offset) { i, c in
                        Button { openCite = c } label: {
                            SourceCardRow(cite: c, number: i + 1,
                                          color: colors[c.bookTitle ?? c.book ?? "?"] ?? p.accent, sheet: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Source \(i + 1): \(c.label)")
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
        }
        .background(p.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(item: $openCite) { ReadingView(cite: $0) }
    }
}
