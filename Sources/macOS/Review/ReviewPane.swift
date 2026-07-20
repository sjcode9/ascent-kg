import SwiftUI

/// The practice surface. Layout contract: docs/ascent-desktop/design/
/// ascent-review.png with one parity-honest deviation: the comp imagined
/// again/hard/good/easy interval grading, but the real system (ported from
/// iOS) is simpler — DailyConcept is a deterministic date-stable pick and
/// SpacedReview resurfaces the longest-unseen saved passage. No streaks, no
/// overdue guilt (DOET p.235: embrace error, don't punish).
struct ReviewPane: View {
    @State private var library = LibraryStore()
    @State private var revealed = false
    @State private var sessionDismissed: Set<UUID> = []

    private var dailyConcept: String { DailyConcept.today() }

    private var duePassage: SavedItem? {
        SpacedReview.due(from: library.items.filter {
            $0.kind == .passage && !sessionDismissed.contains($0.id)
        })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("Today").font(MacTheme.display(24)).foregroundColor(MacTheme.ink)
                    Text(Date().formatted(.dateTime.weekday(.wide).month(.wide).day()))
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
                dailyCard
                reviewSection
            }
            .frame(width: 660)
            .padding(.vertical, 34)
            .frame(maxWidth: .infinity)
        }
        .background(MacTheme.bg)
        .onAppear { Track.event("daily_concept_viewed", ["concept": dailyConcept]) }
    }

    private var dailyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DAILY CONCEPT")
                .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
            Text(dailyConcept)
                .font(MacTheme.display(21)).foregroundColor(MacTheme.ink)
            Text("A date-stable invitation from the corpus — same concept all day.")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
            HStack(spacing: 8) {
                Button {
                    PaneRouter.shared.openAsk(prefill: "What is \(dailyConcept)?")
                } label: {
                    Text("Ask about this")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(MacTheme.edgeStrong))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(EdgeInsets(top: 20, leading: 22, bottom: 18, trailing: 22))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacTheme.surfaceHi)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacTheme.edgeStrong))
        .cornerRadius(12)
    }

    @ViewBuilder private var reviewSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Review · longest unseen")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
            if let passage = duePassage {
                reviewCard(passage)
            } else if library.items.contains(where: { $0.kind == .passage }) {
                Text("That's every saved passage resurfaced this session.")
                    .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkMuted)
                    .padding(.vertical, 20)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No saved passages yet.")
                        .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                    Text("Save passages while reading — the longest-unseen one resurfaces here.")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
                .padding(.vertical, 14)
            }
        }
    }

    private func reviewCard(_ passage: SavedItem) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Can you recall this passage?")
                .font(MacTheme.display(17)).foregroundColor(MacTheme.ink)
            HStack(spacing: 8) {
                Text(passage.title)
                    .font(.system(size: 12)).foregroundColor(MacTheme.inkSoft)
                if let citation = passage.citation {
                    Text(citation).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
            }
            if revealed {
                Text("“\(passage.body)”")
                    .font(.system(size: 13).italic()).foregroundColor(MacTheme.inkSoft)
                    .lineSpacing(5)
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(MacTheme.accent.opacity(0.55)).frame(width: 2)
                    }
                if let note = passage.note {
                    Text("note · \(note)")
                        .font(.system(size: 11).italic()).foregroundColor(MacTheme.inkMuted)
                        .padding(.leading, 12)
                }
            }
            HStack(spacing: 10) {
                if revealed {
                    Button {
                        sessionDismissed.insert(passage.id)
                        revealed = false
                    } label: {
                        Text("Next")
                            .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(MacTheme.edgeStrong))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        revealed = true
                        Track.event("review_card_revealed", ["chunkId": String(passage.chunkId ?? 0)])
                    } label: {
                        Text("Show passage")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(MacTheme.bg)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                            .background(MacTheme.accent)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(EdgeInsets(top: 22, leading: 22, bottom: 18, trailing: 22))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacTheme.surface)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacTheme.edgeStrong))
        .cornerRadius(12)
    }
}
