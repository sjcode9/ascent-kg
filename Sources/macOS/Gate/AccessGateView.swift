import SwiftUI

/// The front door. Layout contract: docs/ascent-desktop/design/ascent-access-key.png.
/// Two fields, nothing else collected; Connect always enabled; failure is an
/// inline warn line with the typed input preserved (spec §9: never a blocking modal).
enum GateState: Equatable {
    case idle, reaching, checkingKey, loadingBooks
    case failed(String)
}

@MainActor final class GateModel: ObservableObject {
    @Published var base = KGStore.get("api.base") ?? ""
    @Published var key = ""
    @Published var state: GateState = .idle

    static func needsGate() -> Bool { (KGStore.get("api.key") ?? "").isEmpty }

    func connect() async {
        state = .reaching
        state = .checkingKey
        switch await ConnectionProbe.run(base: base, key: key) {
        case .success(let latencyMs):
            state = .loadingBooks
            Track.event("access_key_submitted", ["ok": "1", "latency_ms": String(latencyMs)])
        case .failure:
            KGStore.set("api.key", "")
            state = .failed("Couldn't reach the graph — check the address and key, then try again.")
            Track.event("access_key_submitted", ["ok": "0"])
        }
    }
}

struct AccessGateView: View {
    @StateObject private var model = GateModel()
    @FocusState private var focus: Field?
    var onConnected: () -> Void

    enum Field { case base, key }

    var body: some View {
        ZStack {
            MacTheme.bg.ignoresSafeArea()
            VStack {
                Spacer()
                brandRow.padding(.bottom, 44)
            }
            sheet
        }
        .onAppear {
            Track.event("first_launch_gate_viewed")
            focus = model.base.isEmpty ? .base : .key
        }
    }

    private var brandRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .foregroundColor(MacTheme.secondary)
            Text("Ascent").font(MacTheme.display(17)).foregroundColor(MacTheme.inkMuted)
        }
        .opacity(0.45)
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("PRIVATE GRAPH ACCESS")
                .font(MacTheme.mono(10)).tracking(1.2).foregroundColor(MacTheme.inkMuted)
            Text("Connect to your graph")
                .font(MacTheme.display(26)).foregroundColor(MacTheme.ink)
            Text("Ascent answers from a private knowledge graph of 58 books — every answer cites its pages. Enter the address and access key you were given. Nothing else is collected.")
                .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                .lineSpacing(4).fixedSize(horizontal: false, vertical: true)

            field("Graph address", text: $model.base, binding: .base, prompt: "https://…")
            field("Access key", text: $model.key, binding: .key, prompt: "kgm_…")
            Text("Issued personally by the graph's owner — ask them for yours.")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)

            if case .failed(let message) = model.state {
                Text(message)
                    .font(.system(size: 12)).foregroundColor(MacTheme.warn)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.updatesFrequently)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Button(action: submit) {
                        Text("Connect to graph")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(MacTheme.bg)
                            .padding(.horizontal, 20).padding(.vertical, 10)
                            .background(MacTheme.accent)
                            .cornerRadius(8)
                    }
                    .buttonStyle(.plain)
                }
                phaseLine
            }
            .padding(.top, 4)

            Divider().overlay(MacTheme.edge)
            HStack {
                Text("Your key stays on this Mac.")
                Spacer()
                Text("Change it later in Settings.")
            }
            .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
        }
        .padding(EdgeInsets(top: 34, leading: 38, bottom: 28, trailing: 38))
        .frame(width: 520)
        .background(MacTheme.surfaceHi)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacTheme.edgeStrong))
        .cornerRadius(12)
        .accessibilityElement(children: .contain)
    }

    private var phaseLine: some View {
        HStack(spacing: 6) {
            phaseSegment("reaching graph", lit: model.state == .reaching)
            separator
            phaseSegment("checking key", lit: model.state == .checkingKey)
            separator
            phaseSegment("loading books", lit: model.state == .loadingBooks)
        }
    }

    private var separator: some View {
        Text("·").font(MacTheme.mono(10)).foregroundColor(MacTheme.inkDim)
    }

    private func phaseSegment(_ label: String, lit: Bool) -> some View {
        Text(label).font(MacTheme.mono(10))
            .foregroundColor(lit ? MacTheme.inkSoft : MacTheme.inkDim)
    }

    private func field(_ label: String, text: Binding<String>, binding: Field, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label).font(.system(size: 12)).foregroundColor(MacTheme.ink)
            TextField("", text: text, prompt: Text(prompt).foregroundColor(MacTheme.inkDim))
                .textFieldStyle(.plain)
                .font(MacTheme.mono(12))
                .foregroundColor(MacTheme.ink)
                .padding(.horizontal, 13).padding(.vertical, 11)
                .background(MacTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(focus == binding ? MacTheme.accent : MacTheme.edgeStrong,
                                lineWidth: focus == binding ? 2 : 1)
                )
                .focused($focus, equals: binding)
                .onSubmit(submit)
        }
    }

    private func submit() {
        Task {
            await model.connect()
            if model.state == .loadingBooks { onConnected() }
        }
    }
}
