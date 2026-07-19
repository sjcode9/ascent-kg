import SwiftUI

/// Five-tab bottom bar with Ask centered (the primary destination). Order:
/// Graph · Search · [Ask] · Library · History (Designing Interfaces p.604/626 —
/// a few well-chosen, fully-connected destinations). Voice is a composer mic,
/// not a tab. Search / Library / History are built feature-by-feature next.
struct RootTabView: View {
    @Environment(\.kgPalette) private var p
    @Environment(AskRouter.self) private var router
    @State private var tab = 2   // default = Ask (center)

    var body: some View {
        TabView(selection: $tab) {
            GraphView()
                .tag(0)
                .tabItem { Label("Graph", systemImage: "point.3.connected.trianglepath.dotted") }

            SearchView()
                .tag(1)
                .tabItem { Label("Search", systemImage: "magnifyingglass") }

            HomeView()
                .tag(2)
                .tabItem { Label("Ask", systemImage: "sparkles") }

            LibraryView()
                .tag(3)
                .tabItem { Label("Library", systemImage: "books.vertical") }

            HistoryView()
                .tag(4)
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
        }
        .tint(p.accent)
        // An "ask about this passage" intent jumps to the Ask tab (newValue → order-independent).
        .onChange(of: router.pending?.id) { _, newId in if newId != nil { tab = 2 } }
        // Resuming a saved thread (Recent/History) also lands on Ask to continue it.
        .onChange(of: router.resumeThread?.id) { _, newId in if newId != nil { tab = 2 } }
    }
}

/// Honest empty state for tabs built in the next increments — names what will
/// live here (empty-state-as-onboarding), never a dead "Coming soon" alone.
struct ComingSoonView: View {
    @Environment(\.kgPalette) private var p
    let title: String
    let systemImage: String
    let blurb: String

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: systemImage).font(.system(size: 34)).foregroundStyle(p.accent)
                Text(title).font(.kgGreeting).foregroundStyle(p.ink)
                Text(blurb).font(.kgCaption).foregroundStyle(p.inkSoft)
                    .multilineTextAlignment(.center).frame(maxWidth: 280)
                Text("Building this next.").font(.kgChip).foregroundStyle(p.inkMuted)
                    .padding(.horizontal, 12).padding(.vertical, 5)
                    .background(p.surfaceHi, in: Capsule())
            }
            .padding(24)
        }
    }
}
