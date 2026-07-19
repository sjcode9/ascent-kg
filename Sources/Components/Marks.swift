import SwiftUI

/// The Ascent mark — the app's brand glyph, matching the home-screen app icon:
/// three graduated terracotta nodes climbing two edges to a sage-ringed "answer"
/// node (a traversal that arrives). Theme-aware via palette tokens (tracks
/// Clay/Loam/Dune × light/dark); transparent — no ground, sits on the app bg.
/// One mark icon↔app for brand recognition (Designing Interfaces p.557/466).
struct AscentMark: View {
    @Environment(\.kgPalette) private var p
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            // The icon's 1024 geometry, tight-fit (origin 132, side 760) so the
            // mark fills the frame without the home-screen safe margin.
            let o: CGFloat = 132, b: CGFloat = 760
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (x - o) / b * s, y: (y - o) / b * s) }
            func rad(_ v: CGFloat) -> CGFloat { v / b * s }
            func dot(_ c: CGPoint, _ r: CGFloat, _ col: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(col))
            }
            var edges = Path()
            edges.move(to: pt(300, 724)); edges.addLine(to: pt(496, 556)); edges.addLine(to: pt(720, 372))
            ctx.stroke(edges, with: .color(p.ink), style: StrokeStyle(lineWidth: rad(60), lineCap: .round, lineJoin: .round))
            dot(pt(300, 724), rad(70), p.accent.opacity(0.82))   // source (deepest)
            dot(pt(496, 556), rad(92), p.accent)                  // mid
            dot(pt(720, 372), rad(150), p.secondary)              // answer — sage ring
            dot(pt(720, 372), rad(120), p.accent)                 // answer — terracotta
            dot(pt(720, 372), rad(46), p.ink)                     // answer — pip
        }
        .accessibilityHidden(true)   // decorative brand mark
    }
}

/// Menu glyph — three rules [full, full, half], matching the reference crop.
struct MenuGlyph: View {
    let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Capsule().frame(width: 17, height: 2)
            Capsule().frame(width: 17, height: 2)
            Capsule().frame(width: 10, height: 2)
        }
        .foregroundStyle(color)
    }
}
