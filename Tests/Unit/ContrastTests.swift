import XCTest

/// Locks the "legible and clear" contract for every JSLY×Claude palette.
/// Pure WCAG 2.x math over the literal hex (independent of SwiftUI Color), so a
/// future palette tweak that drops a text token below threshold fails the build.
///   body ink → AAA (≥7:1) · accent-as-text + muted captions → AA (≥4.5:1)
final class ContrastTests: XCTestCase {

    // sRGB → relative luminance
    private func luminance(_ hex: UInt32) -> Double {
        func lin(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let r = lin(Double((hex >> 16) & 0xff) / 255)
        let g = lin(Double((hex >> 8) & 0xff) / 255)
        let b = lin(Double(hex & 0xff) / 255)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    private func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let la = luminance(a), lb = luminance(b)
        let hi = max(la, lb), lo = min(la, lb)
        return (hi + 0.05) / (lo + 0.05)
    }

    /// (name, bg, ink, inkMuted, accent) — mirrors Theme.swift.
    private let palettes: [(String, UInt32, UInt32, UInt32, UInt32)] = [
        ("clay-light",  0xfaf9f5, 0x1f1d1b, 0x6b675e, 0xb8542e),
        ("clay-dark",   0x262320, 0xece6da, 0x9a9384, 0xe2895f),
        ("loam-light",  0xece8de, 0x211f1c, 0x65635b, 0x51702f),
        ("loam-dark",   0x1c1815, 0xe8e0cc, 0x8a8270, 0x97b06f),
        ("dune-light",  0xf3e9d8, 0x33261a, 0x74614c, 0x9c5025),
        ("dune-dark",   0x1a140e, 0xf0e0c0, 0x8a8074, 0xe6976a),
    ]

    func testBodyInkClearsAAA() {
        for (name, bg, ink, _, _) in palettes {
            let r = ratio(ink, bg)
            XCTAssertGreaterThanOrEqual(r, 7.0, "\(name): ink/bg \(String(format: "%.2f", r)):1 < AAA 7:1")
        }
    }

    func testAccentAsTextClearsAA() {
        for (name, bg, _, _, accent) in palettes {
            let r = ratio(accent, bg)
            XCTAssertGreaterThanOrEqual(r, 4.5, "\(name): accent/bg \(String(format: "%.2f", r)):1 < AA 4.5:1")
        }
    }

    func testMutedCaptionsClearAA() {
        for (name, bg, _, muted, _) in palettes {
            let r = ratio(muted, bg)
            XCTAssertGreaterThanOrEqual(r, 4.5, "\(name): muted/bg \(String(format: "%.2f", r)):1 < AA 4.5:1")
        }
    }

    /// Reader typography themes — (name, bg, ink, muted). MIRRORS ReaderTheme.hexes;
    /// keep in sync. `.system` is excluded (it reuses the palettes tested above).
    private let readingThemes: [(String, UInt32, UInt32, UInt32)] = [
        ("sepia", 0xF4ECD8, 0x3D2E1E, 0x6E5A3E),
        ("paper", 0xFBFAF6, 0x1A1A1A, 0x5E5E5E),
        ("oled",  0x000000, 0xD8D8D8, 0x8C8C8C),
    ]

    func testReadingThemeInkClearsAAA() {
        for (name, bg, ink, _) in readingThemes {
            let r = ratio(ink, bg)
            XCTAssertGreaterThanOrEqual(r, 7.0, "\(name): ink/bg \(String(format: "%.2f", r)):1 < AAA 7:1")
        }
    }

    func testReadingThemeMutedClearsAA() {
        for (name, bg, _, muted) in readingThemes {
            let r = ratio(muted, bg)
            XCTAssertGreaterThanOrEqual(r, 4.5, "\(name): muted/bg \(String(format: "%.2f", r)):1 < AA 4.5:1")
        }
    }
}
