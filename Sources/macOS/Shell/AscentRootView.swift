import SwiftUI

/// The workspace shell. Sidebar contract: docs/ascent-desktop/design/ascent-ask.png —
/// six flat destinations one jump away (fully connected nav), recents from
/// HistoryStore, live connection footer. No icons; the grammar is typographic.
enum Destination: String, CaseIterable, Identifiable {
    case ask, search, graph, library, review, history

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

struct AscentRootView: View {
    @State private var selection: Destination = .ask
    @State private var history = HistoryStore()
    @State private var router = PaneRouter.shared

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 220, ideal: 236, max: 280)
        } detail: {
            detailPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(MacTheme.bg)
        }
        .onChange(of: router.destination) {
            if let destination = router.destination {
                selection = destination
                router.destination = nil
            }
        }
        .sheet(isPresented: Binding(get: { router.showColophon },
                                    set: { router.showColophon = $0 })) {
            ColophonCard { router.showColophon = false }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.system(size: 13))
                    .foregroundColor(MacTheme.secondary)
                Text("Ascent").font(MacTheme.display(15)).foregroundColor(MacTheme.ink)
            }
            .padding(.horizontal, 18).padding(.bottom, 16)

            VStack(spacing: 2) {
                ForEach(Destination.allCases) { dest in
                    navRow(dest)
                }
            }
            .padding(.horizontal, 10)

            if !history.threads.isEmpty {
                Text("RECENT")
                    .font(MacTheme.mono(9)).tracking(1.1)
                    .foregroundColor(MacTheme.inkMuted)
                    .padding(EdgeInsets(top: 20, leading: 20, bottom: 8, trailing: 20))
                VStack(spacing: 1) {
                    ForEach(history.threads.prefix(4)) { thread in
                        Text(thread.title)
                            .font(.system(size: 12)).foregroundColor(MacTheme.inkSoft)
                            .lineLimit(1).truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 6) {
                Divider().overlay(MacTheme.edge)
                HStack(spacing: 7) {
                    Circle().fill(MacTheme.pass).frame(width: 7, height: 7)
                    Text(host).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
                .padding(.top, 8)
                Text("58 books · settings")
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    .padding(.leading, 14)
            }
            .padding(EdgeInsets(top: 0, leading: 18, bottom: 14, trailing: 18))
        }
        .padding(.top, 42)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(MacTheme.surface)
        .scrollContentBackground(.hidden)
    }

    private var host: String {
        let base = KGStore.get("api.base") ?? ""
        return base
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "http://", with: "")
    }

    private func navRow(_ dest: Destination) -> some View {
        Button {
            select(dest)
        } label: {
            HStack {
                Text(dest.title)
                    .font(.system(size: 13))
                    .foregroundColor(selection == dest ? MacTheme.ink : MacTheme.inkSoft)
                Spacer()
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(selection == dest ? MacTheme.surfaceHi : .clear)
            .overlay(alignment: .leading) {
                if selection == dest {
                    Rectangle().fill(MacTheme.accent).frame(width: 2)
                }
            }
            .cornerRadius(7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func select(_ dest: Destination) {
        guard selection != dest else { return }
        selection = dest
        Track.event("destination_selected", ["dest": dest.rawValue])
    }

    @ViewBuilder private var detailPane: some View {
        switch selection {
        case .ask: AskView()
        case .search: SearchPane()
        case .graph: GraphExplorerView()
        case .library: LibraryPane()
        case .review: ReviewPane()
        case .history: HistoryPane()
        }
    }
}

/// Shared placeholder body for panes whose build task hasn't landed yet.
/// Truthful copy: names the surface and the plan task that delivers it.
struct PendingPane: View {
    let title: String
    let task: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title).font(MacTheme.display(20)).foregroundColor(MacTheme.inkSoft)
            Text("arrives with build task \(task)")
                .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkMuted)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
