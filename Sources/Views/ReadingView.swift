import SwiftUI

/// Feature 4 — tap a citation → read the source chunk. Long-form serif body
/// (New York via `.serif`, the platform reading companion — Designing Interfaces
/// p.544 serif for sustained reading), comfortable measure + line spacing.
struct ReadingView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var lib
    let cite: Cite

    @State private var text: String?
    @State private var heading: String?
    @State private var failed = false
    @State private var saved = false

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider().overlay(p.edge)
                content
            }
        }
        .task { await load() }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(cite.bookTitle ?? cite.book ?? "Source").font(.kgTitle).foregroundStyle(p.ink)
                // F2 provenance — chapter/section heading, only when the data has one.
                if let h = displayHeading {
                    Text(h).font(.kgCaption).foregroundStyle(p.inkSoft).lineLimit(1)
                }
                if let pg = cite.pageNumber {
                    Text("page \(pg)").font(.kgCaption).foregroundStyle(p.inkMuted)
                }
            }
            Spacer()
            Button {
                guard !saved else { return }
                lib.save(SavedItem(kind: .passage, title: cite.bookTitle ?? cite.book ?? "Source",
                                   body: text ?? cite.snippet ?? "", citation: cite.label, chunkId: cite.chunkId))
                saved = true
            } label: {
                Image(systemName: saved ? "bookmark.fill" : "bookmark").font(.system(size: 16))
                    .foregroundStyle(p.accent).frame(width: 44, height: 44).contentShape(Circle())
            }
            .accessibilityLabel(saved ? "Saved" : "Save passage")
            ShareLink(item: ShareText.compose(text ?? cite.snippet ?? "", citation: cite.label)) {
                Image(systemName: "square.and.arrow.up").font(.system(size: 16))
                    .foregroundStyle(p.accent).frame(width: 44, height: 44).contentShape(Circle())
            }
            .accessibilityLabel("Share")
            .simultaneousGesture(TapGesture().onEnded { Track.event("shared", ["kind": "source"]) })
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .medium))
                    .foregroundStyle(p.inkSoft).frame(width: 44, height: 44).contentShape(Circle())
            }
            .accessibilityLabel("Close")
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
    }

    @ViewBuilder private var content: some View {
        if let text {
            ScrollView {
                Text(text)
                    .font(.system(.body, design: .serif)).foregroundStyle(p.ink)
                    .lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(.horizontal, 20).padding(.vertical, 18)
            }
        } else if failed {
            VStack(spacing: 12) {
                Label("Couldn't load this source", systemImage: "exclamationmark.triangle")
                    .font(.kgChip).foregroundStyle(p.warn)
                Button { failed = false; Task { await load() } } label: {
                    Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(p.accentSoft, in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 10) {
                ProgressView().tint(p.accent)
                Text("Loading source…").font(.kgCaption).foregroundStyle(p.inkMuted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Cite-carried heading first (fast path), else the fetched chunk's; markdown
    /// residue (** around section names) stripped for display.
    private var displayHeading: String? {
        let h = (cite.heading?.isEmpty == false ? cite.heading : heading)?
            .replacingOccurrences(of: "*", with: "")
            .trimmingCharacters(in: .whitespaces)
        return (h?.isEmpty == false) ? h : nil
    }

    private func load() async {
        guard let id = cite.chunkId else { failed = true; return }
        do {
            let chunk = try await KGClient.shared.chunkText(id: id)
            text = (chunk.text?.isEmpty == false) ? chunk.text : "(This source chunk has no text.)"
            heading = chunk.heading
        } catch {
            failed = true
        }
    }
}
