import SwiftUI

/// The session's close. Layout contract: docs/ascent-desktop/design/
/// ascent-colophon.png. Peak-end rule (Laws of UX p.85–96): the ending shapes
/// the memory, so it lands on value delivered — REAL event counts from
/// Track's session tally, never invented numbers — and never on friction.
nonisolated enum ColophonCopy {
    static func headline(answers: Int) -> String {
        switch answers {
        case 0: return "A quiet session."
        case 1: return "One answer, every page cited."
        default: return "\(answers) answers, every page cited."
        }
    }
}

struct ColophonCard: View {
    var onDone: () -> Void
    @State private var shared = false

    private var answers: Int { Track.sessionCounts["query_submitted"] ?? 0 }
    private var cites: Int { Track.sessionCounts["citation_opened"] ?? 0 }
    private var concepts: Int { Track.sessionCounts["graph_node_explored"] ?? 0 }
    private var passages: Int { Track.sessionCounts["reader_page_turned"] ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("SESSION · TODAY")
                .font(MacTheme.mono(9)).tracking(1.1).foregroundColor(MacTheme.inkMuted)
            Text(ColophonCopy.headline(answers: answers))
                .font(MacTheme.display(22)).foregroundColor(MacTheme.ink)
            VStack(spacing: 0) {
                statRow("Questions asked", answers)
                statRow("Citations opened", cites)
                statRow("Concepts explored", concepts)
                statRow("Passages read", passages)
            }
            Text("answers grounded in 58 books · your key stays on this Mac")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
            HStack(spacing: 10) {
                Button {
                    shareCard()
                } label: {
                    Text(shared ? "Copied to clipboard" : "Share card")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(shared ? MacTheme.ink : MacTheme.bg)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(shared ? MacTheme.surfaceHi : MacTheme.accent)
                        .overlay(RoundedRectangle(cornerRadius: 8)
                            .stroke(shared ? MacTheme.pass.opacity(0.6) : .clear))
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
                Button(action: onDone) {
                    Text("Done")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(MacTheme.edgeStrong))
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 4)
        }
        .padding(EdgeInsets(top: 30, leading: 34, bottom: 26, trailing: 34))
        .frame(width: 480)
        .background(MacTheme.surfaceHi)
        .onAppear { Track.event("session_summary_viewed") }
    }

    private func statRow(_ label: String, _ value: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.system(size: 12)).foregroundColor(MacTheme.inkSoft)
            Spacer()
            Text("\(value)").font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(MacTheme.edge).frame(height: 1) }
    }

    private func shareCard() {
        let renderer = ImageRenderer(content: shareImageContent)
        renderer.scale = 2
        if let image = renderer.nsImage {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.writeObjects([image])
            shared = true
            Track.event("answer_share_clicked", ["format": "card"])
        }
    }

    private var shareImageContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ASCENT · SESSION")
                .font(MacTheme.mono(9)).tracking(1.1).foregroundColor(MacTheme.inkMuted)
            Text(ColophonCopy.headline(answers: answers))
                .font(MacTheme.display(20)).foregroundColor(MacTheme.ink)
            Text("\(answers) questions · \(cites) citations · \(concepts) concepts · \(passages) passages")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
            Text("every answer cites its pages")
                .font(MacTheme.mono(9)).foregroundColor(MacTheme.inkMuted)
        }
        .padding(28)
        .frame(width: 460)
        .background(MacTheme.bg)
    }
}
