import SwiftUI

/// A small note editor for a saved passage — one brief field with a short
/// placeholder (Designing Interfaces p.939: keep input prompts brief). Shared by
/// the reader (tap a highlight's note glyph) and Library ▸ Saved (swipe → Note).
struct NoteEditorView: View {
    @Environment(\.kgPalette) private var p
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryStore.self) private var lib
    let item: SavedItem
    @State private var text = ""

    var body: some View {
        ZStack {
            p.bg.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Note").font(.kgTitle).foregroundStyle(p.ink)
                    Spacer()
                    Button { lib.updateNote(item.id, text); dismiss() } label: {
                        Text("Save").font(.kgChip).foregroundStyle(p.accent)
                            .padding(.horizontal, 14).padding(.vertical, 7).background(p.accentSoft, in: Capsule())
                    }.accessibilityLabel("Save note")
                }

                // What you're annotating (context).
                Text(item.title).font(.kgChip).foregroundStyle(p.accent).lineLimit(1)
                Text(item.body).font(.kgCaption).foregroundStyle(p.inkMuted).lineLimit(3).textSelection(.enabled)

                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Add a note…").font(.kgBody).foregroundStyle(p.inkMuted)
                            .padding(.top, 8).padding(.leading, 5).allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .font(.kgBody).foregroundStyle(p.ink)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 120)
                        .accessibilityLabel("Note text")
                }
                .padding(6)
                .background(p.surface, in: RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: KGRadius.card, style: .continuous).strokeBorder(p.edge, lineWidth: 1))

                Spacer(minLength: 0)
            }
            .padding(20)
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .onAppear { text = item.note ?? "" }
    }
}
