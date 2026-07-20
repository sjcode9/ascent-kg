import SwiftUI

/// Clay-dark tokens sampled from the bound KG DS (ds/styles.css, clay + dark).
/// Single source for every macOS surface; hues are verified against the comp
/// screenshots in docs/ascent-desktop/design/ during each feature's evidence step.
nonisolated enum MacTheme {
    static let bg = Color(red: 0.141, green: 0.118, blue: 0.094)         // #241E18
    static let surface = Color(red: 0.165, green: 0.137, blue: 0.110)    // #2A231C
    static let surfaceHi = Color(red: 0.196, green: 0.165, blue: 0.133)  // #322A22
    static let ink = Color(red: 0.910, green: 0.878, blue: 0.800)        // #E8E0CC
    static let inkSoft = Color(red: 0.788, green: 0.749, blue: 0.663)    // #C9BFA9
    static let inkMuted = Color(red: 0.561, green: 0.522, blue: 0.455)   // #8F8574
    static let inkDim = Color(red: 0.420, green: 0.384, blue: 0.329)     // #6B6254
    static let edge = Color(red: 0.227, green: 0.200, blue: 0.169)       // #3A332B
    static let edgeStrong = Color(red: 0.290, green: 0.255, blue: 0.212) // #4A4136
    static let accent = Color(red: 0.851, green: 0.467, blue: 0.341)     // #D97757
    static let pass = Color(red: 0.541, green: 0.647, blue: 0.400)       // #8AA566
    static let secondary = Color(red: 0.788, green: 0.541, blue: 0.369)  // #C98A5E
    static let warn = Color(red: 0.878, green: 0.714, blue: 0.361)       // #E0B65C

    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .serif) }
    static func mono(_ size: CGFloat) -> Font { .system(size: size, weight: .regular, design: .monospaced) }
}
