import SwiftUI

/// The machine room. Layout contract: docs/ascent-desktop/design/
/// ascent-settings.png with the tab row collapsed into one honest pane — the
/// comp's visible content (GRAPH CONNECTION / PROFILE / APPEARANCE) fits a
/// single scroll, identical information, no chrome. Settings apply on change;
/// Test connection is the only verb, and its status writes in place.
struct MacSettingsView: View {
    @State private var base = KGStore.get("api.base") ?? ""
    @State private var key = KGStore.get("api.key") ?? ""
    @State private var name = KGStore.get("profile.name") ?? ""
    @State private var settings = MacReaderSettings()
    @State private var probeState: ProbeState = .idle

    enum ProbeState: Equatable {
        case idle, running
        case ok(Int)
        case failed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section("Graph connection") {
                    field("Graph address", text: $base) { KGStore.set("api.base", base) }
                    field("Access key", text: $key) { KGStore.set("api.key", key) }
                    HStack(spacing: 12) {
                        Button {
                            probeState = .running
                            Task {
                                switch await ConnectionProbe.run(base: base, key: key) {
                                case .success(let ms):
                                    probeState = .ok(ms)
                                    Track.event("settings_connection_tested",
                                                ["ok": "1", "latency_ms": String(ms)])
                                case .failure:
                                    probeState = .failed
                                    Track.event("settings_connection_tested", ["ok": "0"])
                                }
                            }
                        } label: {
                            Text("Test connection")
                                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
                                .padding(.horizontal, 13).padding(.vertical, 7)
                                .overlay(RoundedRectangle(cornerRadius: 7).stroke(MacTheme.edgeStrong))
                        }
                        .buttonStyle(.plain)
                        probeStatus
                    }
                }
                Divider().overlay(MacTheme.edge)
                section("Profile") {
                    field("Name — used in the morning greeting", text: $name) {
                        KGStore.set("profile.name", name)
                    }
                }
                Divider().overlay(MacTheme.edge)
                section("Appearance") {
                    HStack(spacing: 12) {
                        Text("reading size")
                            .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                            .frame(width: 90, alignment: .leading)
                        Button("A−") { settings.bumpSize(-1) }
                            .buttonStyle(.plain)
                            .font(MacTheme.mono(10))
                            .foregroundColor(settings.canShrink ? MacTheme.ink : MacTheme.inkDim)
                            .disabled(!settings.canShrink)
                        Text(String(format: "%.0fpt", settings.fontSize))
                            .font(MacTheme.mono(10)).foregroundColor(MacTheme.ink)
                        Button("A+") { settings.bumpSize(1) }
                            .buttonStyle(.plain)
                            .font(MacTheme.mono(10))
                            .foregroundColor(settings.canEnlarge ? MacTheme.ink : MacTheme.inkDim)
                            .disabled(!settings.canEnlarge)
                    }
                    HStack(spacing: 12) {
                        Text("reading leading")
                            .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                            .frame(width: 90, alignment: .leading)
                        ForEach([1.5, 1.75], id: \.self) { value in
                            let isActive = abs(settings.lineSpacing - value) < 0.01
                            Button(String(format: "%.2f", value)) { settings.lineSpacing = value }
                                .buttonStyle(.plain)
                                .font(MacTheme.mono(10))
                                .foregroundColor(isActive ? MacTheme.ink : MacTheme.inkSoft)
                                .padding(.horizontal, 10).padding(.vertical, 3)
                                .overlay(RoundedRectangle(cornerRadius: 6)
                                    .stroke(isActive ? MacTheme.accent.opacity(0.55)
                                                     : MacTheme.edgeStrong))
                        }
                    }
                }
            }
            .padding(26)
        }
        .frame(width: 560, height: 480)
        .background(MacTheme.surface)
    }

    @ViewBuilder private var probeStatus: some View {
        switch probeState {
        case .idle:
            EmptyView()
        case .running:
            Text("reaching graph…")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
        case .ok(let ms):
            HStack(spacing: 7) {
                Circle().fill(MacTheme.pass).frame(width: 7, height: 7)
                Text("connected · \(ms) ms")
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkSoft)
            }
        case .failed:
            Text("couldn't reach the graph — check address and key")
                .font(MacTheme.mono(10)).foregroundColor(MacTheme.warn)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
            content()
        }
    }

    private func field(_ label: String, text: Binding<String>,
                       onCommit: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12)).foregroundColor(MacTheme.ink)
            TextField("", text: text)
                .textFieldStyle(.plain)
                .font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background(MacTheme.bg)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(MacTheme.edgeStrong))
                .onChange(of: text.wrappedValue) { onCommit() }
        }
    }
}
