import SwiftUI

/// Focus-plus-context concept explorer. Layout contract: docs/ascent-desktop/
/// design/ascent-graph.png (shortcut-free), with one honesty deviation: the
/// backend's domainMix is a tag list, not percentages, so the inspector shows
/// domain tags rather than the comp's illustrative bars. Deterministic radial
/// layout — an 8-node neighborhood needs composition, not a force sim.
nonisolated enum GraphLayout {
    static func positions(count: Int, center: CGPoint, radius: CGFloat) -> [CGPoint] {
        guard count > 0 else { return [] }
        return (0..<count).map { index in
            let angle = (CGFloat(index) / CGFloat(count)) * 2 * .pi - .pi / 2
            return CGPoint(x: center.x + radius * cos(angle),
                           y: center.y + radius * sin(angle))
        }
    }
}

@MainActor @Observable final class GraphModel {
    enum State: Equatable { case idle, loading, ready, failed(String) }

    var focusQuery = ""
    var state: State = .idle
    var concept: ConceptNode?
    var neighbors: [NeighborConcept] = []
    var evidenceText: String?
    var evidenceCite: String?

    func loadByName(_ name: String) async {
        let text = name.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        state = .loading
        do {
            guard let match = try await KGClient.shared.relatedConcepts(query: text, limit: 1).first else {
                state = .failed("No concept matches “\(text)”.")
                return
            }
            await load(conceptId: match.id, from: "focus-field")
        } catch {
            state = .failed("Couldn't reach the graph. Try again.")
        }
    }

    func load(conceptId: Int, from origin: String) async {
        state = .loading
        Track.event("graph_node_explored", ["conceptId": String(conceptId), "from": origin])
        do {
            let response = try await KGClient.shared.neighbors(conceptId: conceptId, limit: 8)
            concept = response.concept
            neighbors = response.neighbors
            state = .ready
            await loadEvidence(for: response.concept.name ?? "")
        } catch {
            state = .failed("Couldn't load the neighborhood. Try again.")
        }
    }

    private func loadEvidence(for name: String) async {
        evidenceText = nil
        evidenceCite = nil
        guard !name.isEmpty,
              let hit = try? await LiveKG().search(query: name, bookSlug: nil, topK: 1).first else { return }
        evidenceText = String((hit.chunk.text ?? "").prefix(220))
        let book = hit.chunk.bookTitle ?? hit.chunk.bookSlug ?? "Source"
        evidenceCite = hit.chunk.pageStart.map { "\(book), p.\($0)" } ?? book
    }
}

struct GraphExplorerView: View {
    @State private var model = GraphModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var fieldFocused: Bool

    private static let seedConcept = "perlin noise"

    var body: some View {
        HStack(spacing: 0) {
            canvasArea
            Divider().overlay(MacTheme.edge)
            inspector.frame(width: 316)
        }
        .background(MacTheme.bg)
        .task {
            // Ask's related rail hands off the exact concept id — loading by id
            // skips the fuzzy name re-resolution, which can land on a different
            // concept ("retrieval systems" once resolved to "designing systems").
            if let idText = KGStore.get("graph.focus.id"), let conceptId = Int(idText) {
                KGStore.set("graph.focus.id", "")
                KGStore.set("graph.focus.name", "")
                await model.load(conceptId: conceptId, from: "ask-related")
            } else if let focus = KGStore.get("graph.focus.name"), !focus.isEmpty {
                KGStore.set("graph.focus.name", "")
                await model.loadByName(focus)
            } else if model.state == .idle {
                await model.loadByName(Self.seedConcept)
            }
        }
    }

    private var canvasArea: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                graphCanvas(size: proxy.size)
                crumb
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var crumb: some View {
        Group {
            switch model.state {
            case .ready:
                Text("graph › ")
                    .foregroundColor(MacTheme.inkMuted)
                + Text(model.concept?.name ?? "")
                    .foregroundColor(MacTheme.ink)
                + Text(" · \(model.neighbors.count) neighbors")
                    .foregroundColor(MacTheme.inkMuted)
            case .loading:
                Text("loading neighborhood…").foregroundColor(MacTheme.inkMuted)
            case .failed(let message):
                Text(message).foregroundColor(MacTheme.warn)
            case .idle:
                Text("").foregroundColor(MacTheme.inkMuted)
            }
        }
        .font(MacTheme.mono(11))
        .padding(EdgeInsets(top: 16, leading: 22, bottom: 0, trailing: 0))
    }

