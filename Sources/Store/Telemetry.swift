import Foundation
import os

/// Instrument-first telemetry (PME contract): the tracked event ships in the same
/// diff as the feature. No backend yet, so the signal is honest + inspectable —
/// a structured os.Logger line plus a persisted open-count/last-opened in KGStore.
/// Swap the `emit` body for a real sink when one exists; the call sites don't change.
enum Telemetry {
    private static let log = Logger(subsystem: "com.jsly.KGMobileIOS", category: "telemetry")
    private static var launchAt = Date()
    private static var firedOpened = false

    /// Capture process-launch time as early as possible (App.init) so `launch_ms`
    /// measures cold-start cost, not time-to-first-view.
    static func markLaunch() { launchAt = Date() }

    /// `app_opened` — fired once per process the first time the UI appears.
    /// Payload follows the product-instrumentation contract (who/what/when):
    /// source, cold_start, theme_family, launch_ms.
    static func appOpened() {
        guard !firedOpened else { return }
        firedOpened = true
        let themeFamily = KGStore.get("theme.family") ?? "clay"
        let launchMs = Int(Date().timeIntervalSince(launchAt) * 1000)
        let count = (Int(KGStore.get("telemetry.app_opened.count") ?? "") ?? 0) + 1
        KGStore.set("telemetry.app_opened.count", String(count))
        KGStore.set("telemetry.app_opened.last", ISO8601DateFormatter().string(from: Date()))
        log.info("app_opened source=home_icon cold_start=true theme_family=\(themeFamily, privacy: .public) launch_ms=\(launchMs, privacy: .public) count=\(count, privacy: .public)")
    }
}
