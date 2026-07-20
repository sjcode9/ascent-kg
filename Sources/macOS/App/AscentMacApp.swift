import SwiftUI

@main
struct AscentMacApp: App {
    @State private var gated = GateModel.needsGate()

    var body: some Scene {
        WindowGroup {
            if gated {
                AccessGateView { gated = false }
                    .frame(minWidth: 900, minHeight: 640)
            } else {
                AscentRootView()
                    .frame(minWidth: 1100, minHeight: 700)
            }
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button("End Session") { PaneRouter.shared.showColophon = true }
            }
        }
        Settings {
            MacSettingsView()
        }
    }
}
