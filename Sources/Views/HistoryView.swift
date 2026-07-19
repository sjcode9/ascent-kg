import SwiftUI

/// History tab — past conversations, newest-first. Tapping one reopens it in the
/// Ask tab as the LIVE thread to continue (not a read-only transcript). Onboarding
/// empty state; swipe to delete.
struct HistoryView: View {
    @Environment(\.kgPalette) private var p
    @Environment(HistoryStore.self) private var history
    @Environment(AskRouter.self) private var router

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            if history.threads.isEmpty { empty } else { list }
        }
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Image(systemName: "clock.arrow.circlepath").font(.system(size: 34)).foregroundStyle(p.accent)
            Text("History").font(.kgGreeting).foregroundStyle(p.ink)
            Text("Your conversations are kept here — tap one to pick up where you left off.")
                .font(.kgCaption).foregroundStyle(p.inkSoft).multilineTextAlignment(.center).frame(maxWidth: 280)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).padding(24)
    }

    private var list: some View {
        List {
            ForEach(history.threads) { t in
                Button {
                    router.resume(t)
                    Track.event("history_thread_resumed", ["turns": "\(t.turns.count)"])
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(t.title).font(.kgChip).foregroundStyle(p.ink).lineLimit(1)
                        Text("\(t.turns.count) turns · \(t.savedAt.formatted(.relative(presentation: .named)))")
                            .font(.kgCaption).foregroundStyle(p.inkMuted)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .listRowBackground(p.surface)
                .listRowSeparatorTint(p.edge)
            }
            .onDelete { history.remove(at: $0) }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }
}
