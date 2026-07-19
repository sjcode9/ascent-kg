import SwiftUI

/// Associative side-trip from a passage (Designing Interfaces p.278): the
/// passage's graph-related concepts, each a one-tap door into its weighted
/// neighbors — REUSING the Graph tab's ConceptDetailView traversal (p.285), shown
/// as a sheet so the reading context stays put. Not a mobile node-link hairball.
struct RelatedConceptsView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    let query: String

    @State private var results: [RelatedConcept] = []
    @State private var loading = false
    @State private var failed = false

    var body: some View {
        NavigationStack {
            ZStack {
                p.bg.ignoresSafeArea()
                content
            }
            .navigationTitle("Related concepts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.tint(p.accent)
                }
            }
            // Reuse the Graph tab's traversal: a tapped concept (or any neighbor
            // inside ConceptDetailView) pushes the same destination.
            .navigationDestination(for: ConceptRef.self) { ConceptDetailView(ref: $0) }
        }
        .task { await load() }
    }

    @ViewBuilder private var content: some View {
        if loading && results.isEmpty {
            centered { ProgressView().tint(p.accent); Text("Finding connections…").font(.kgCaption).foregroundStyle(p.inkMuted) }
        } else if failed {
            centered {
                Label("Couldn't load related concepts", systemImage: "exclamationmark.triangle").font(.kgChip).foregroundStyle(p.warn)
                Button { failed = false; Task { await load() } } label: {
                    Text("Retry").font(.kgChip).foregroundStyle(p.accent)
                        .padding(.horizontal, 14).padding(.vertical, 7).background(p.accentSoft, in: Capsule())
                }
            }
        } else if results.isEmpty {
            centered {
                Image(systemName: "point.3.connected.trianglepath.dotted").font(.system(size: 30)).foregroundStyle(p.accent)
                Text("No related concepts").font(.kgTitle).foregroundStyle(p.ink)
                Text("This passage didn't surface graph concepts.").font(.kgCaption).foregroundStyle(p.inkMuted)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(results) { c in
                        NavigationLink(value: ConceptRef(id: c.id, name: c.name)) { row(c) }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 12)
            }
        }
    }

    private func row(_ c: RelatedConcept) -> some View {
        HStack(spacing: 10) {
            Circle().fill(p.accent).frame(width: 7, height: 7)
            Text(c.name).font(.kgBody).foregroundStyle(p.ink).lineLimit(2)
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(p.inkMuted)
        }
        .padding(14).frame(minHeight: 48)
        .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
    }

    private func centered<C: View>(@ViewBuilder _ c: () -> C) -> some View {
        VStack(spacing: 10) { c() }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
    }

    private func load() async {
        loading = true
        defer { loading = false }
        do {
            results = try await KGClient.shared.relatedConcepts(query: String(query.prefix(240)))
            failed = false
            Track.event("related_concepts_opened", ["count": "\(results.count)"])
        } catch {
            failed = true
        }
    }
}