    private func graphCanvas(size: CGSize) -> some View {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = min(size.width, size.height) * 0.34
        let points = GraphLayout.positions(count: model.neighbors.count,
                                           center: center, radius: radius)
        return Canvas { context, _ in
            for (index, neighbor) in model.neighbors.enumerated() {
                let point = points[index]
                let weight = CGFloat(neighbor.edgeWeight ?? 0.5)
                var edge = Path()
                edge.move(to: center)
                edge.addLine(to: point)
                context.stroke(edge, with: .color(MacTheme.edgeStrong.opacity(0.7)),
                               lineWidth: 1 + weight * 1.8)
                let nodeRadius = 9 + weight * 9
                let nodeRect = CGRect(x: point.x - nodeRadius, y: point.y - nodeRadius,
                                      width: nodeRadius * 2, height: nodeRadius * 2)
                context.fill(Path(ellipseIn: nodeRect),
                             with: .color(MacTheme.pass.opacity(0.45 + weight * 0.45)))
                context.draw(
                    Text(neighbor.name ?? "—")
                        .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkSoft),
                    at: CGPoint(x: point.x, y: point.y + nodeRadius + 13))
            }
            if model.concept != nil {
                let focusRect = CGRect(x: center.x - 28, y: center.y - 28, width: 56, height: 56)
                context.fill(Path(ellipseIn: focusRect), with: .color(MacTheme.accent))
                context.draw(
                    Text(model.concept?.name ?? "")
                        .font(MacTheme.mono(12)).foregroundColor(MacTheme.ink),
                    at: CGPoint(x: center.x, y: center.y + 46))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { location in
            guard let index = points.enumerated()
                .min(by: { hypot($0.1.x - location.x, $0.1.y - location.y)
                         < hypot($1.1.x - location.x, $1.1.y - location.y) }),
                hypot(index.1.x - location.x, index.1.y - location.y) < 44,
                index.0 < model.neighbors.count else { return }
            refocus(model.neighbors[index.0])
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: model.concept?.id)
    }

    private func refocus(_ neighbor: NeighborConcept) {
        Task { await model.load(conceptId: neighbor.id, from: "canvas") }
    }

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 16) {
            TextField("", text: $model.focusQuery,
                      prompt: Text("focus a concept").foregroundColor(MacTheme.inkDim))
                .textFieldStyle(.plain)
                .font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
                .padding(.horizontal, 11).padding(.vertical, 8)
                .background(MacTheme.bg)
                .overlay(RoundedRectangle(cornerRadius: 7)
                    .stroke(fieldFocused ? MacTheme.accent : MacTheme.edgeStrong,
                            lineWidth: fieldFocused ? 2 : 1))
                .focused($fieldFocused)
                .onSubmit { Task { await model.loadByName(model.focusQuery) } }

            if let concept = model.concept {
                VStack(alignment: .leading, spacing: 4) {
                    eyebrow("Concept")
                    Text(concept.name ?? "—")
                        .font(MacTheme.display(22)).foregroundColor(MacTheme.ink)
                }
                if let domains = concept.domainMix, !domains.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("Domains")
                        FlowLayout(spacing: 6) {
                            ForEach(domains, id: \.self) { domain in
                                Text(domain)
                                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                                    .padding(.horizontal, 9).padding(.vertical, 3)
                                    .overlay(Capsule().stroke(MacTheme.edgeStrong))
                            }
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 0) {
                    eyebrow("Neighbors · edge weight").padding(.bottom, 6)
                    ForEach(model.neighbors) { neighbor in
                        Button { refocus(neighbor) } label: {
                            HStack {
                                Text(neighbor.name ?? "—")
                                    .font(.system(size: 12)).foregroundColor(MacTheme.inkSoft)
                                Spacer()
                                if let weight = neighbor.edgeWeight {
                                    Text(String(format: "%.2f", weight))
                                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                                }
                            }
                            .padding(.vertical, 6)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(MacTheme.edge).frame(height: 1)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                if let evidence = model.evidenceText {
                    VStack(alignment: .leading, spacing: 8) {
                        eyebrow("Evidence")
                        Text("“\(evidence)”")
                            .font(.system(size: 12).italic()).foregroundColor(MacTheme.inkSoft)
                            .lineSpacing(4)
                            .padding(.leading, 12)
                            .overlay(alignment: .leading) {
                                Rectangle().fill(MacTheme.accent.opacity(0.55)).frame(width: 2)
                            }
                        if let cite = model.evidenceCite {
                            Button {
                                Track.event("citation_opened", ["from": "graph"])
                            } label: {
                                Text(cite)
                                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.ink)
                                    .padding(.horizontal, 8).padding(.vertical, 2)
                                    .overlay(Capsule().stroke(MacTheme.accent.opacity(0.55)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else {
                Text("Focus a concept to open its neighborhood.")
                    .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkMuted)
            }
            Spacer()
        }
        .padding(22)
        .background(MacTheme.surface)
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text.uppercased())
            .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
    }
}
