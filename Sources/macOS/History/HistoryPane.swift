import SwiftUI

/// Past conversations. Layout contract: docs/ascent-desktop/design/
/// ascent-history.png with one honesty deviation: the comp's "saved only"
/// pill is cut — every thread here IS saved (HistoryStore persists them all),
/// so the pill carried no information. Resume routes to Ask via PaneRouter
/// and reopens the real transcript.
enum HistoryGroup {
    struct Section {
        var label: String
        var items: [SavedThread]
    }

    static func sections(threads: [SavedThread], now: Date = Date()) -> [Section] {
        let calendar = Calendar.current
        let sorted = threads.sorted { $0.savedAt > $1.savedAt }
        var out: [Section] = []
        for thread in sorted {
            let label = dayLabel(for: thread.savedAt, now: now, calendar: calendar)
            if out.last?.label == label {
                out[out.count - 1].items.append(thread)
            } else {
                out.append(Section(label: label, items: [thread]))
            }
        }
        return out
    }

    private static func dayLabel(for date: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "Yesterday" }
        let formatter = DateFormatter()
        if let weekAgo = calendar.date(byAdding: .day, value: -6, to: now), date > weekAgo {
            formatter.dateFormat = "EEEE"
        } else {
            formatter.dateStyle = .medium
        }
        return formatter.string(from: date)
    }
}

struct HistoryPane: View {
    @State private var store = HistoryStore()
    @State private var filter = ""
    @FocusState private var filterFocused: Bool

    private var filtered: [SavedThread] {
        let query = filter.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return store.threads }
        return store.threads.filter { $0.title.lowercased().contains(query) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("", text: $filter,
                      prompt: Text("filter threads").foregroundColor(MacTheme.inkDim))
                .textFieldStyle(.plain)
                .font(MacTheme.mono(12)).foregroundColor(MacTheme.ink)
                .padding(.horizontal, 14).padding(.vertical, 9)
                .background(MacTheme.surfaceHi)
                .overlay(RoundedRectangle(cornerRadius: 9)
                    .stroke(filterFocused ? MacTheme.accent : MacTheme.edgeStrong,
                            lineWidth: filterFocused ? 2 : 1))
                .focused($filterFocused)
                .padding(EdgeInsets(top: 20, leading: 30, bottom: 14, trailing: 30))

            if store.threads.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("No conversations yet.")
                        .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                    Text("Ask the graph — finished threads land here, resumable.")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                }
                .padding(.horizontal, 30).padding(.top, 20)
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(HistoryGroup.sections(threads: filtered).enumerated()),
                                id: \.offset) { _, section in
                            Text(section.label.uppercased())
                                .font(MacTheme.mono(9)).tracking(1.0)
                                .foregroundColor(MacTheme.inkMuted)
                                .padding(EdgeInsets(top: 16, leading: 30, bottom: 4, trailing: 30))
                            ForEach(section.items) { thread in
                                threadRow(thread)
                            }
                        }
                    }
                    .padding(.bottom, 26)
                }
            }
        }
        .background(MacTheme.bg)
    }

    private func threadRow(_ thread: SavedThread) -> some View {
        Button {
            Track.event("history_resumed", ["threadId": thread.id.uuidString])
            PaneRouter.shared.resume(thread)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(thread.savedAt.formatted(.dateTime.hour().minute()))
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    Text(meta(thread))
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    Spacer()
                    Text("resume")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.ink)
                        .padding(.horizontal, 10).padding(.vertical, 2)
                        .overlay(Capsule().stroke(MacTheme.accent.opacity(0.55)))
                }
                Text(thread.title)
                    .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                    .lineLimit(1)
            }
            .padding(EdgeInsets(top: 12, leading: 30, bottom: 12, trailing: 30))
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .bottom) {
                Rectangle().fill(MacTheme.edge).frame(height: 1)
                    .padding(.horizontal, 30)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func meta(_ thread: SavedThread) -> String {
        var parts: [String] = []
        if let depth = thread.depth { parts.append(depth) }
        if let cites = thread.citeCount { parts.append("\(cites) cite\(cites == 1 ? "" : "s")") }
        parts.append("\(thread.turns.count) turns")
        return parts.joined(separator: " · ")
    }
}
