import SwiftUI

// ════════════════════════════════════════════════════════════════════════════
// THEME ENGINE — JSLY-palette × Claude-iOS fusion.
//
// Bones (Claude iOS):  warm charcoal dark / warm-paper light canvas, a single
//                      warm accent + one secondary signal, glass on the FLOATING
//                      layer only, serif reserved for the large greeting, SF Pro
//                      everywhere else (sans is more legible on-screen for body
//                      text, Designing Interfaces p.544).
// Soul (JSLY palettes): the exact accent/secondary pairings, lifted from
//                      src/shared/styles/jsly-palettes.css and tuned for AAA ink
//                      contrast in BOTH modes (light accents deepened to clear
//                      ≥4.5:1 as text — "legible and clear", the user's bar).
//
// A theme = a FAMILY (Clay / Loam / Dune) with a .light and .dark KGPalette.
// Mode (light / dark / auto) selects the variant. Raw hex lives ONLY here.
// ════════════════════════════════════════════════════════════════════════════

nonisolated struct KGPalette: Sendable {
    let isDark: Bool
    // surfaces
    let bg, surface, surfaceHi: Color
    // ink hierarchy
    let ink, inkSoft, inkMuted: Color
    // hairlines
    let edge, edgeStrong: Color
    // signal colors (state/category only — never carry body text)
    let accent, accentSoft, secondary: Color
    let pass, warn, highlight: Color
    // glass (floating chrome only)
    let glassTint, glassEdge, glassGlow, scrim: Color
}

nonisolated struct KGThemeFamily: Sendable, Identifiable {
    let id: String
    let name: String
    let caption: String
    let light: KGPalette
    let dark: KGPalette
}

