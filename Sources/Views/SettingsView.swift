import SwiftUI

/// Feature: a real Settings surface — Appearance (theme + mode), Graph
/// connection (access key + base-URL override), and About. Replaces the
/// theme/key controls previously crammed into the menu.
struct SettingsView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = KGStore.get("api.key") ?? ""
    @State private var apiBase = KGStore.get("api.base") ?? ""
    @State private var profileName = KGStore.get("profile.name") ?? ""

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    header
                    AppearanceControl()   // provides its own "APPEARANCE" header
                    section("GRAPH CONNECTION") { connectionFields }
                    section("PROFILE") { profileFields }
                    section("ABOUT") { about }
                }
                .padding(20)
            }
        }
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack {
            Text("Settings").font(.kgGreeting).foregroundStyle(p.ink)
            Spacer()
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .medium))
                    .foregroundStyle(p.inkSoft).frame(width: 44, height: 44).contentShape(Circle())
            }
            .accessibilityLabel("Close")
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.system(.caption2).weight(.semibold)).tracking(0.6).foregroundStyle(p.inkMuted)
            content()
        }
    }

    private var connectionFields: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Access key — needed on device (private backend). The simulator reaches :4000 directly.")
                .font(.kgCaption).foregroundStyle(p.inkSoft)
            field(placeholder: "x-kgm-key", text: $apiKey) { KGStore.set("api.key", $0) }
            Text("Base URL — optional override (blank = default).")
                .font(.kgCaption).foregroundStyle(p.inkMuted)
            field(placeholder: "http://127.0.0.1:4000", text: $apiBase) { KGStore.set("api.base", $0) }
        }
    }

    private var profileFields: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Shown in the home greeting. Leave blank for a plain greeting.")
                .font(.kgCaption).foregroundStyle(p.inkSoft)
            field(placeholder: "Your name (optional)", text: $profileName) { KGStore.set("profile.name", $0) }
        }
    }

    private func field(placeholder: String, text: Binding<String>, onCommit: @escaping (String) -> Void) -> some View {
        TextField(placeholder, text: text)
            .font(.kgMonoSmall).foregroundStyle(p.ink).tint(p.accent)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .padding(.horizontal, 12).frame(minHeight: 44)
            .background(p.surfaceHi, in: RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous).strokeBorder(p.edge, lineWidth: 1))
            .onChange(of: text.wrappedValue) { onCommit(text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("kg-mobile-ios").font(.kgChip).foregroundStyle(p.ink)
            Text("Version \(version) · iOS 27").font(.kgCaption).foregroundStyle(p.inkMuted)
            Text("A knowledge-graph reader over your personal book corpus.").font(.kgCaption).foregroundStyle(p.inkSoft)
        }
    }

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }
}
