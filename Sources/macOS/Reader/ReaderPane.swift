import SwiftUI

/// The reading surface. Layout contract: docs/ascent-desktop/design/
/// ascent-reader.png (shortcut-free). Continuous truncated-append reading —
/// each batch appends in place under user control (DI p.717), no fake page
/// flips. Position marks flow into ReadingProgressStore as you go. The Aa
/// popover keeps the two controls that really work against the Clay shell
/// (size, leading); the iOS reader-theme palettes are deferred.
nonisolated enum ReaderMeasure {
    /// ~66 characters at the current type size, clamped to the 50–80ch
    /// comfort band (Design Elements p.579).
    static func width(fontSize: Double) -> CGFloat {
        let approximate = CGFloat(fontSize) * 0.545 * 66
        return min(max(approximate, 460), 760)
    }
}

/// Mac-local reader settings — size + leading only. The iOS
/// ReaderSettingsStore carries the KGPalette theme system, which the Clay
/// shell deliberately doesn't adopt; two knobs don't justify that import.
@MainActor @Observable final class MacReaderSettings {
    static let minSize: Double = 12
    static let maxSize: Double = 19

    var fontSize: Double {
        didSet { KGStore.set("reader.fontSize", String(fontSize)) }
    }
    var lineSpacing: Double {
        didSet { KGStore.set("reader.lineSpacing", String(lineSpacing)) }
    }

    init() {
        fontSize = Double(KGStore.get("reader.fontSize") ?? "") ?? 15
        lineSpacing = Double(KGStore.get("reader.lineSpacing") ?? "") ?? 1.75
    }

    var canShrink: Bool { fontSize > Self.minSize }
    var canEnlarge: Bool { fontSize < Self.maxSize }

    func bumpSize(_ delta: Double) {
        fontSize = min(max(fontSize + delta, Self.minSize), Self.maxSize)
    }
}

struct ReaderPane: View {
    let target: ReaderTarget
    let progress: ReadingProgressStore
    var onBack: () -> Void

    @State private var settings = MacReaderSettings()
    @State private var library = LibraryStore()
    @State private var toc: [TocChapter] = []
    @State private var chunks: [BookChunk] = []
    @State private var originIndex: Int = 0
    @State private var failed = false
    @State private var loadingMore = false
    @State private var showAppearance = false
    @State private var hoveredChunkId: Int?
    @State private var savedChunkIds: Set<Int> = []

    private static let batchSize = 25

    var body: some View {
        HStack(spacing: 0) {
            tocRail
            Divider().overlay(MacTheme.edge)
            stage
        }
        .background(MacTheme.bg)
        .task {
            originIndex = target.fromIndex
            toc = (try? await KGClient.shared.toc(slug: target.slug)) ?? []
            await loadInitial()
        }
    }

    private var currentChapter: TocChapter? {
        let lastIndex = originIndex + max(chunks.count - 1, 0)
        return toc.last { $0.idx <= lastIndex }
    }