// ── The three fusions ───────────────────────────────────────────────────────
nonisolated extension KGThemeFamily {

    /// CLAY — JSLY *editorial* (terracotta + sage) on Claude's warm bones.
    /// Closest to the Claude iOS app. ink/bg ≥12.7:1 (dark) / ≥14:1 (light) — AAA.
    static let clay = KGThemeFamily(
        id: "clay", name: "Clay", caption: "terracotta + sage · closest to Claude",
        light: KGPalette(
            isDark: false,
            bg: Color(hex: 0xfaf9f5), surface: Color(hex: 0xffffff), surfaceHi: Color(hex: 0xf4f1e8),
            ink: Color(hex: 0x1f1d1b), inkSoft: Color(hex: 0x4a4842), inkMuted: Color(hex: 0x6b675e),
            edge: Color(hex: 0x141413, alpha: 0.10), edgeStrong: Color(hex: 0x141413, alpha: 0.18),
            accent: Color(hex: 0xb8542e), accentSoft: Color(hex: 0xd97757, alpha: 0.14),
            secondary: Color(hex: 0x5c7340), pass: Color(hex: 0x5c7340),
            warn: Color(hex: 0xc44a3a), highlight: Color(hex: 0x9a6b00),
            glassTint: Color(hex: 0xffffff, alpha: 0.78), glassEdge: Color(hex: 0x141413, alpha: 0.08),
            glassGlow: Color(hex: 0xd97757, alpha: 0.05), scrim: Color(hex: 0x141413, alpha: 0.35)),
        dark: KGPalette(
            isDark: true,
            bg: Color(hex: 0x262320), surface: Color(hex: 0x302c27), surfaceHi: Color(hex: 0x3a352f),
            ink: Color(hex: 0xece6da), inkSoft: Color(hex: 0xc7c0b1), inkMuted: Color(hex: 0x9a9384),
            edge: Color(hex: 0xece6da, alpha: 0.10), edgeStrong: Color(hex: 0xece6da, alpha: 0.18),
            accent: Color(hex: 0xe2895f), accentSoft: Color(hex: 0xe2895f, alpha: 0.16),
            secondary: Color(hex: 0x9bb07e), pass: Color(hex: 0x9bb07e),
            warn: Color(hex: 0xe8836f), highlight: Color(hex: 0xe0b15c),
            glassTint: Color(hex: 0x302c27, alpha: 0.72), glassEdge: Color(hex: 0xece6da, alpha: 0.09),
            glassGlow: Color(hex: 0xe2895f, alpha: 0.07), scrim: Color(hex: 0x000000, alpha: 0.60)))

    /// LOAM — JSLY *botanical* (olive + copper on warm loam). Most distinctive,
    /// JSLY's own house default. ink/bg ≥12:1 (dark) / ≥13:1 (light) — AAA.
    static let loam = KGThemeFamily(
        id: "loam", name: "Loam", caption: "olive + copper · JSLY botanical",
        light: KGPalette(
            isDark: false,
            bg: Color(hex: 0xece8de), surface: Color(hex: 0xf4f0e6), surfaceHi: Color(hex: 0xe2ddd0),
            ink: Color(hex: 0x211f1c), inkSoft: Color(hex: 0x44423b), inkMuted: Color(hex: 0x65635b),
            edge: Color(hex: 0x211f1c, alpha: 0.10), edgeStrong: Color(hex: 0x211f1c, alpha: 0.18),
            accent: Color(hex: 0x51702f), accentSoft: Color(hex: 0x5d7a44, alpha: 0.16),
            secondary: Color(hex: 0xa05f33), pass: Color(hex: 0x51702f),
            warn: Color(hex: 0xc44a3a), highlight: Color(hex: 0xb07d12),
            glassTint: Color(hex: 0xf4f0e6, alpha: 0.80), glassEdge: Color(hex: 0x211f1c, alpha: 0.08),
            glassGlow: Color(hex: 0x5d7a44, alpha: 0.05), scrim: Color(hex: 0x211f1c, alpha: 0.35)),
        dark: KGPalette(
            isDark: true,
            bg: Color(hex: 0x1c1815), surface: Color(hex: 0x241e16), surfaceHi: Color(hex: 0x2c2823),
            ink: Color(hex: 0xe8e0cc), inkSoft: Color(hex: 0xc4bda8), inkMuted: Color(hex: 0x8a8270),
            edge: Color(hex: 0xe8e0cc, alpha: 0.08), edgeStrong: Color(hex: 0xe8e0cc, alpha: 0.18),
            accent: Color(hex: 0x97b06f), accentSoft: Color(hex: 0x97b06f, alpha: 0.18),
            secondary: Color(hex: 0xd99a64), pass: Color(hex: 0x97b06f),
            warn: Color(hex: 0xe08577), highlight: Color(hex: 0xe0b65c),
            glassTint: Color(hex: 0x241e16, alpha: 0.72), glassEdge: Color(hex: 0xe8e0cc, alpha: 0.08),
            glassGlow: Color(hex: 0x97b06f, alpha: 0.06), scrim: Color(hex: 0x000000, alpha: 0.58)))

    /// DUNE — JSLY *desert* (warm clay + sage). Warmest of the three.
    /// ink/bg ≥9.5:1 (light) / ≥13:1 (dark) — AAA.
    static let dune = KGThemeFamily(
        id: "dune", name: "Dune", caption: "warm clay + sage · JSLY desert",
        light: KGPalette(
            isDark: false,
            bg: Color(hex: 0xf3e9d8), surface: Color(hex: 0xfbf4e3), surfaceHi: Color(hex: 0xe8ddc4),
            ink: Color(hex: 0x33261a), inkSoft: Color(hex: 0x5a4434), inkMuted: Color(hex: 0x74614c),
            edge: Color(hex: 0x3a2a1c, alpha: 0.12), edgeStrong: Color(hex: 0x3a2a1c, alpha: 0.22),
            accent: Color(hex: 0x9c5025), accentSoft: Color(hex: 0xb8693c, alpha: 0.14),
            secondary: Color(hex: 0x6c7e49), pass: Color(hex: 0x6c7e49),
            warn: Color(hex: 0xc4322c), highlight: Color(hex: 0xc47e1f),
            glassTint: Color(hex: 0xfbf4e3, alpha: 0.80), glassEdge: Color(hex: 0x3a2a1c, alpha: 0.08),
            glassGlow: Color(hex: 0xb8693c, alpha: 0.05), scrim: Color(hex: 0x3a2a1c, alpha: 0.35)),
        dark: KGPalette(
            isDark: true,
            bg: Color(hex: 0x1a140e), surface: Color(hex: 0x241e16), surfaceHi: Color(hex: 0x2d251c),
            ink: Color(hex: 0xf0e0c0), inkSoft: Color(hex: 0xd4c4a4), inkMuted: Color(hex: 0x8a8074),
            edge: Color(hex: 0xf0e0c0, alpha: 0.10), edgeStrong: Color(hex: 0xf0e0c0, alpha: 0.22),
            accent: Color(hex: 0xe6976a), accentSoft: Color(hex: 0xe6976a, alpha: 0.18),
            secondary: Color(hex: 0xaebd80), pass: Color(hex: 0xaebd80),
            warn: Color(hex: 0xe85a52), highlight: Color(hex: 0xf0a850),
            glassTint: Color(hex: 0x241e16, alpha: 0.72), glassEdge: Color(hex: 0xf0e0c0, alpha: 0.09),
            glassGlow: Color(hex: 0xe6976a, alpha: 0.07), scrim: Color(hex: 0x000000, alpha: 0.58)))

    static let all: [KGThemeFamily] = [.clay, .loam, .dune]
}

