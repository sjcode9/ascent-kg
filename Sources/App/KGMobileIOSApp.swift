import SwiftUI

@main
struct KGMobileIOSApp: App {
    @State private var theme = ThemeStore()
    @State private var library = LibraryStore()
    @State private var history = HistoryStore()
    @State private var books = BooksStore()
    @State private var reading = ReadingProgressStore()
    @State private var readerSettings = ReaderSettingsStore()
    @State private var askRouter = AskRouter()

    init() { Telemetry.markLaunch() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(theme)
                .environment(library)
                .environment(history)
                .environment(books)
                .environment(reading)
                .environment(readerSettings)
                .environment(askRouter)
        }
    }
}

/// Resolves the live palette from (family, mode, system appearance) and injects
/// it into the environment. Because it reads `theme` (@Observable) and the system
/// colorScheme, any change to either re-runs this body → re-injects the palette →
/// the whole tree repaints. `.auto` follows the OS via `preferredScheme == nil`.
struct RootView: View {
    @Environment(ThemeStore.self) private var theme
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let palette = theme.palette(systemDark: systemScheme == .dark)
        RootTabView()
            .environment(\.kgPalette, palette)
            .preferredColorScheme(theme.preferredScheme)
            .tint(palette.accent)
            // Entry funnel: fire `app_opened` once, the first time the UI appears.
            .task { Telemetry.appOpened() }
    }
}