    private var tocRail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: onBack) {
                    Text("← \(target.title)")
                        .font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                        .lineLimit(1)
                }
                .buttonStyle(.plain)
                .padding(EdgeInsets(top: 20, leading: 18, bottom: 14, trailing: 12))

                Text("CHAPTERS")
                    .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
                    .padding(.horizontal, 18).padding(.bottom, 8)

                ForEach(toc) { chapter in
                    tocRow(chapter)
                }
            }
        }
        .frame(width: 220)
        .background(MacTheme.surface)
    }

    private func tocRow(_ chapter: TocChapter) -> some View {
        let isCurrent = currentChapter?.idx == chapter.idx
        return Button {
            jump(to: chapter)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(chapter.idx)")
                    .font(MacTheme.mono(9)).foregroundColor(MacTheme.inkDim)
                    .frame(width: 26, alignment: .leading)
                Text(chapter.heading.replacingOccurrences(of: "**", with: ""))
                    .font(.system(size: 12))
                    .foregroundColor(isCurrent ? MacTheme.ink : MacTheme.inkSoft)
                    .lineLimit(1)
            }
            .padding(.horizontal, 18).padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isCurrent ? MacTheme.surfaceHi : .clear)
            .overlay(alignment: .leading) {
                if isCurrent { Rectangle().fill(MacTheme.accent).frame(width: 2) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var stage: some View {
        VStack(spacing: 0) {
            toolbar
            Divider().overlay(MacTheme.edge)
            column
            Divider().overlay(MacTheme.edge)
            footer
        }
        .frame(maxWidth: .infinity)
    }

    private var toolbar: some View {
        HStack {
            Group {
                Text("\(target.title) › ").foregroundColor(MacTheme.inkMuted)
                + Text(currentChapter.map { $0.heading.replacingOccurrences(of: "**", with: "") } ?? "…")
                    .foregroundColor(MacTheme.ink)
            }
            .font(MacTheme.mono(10))
            .lineLimit(1)
            Spacer()
            Button {
                showAppearance.toggle()
                Track.event("appearance_changed", ["opened": "1"])
            } label: {
                Text("Aa")
                    .font(.system(size: 13)).foregroundColor(MacTheme.inkSoft)
                    .padding(.horizontal, 11).padding(.vertical, 4)
                    .background(MacTheme.surfaceHi)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(MacTheme.accent.opacity(0.55)))
                    .cornerRadius(7)
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showAppearance, arrowEdge: .bottom) { appearancePopover }
        }
        .padding(.horizontal, 24)
        .frame(height: 46)
    }

    private var appearancePopover: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("APPEARANCE")
                .font(MacTheme.mono(9)).tracking(1.0).foregroundColor(MacTheme.inkMuted)
            HStack(spacing: 12) {
                Text("size").font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    .frame(width: 56, alignment: .leading)
                stepButton("A−", enabled: settings.canShrink) {
                    settings.bumpSize(-1)
                    Track.event("appearance_changed", ["size": String(settings.fontSize)])
                }
                Text(String(format: "%.0fpt", settings.fontSize))
                    .font(MacTheme.mono(10)).foregroundColor(MacTheme.ink)
                stepButton("A+", enabled: settings.canEnlarge) {
                    settings.bumpSize(1)
                    Track.event("appearance_changed", ["size": String(settings.fontSize)])
                }
            }
            HStack(spacing: 12) {
                Text("leading").font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
                    .frame(width: 56, alignment: .leading)
                leadingButton(1.5)
                leadingButton(1.75)
            }
        }
        .padding(16)
        .frame(width: 240)
        .background(MacTheme.surfaceHi)
    }

    private func stepButton(_ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(MacTheme.mono(10))
                .foregroundColor(enabled ? MacTheme.ink : MacTheme.inkDim)
                .padding(.horizontal, 9).padding(.vertical, 3)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func leadingButton(_ value: Double) -> some View {
        let isActive = abs(settings.lineSpacing - value) < 0.01
        return Button {
            settings.lineSpacing = value
            Track.event("appearance_changed", ["leading": String(value)])
        } label: {
            Text(String(format: "%.2f", value))
                .font(MacTheme.mono(10))
                .foregroundColor(isActive ? MacTheme.ink : MacTheme.inkSoft)
                .padding(.horizontal, 10).padding(.vertical, 3)
                .overlay(RoundedRectangle(cornerRadius: 6)
                    .stroke(isActive ? MacTheme.accent.opacity(0.55) : MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
    }

    private var column: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if failed {
                    HStack(spacing: 10) {
                        Text("Couldn't load this passage.")
                            .font(.system(size: 12)).foregroundColor(MacTheme.warn)
                        Button("Retry") { Task { await loadInitial() } }
                            .buttonStyle(.plain)
                            .font(MacTheme.mono(11)).foregroundColor(MacTheme.ink)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(MacTheme.edgeStrong))
                    }
                    .padding(.top, 40)
                } else if chunks.isEmpty {
                    Text("opening the book…")
                        .font(MacTheme.mono(11)).foregroundColor(MacTheme.inkMuted)
                        .padding(.top, 40)
                } else {
                    passages
                    continueButton
                }
            }
            .frame(width: ReaderMeasure.width(fontSize: settings.fontSize))
            .padding(.vertical, 34)
            .frame(maxWidth: .infinity)
        }
    }

    private var passages: some View {
        ForEach(Array(chunks.enumerated()), id: \.element.id) { position, chunk in
            VStack(alignment: .leading, spacing: 12) {
                if let heading = chunk.heading, !heading.isEmpty,
                   position == 0 || chunks[position - 1].heading != heading {
                    Text(heading.replacingOccurrences(of: "**", with: ""))
                        .font(MacTheme.display(17)).foregroundColor(MacTheme.ink)
                        .padding(.top, position == 0 ? 0 : 10)
                }
                Text(cleaned(chunk.text ?? ""))
                    .font(.system(size: settings.fontSize))
                    .foregroundColor(MacTheme.inkSoft)
                    .lineSpacing((settings.lineSpacing - 1) * settings.fontSize)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                if hoveredChunkId == chunk.id || savedChunkIds.contains(chunk.id) {
                    savePassageButton(chunk)
                }
            }
            .onHover { hovering in
                hoveredChunkId = hovering ? chunk.id : (hoveredChunkId == chunk.id ? nil : hoveredChunkId)
            }
        }
    }

    /// iOS-parity save: passages land in the library and feed Review's
    /// longest-unseen resurfacing. Hover reveals the affordance (desktop idiom).
    private func savePassageButton(_ chunk: BookChunk) -> some View {
        let isSaved = savedChunkIds.contains(chunk.id)
        return Button {
            guard !isSaved else { return }
            let citation = chunk.pageStart.map { "\(target.title), p.\($0)" } ?? target.title
            library.save(SavedItem(kind: .passage,
                                   title: target.title,
                                   body: String(cleaned(chunk.text ?? "").prefix(400)),
                                   citation: citation,
                                   chunkId: chunk.id))
            savedChunkIds.insert(chunk.id)
            Track.event("passage_saved", ["chunkId": String(chunk.id)])
        } label: {
            Text(isSaved ? "Saved to library" : "Save passage")
                .font(MacTheme.mono(9))
                .foregroundColor(isSaved ? MacTheme.pass : MacTheme.inkMuted)
                .padding(.horizontal, 9).padding(.vertical, 3)
                .overlay(RoundedRectangle(cornerRadius: 6)
                    .stroke(isSaved ? MacTheme.pass.opacity(0.6) : MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
    }

    private var continueButton: some View {
        Button {
            Task { await loadMore() }
        } label: {
            Text(loadingMore ? "loading…" : "Continue reading")
                .font(MacTheme.mono(11))
                .foregroundColor(loadingMore ? MacTheme.inkDim : MacTheme.ink)
                .padding(.horizontal, 16).padding(.vertical, 9)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(MacTheme.edgeStrong))
        }
        .buttonStyle(.plain)
        .disabled(loadingMore)
        .padding(.top, 10)
    }

    private var footer: some View {
        HStack {
            Text(footerText).font(MacTheme.mono(10)).foregroundColor(MacTheme.inkMuted)
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(height: 36)
    }

    private var footerText: String {
        guard let last = chunks.last else { return "" }
        var parts: [String] = []
        if let page = last.pageStart { parts.append("p.\(page)") }
        let lastIndex = originIndex + chunks.count
        if let total = target.totalChunks, total > 0 {
            parts.append("chunk \(lastIndex.formatted()) of \(total.formatted())")
            parts.append("\(Int((Double(lastIndex) / Double(total)) * 100))%")
        } else {
            parts.append("chunk \(lastIndex.formatted())")
        }
        return parts.joined(separator: " · ")
    }

    private func cleaned(_ text: String) -> String {
        // PDF-extracted chunks separate every source line with blank lines and
        // carry raw markdown markers. Each chunk reads as one flowing
        // paragraph (chunk spacing provides the rhythm); image refs and
        // heading hashes drop. Display-only — the stored text is untouched.
        text.split(separator: "\n", omittingEmptySubsequences: true)
            .map { line -> String in
                var trimmed = line.trimmingCharacters(in: .whitespaces)
                while trimmed.hasPrefix("#") { trimmed.removeFirst() }
                return trimmed.trimmingCharacters(in: .whitespaces)
            }
            .filter { !$0.hasPrefix("![") && !$0.isEmpty }
            .joined(separator: " ")
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "_", with: "")
    }

    private func loadInitial() async {
        failed = false
        do {
            chunks = try await KGClient.shared.bookChunks(slug: target.slug,
                                                          from: originIndex,
                                                          limit: Self.batchSize)
            markProgress()
        } catch {
            failed = true
        }
    }

    private func loadMore() async {
        loadingMore = true
        defer { loadingMore = false }
        let from = originIndex + chunks.count
        guard let more = try? await KGClient.shared.bookChunks(slug: target.slug,
                                                               from: from,
                                                               limit: Self.batchSize),
              !more.isEmpty else { return }
        chunks.append(contentsOf: more)
        Track.event("reader_page_turned", ["page": String(more.last?.pageStart ?? 0)])
        markProgress()
    }

    private func jump(to chapter: TocChapter) {
        originIndex = chapter.idx
        chunks = []
        Track.event("reader_page_turned", ["page": String(chapter.pageStart ?? 0)])
        Task { await loadInitial() }
    }

    private func markProgress() {
        guard let last = chunks.last else { return }
        progress.mark(slug: target.slug,
                      chunkId: last.id,
                      index: originIndex + chunks.count - 1,
                      page: last.pageStart,
                      heading: last.heading)
    }
}
