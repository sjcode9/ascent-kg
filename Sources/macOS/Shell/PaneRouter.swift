import Foundation
import Observation

/// Where the reader should open: a book plus the absolute chunk index to
/// start from (TocChapter.idx or a ReadingMark.index).
struct ReaderTarget: Equatable {
    var slug: String
    var title: String
    var fromIndex: Int
    var totalChunks: Int?
}

/// Cross-pane navigation. Panes publish intents here; AscentRootView consumes
/// `destination`, LibraryPane consumes `readerTarget`. Single shared instance —
/// the app has exactly one window of panes.
@MainActor @Observable final class PaneRouter {
    static let shared = PaneRouter()

    var destination: Destination?
    var readerTarget: ReaderTarget?
    var askPrefill: String?
    var resumeThread: SavedThread?
    var showColophon = false

    func openReader(_ target: ReaderTarget) {
        readerTarget = target
        destination = .library
        Track.event("reader_opened", ["slug": target.slug, "from": String(target.fromIndex)])
    }

    func openAsk(prefill: String) {
        askPrefill = prefill
        destination = .ask
    }

    func resume(_ thread: SavedThread) {
        resumeThread = thread
        destination = .ask
    }
}