// ── Mode ────────────────────────────────────────────────────────────────────
enum KGMode: String, CaseIterable, Sendable {
    case light, dark, auto
    var label: String { rawValue.capitalized }
}

// ── Store — the persisted choice; @Observable drives reactive repaint ─────────
@Observable
final class ThemeStore {
    var familyId: String { didSet { KGStore.set("theme.family", familyId) } }
    var mode: KGMode { didSet { KGStore.set("theme.mode", mode.rawValue) } }

    init() {
        familyId = KGStore.get("theme.family") ?? "clay"
        mode = KGMode(rawValue: KGStore.get("theme.mode") ?? "auto") ?? .auto
    }

    var family: KGThemeFamily {
        KGThemeFamily.all.first { $0.id == familyId } ?? .clay
    }

    /// Resolve the live palette. `systemDark` comes from the environment so
    /// `.auto` follows the OS appearance with no surprise mid-session flip.
    func palette(systemDark: Bool) -> KGPalette {
        let dark = (mode == .auto) ? systemDark : (mode == .dark)
        return dark ? family.dark : family.light
    }

    /// nil under `.auto` so the system scheme reaches the view tree.
    var preferredScheme: ColorScheme? {
        mode == .auto ? nil : (mode == .dark ? .dark : .light)
    }
}

// ── Palette in the environment (reactive: RootView re-injects on any change) ──
private struct KGPaletteKey: EnvironmentKey {
    static let defaultValue: KGPalette = KGThemeFamily.clay.dark
}
extension EnvironmentValues {
    var kgPalette: KGPalette {
        get { self[KGPaletteKey.self] }
        set { self[KGPaletteKey.self] = newValue }
    }
}

// ── Radii (sharp→soft scale) ──────────────────────────────────────────────────
enum KGRadius {
    static let chip: CGFloat = 22
    static let card: CGFloat = 18
    static let button: CGFloat = 14
    static let composer: CGFloat = 26
    static let circle: CGFloat = 22   // 44pt circular chrome buttons
}

// ── Type — SF Pro everywhere; serif (New York) for the greeting. Roles map to
// Dynamic Type TEXT STYLES so every label scales with the system text size
// (accessibility) instead of being pinned to fixed points.
extension Font {
    /// The ONE serif moment — large enough that serif stays legible on-screen
    /// (Designing Interfaces p.544) while carrying Claude's literary signature.
    static let kgGreeting = Font.system(.title, design: .serif)
    static let kgTitle = Font.system(.headline)
    static let kgBody = Font.system(.body)
    static let kgCaption = Font.system(.footnote)
    static let kgChip = Font.system(.footnote).weight(.medium)
    // Instrument grammar — monospace for the composer field + scope/depth pills.
    static let kgMono = Font.system(.body, design: .monospaced)
    static let kgMonoSmall = Font.system(.subheadline, design: .monospaced).weight(.medium)
    static let kgMonoTiny = Font.system(.caption2, design: .monospaced)   // smallest scalable mono: meta numerals (counts · p.N · % · timings) — Dynamic-Type safe
}

// ── Glass — FLOATING CHROME ONLY; degrades to opaque surface under a11y ────────
struct KGGlass: ViewModifier {
    var cornerRadius: CGFloat
    let palette: KGPalette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return Group {
            if reduceTransparency {
                // Documented iOS-26 glass-contrast fix: solid surface, no blur.
                content.background(palette.surface, in: shape)
                    .overlay(shape.strokeBorder(palette.edgeStrong, lineWidth: 1).allowsHitTesting(false))
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    // CRITICAL: every decorative layer must NOT hit-test, or it
                    // eats taps meant for the controls underneath (composer pills
                    // / menu / send all went dead without this).
                    .overlay(shape.fill(palette.glassTint).allowsHitTesting(false))
                    .overlay(shape.strokeBorder(palette.glassEdge, lineWidth: 1).allowsHitTesting(false))
                    .overlay(alignment: .top) {
                        shape.fill(palette.glassGlow).frame(height: 14).blur(radius: 8)
                            .clipShape(shape).allowsHitTesting(false)
                    }
            }
        }
    }
}

extension View {
    func kgGlass(_ cornerRadius: CGFloat, _ palette: KGPalette) -> some View {
        modifier(KGGlass(cornerRadius: cornerRadius, palette: palette))
    }
}

// ── Color hex helper ──────────────────────────────────────────────────────────
nonisolated extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: alpha)
    }
}
