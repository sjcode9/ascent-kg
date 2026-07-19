import SwiftUI

/// The theme/mode picker — extracted so it can live in the menu sheet now and
/// move into a real Settings screen later. Fires `theme_selected`.
struct AppearanceControl: View {
    @Environment(\.kgPalette) private var p
    @Environment(ThemeStore.self) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("APPEARANCE")
                .font(.system(.caption2).weight(.semibold)).tracking(0.6)
                .foregroundStyle(p.inkMuted)

            HStack(spacing: 10) {
                ForEach(KGThemeFamily.all) { fam in familyPill(fam) }
            }

            Picker("Mode", selection: Binding(
                get: { theme.mode },
                set: { newMode in
                    theme.mode = newMode
                    Track.event("theme_selected", [
                        "family": theme.familyId, "mode": newMode.rawValue,
                        "trigger": "manual", "scheme_at_switch": p.isDark ? "dark" : "light",
                    ])
                })) {
                ForEach(KGMode.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
        }
    }

    private func familyPill(_ fam: KGThemeFamily) -> some View {
        let selected = fam.id == theme.familyId
        return Button {
            theme.familyId = fam.id
            Track.event("theme_selected", [
                "family": fam.id, "mode": theme.mode.rawValue,
                "trigger": "manual", "scheme_at_switch": p.isDark ? "dark" : "light",
            ])
        } label: {
            HStack(spacing: 8) {
                Circle().fill(fam.dark.accent).frame(width: 14, height: 14)
                    .overlay(Circle().fill(fam.dark.secondary).frame(width: 6, height: 6).offset(x: 4, y: 4))
                Text(fam.name).font(.kgChip).foregroundStyle(selected ? p.bg : p.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(selected ? p.accent : p.surfaceHi,
                        in: RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: KGRadius.button, style: .continuous)
                .strokeBorder(selected ? .clear : p.edge, lineWidth: 1))
        }
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
