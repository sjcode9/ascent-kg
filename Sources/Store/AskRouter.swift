import Foundation

/// A one-shot cross-tab "ask the graph about this" intent. The reader sets it;
/// RootTabView switches to Ask, HomeView submits it (book-scoped), and the
/// presenting Library view dismisses the reading sheets. Observers react to the
/// `pending?.id` CHANGE (via onChange's newValue), so order doesn't matter and a
/// late clear can't drop a dismissal. HomeView is the sole consumer/clearer.
struct AskRequest: Identifiable, Equatable {
    let id = UUID()
    var query: String
    var bookSlug: String?
    var bookTitle: String?
}

@Observable
@MainActor
final class AskRouter {
    var pending: AskRequest?
    /// Reopen a saved conversation as the live chat in the Ask tab (set by the home
    /// Recent-answers rows + the History tab; consumed/cleared by HomeView).
    var resumeThread: SavedThread?

    /// Build a book-scoped "explain this passage" query from a passage excerpt.
    func ask(passage: String, bookSlug: String, bookTitle: String) {
        let excerpt = String(passage.prefix(240)).trimmingCharacters(in: .whitespacesAndNewlines)
        let q = "Explain this passage from \(bookTitle) and how it connects to the book's wider ideas: \"\(excerpt)\""
        pending = AskRequest(query: q, bookSlug: bookSlug, bookTitle: bookTitle)
        Track.event("ask_about_passage", ["slug": bookSlug])
    }

    /// Reopen a saved thread to continue it in the Ask tab.
    func resume(_ thread: SavedThread) { resumeThread = thread }
}
