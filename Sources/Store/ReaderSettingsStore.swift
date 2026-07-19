import SwiftUI

/// Reading surface options. `.system` follows the app palette; the others are
/// reading-comfort surfaces (Designing Interfaces p.523/525: white glows/fatigues
/// → offer sepia + true-dark, always pairing light-on-dark / dark-on-light).
enum ReaderTheme: String, Codable, CaseIterable, Identifiable {
    case system, sepia, paper, oled
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "System"
        case .sepia:  return "Sepia"
        case .paper:  return "Paper"
        case .oled:   return "OLED"
        }
    }

    /// (bg, ink, muted) hex; nil for `.system` (uses the live app palette).
    /// All triples are WCAG-verified by ContrastTests (ink≥AAA, muted≥AA).
    var hexes: (bg: UInt32, ink: UInt32, muted: UInt32)? {
        switch self {
        case .system: return nil
        case .sepia:  return (0xF4ECD8, 0x3D2E1E, 0x6E5A3E)
        case .paper:  return (0xFBFAF6, 0x1A1A1A, 0x5E5E5E)
        case .oled:   return (0x000000, 0xD8D8D8, 0x8C8C8C)
        }
    }

    func bg(_ p: KGPalette) -> Color { hexes.map { Color(hex: $0.bg) } ?? p.bg }
    func ink(_ p: KGPalette) -> Color { hexes.map { Color(hex: $0.ink) } ?? p.ink }
    func muted(_ p: KGPalette) -> Color { hexes.map { Color(hex: $0.muted) } ?? p.inkMuted }
}

/// Persisted, app-wide reader preferences (one set, not per-book) — Designing
/// Interfaces p.537: ship a comfortable default and let the user adjust, don't lock.
@Observable
@MainActor
final class ReaderSettingsStore {
    var fontSize: Double { didSet { persist() } }
    var lineSpacing: Double { didSet { persist() } }
    var theme: ReaderTheme { didSet { persist() } }

    static let minSize = 14.0
    static let maxSize = 26.0
    static let sizeStep = 2.0
    /// tight · normal · relaxed (leading for reading flow)
    static let spacings: [(label: String, value: Double)] = [("Tight", 3), ("Normal", 6), ("Relaxed", 10)]

    private let url: URL

    init(filename: String = "kgm-reader-settings.json") {
        url = Self.fileURL(filename)
        fontSize = 17           // comfortable default (Designing Interfaces p.544)
        lineSpacing = 6
        theme = .system
        load()                  // overrides defaults if a saved file exists
    }

    func bumpSize(_ delta: Double) {
        fontSize = min(Self.maxSize, max(Self.minSize, fontSize + delta))
    }
    var canEnlarge: Bool { fontSize < Self.maxSize }
    var canShrink: Bool { fontSize > Self.minSize }

    private struct Persisted: Codable { var fontSize: Double; var lineSpacing: Double; var theme: ReaderTheme }

    private func load() {
        guard let data = try? Data(contentsOf: url),
              let d = try? JSONDecoder().decode(Persisted.self, from: data) else { return }
        fontSize = d.fontSize; lineSpacing = d.lineSpacing; theme = d.theme
    }
    private func persist() {
        let snap = Persisted(fontSize: fontSize, lineSpacing: lineSpacing, theme: theme)
        guard let data = try? JSONEncoder().encode(snap) else { return }
        try? data.write(to: url, options: .atomic)
    }
    private static func fileURL(_ filename: String) -> URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(filename)
    }
}
