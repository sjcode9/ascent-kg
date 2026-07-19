<p align="center">
  <img src="Sources/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="110" alt="Ascent app icon" />
</p>

<h1 align="center">Ascent</h1>

<p align="center"><strong>Ask anything across an entire AI/engineering book library — streaming answers with page-level citations, powered by a private knowledge-graph RAG backend.</strong></p>

<p align="center">Swift 6 · iOS 26+ · SwiftUI · zero third-party dependencies · XcodeGen · MIT</p>

---

<!-- stats:start -->
**58 books · 64,187 concepts · 31,175 chunks · 3,343,239 edges** — live counts from the private knowledge graph, refreshed at every export.
<!-- stats:end -->

## Demo

| `fast` — single-pass, streamed | `agent` — multi-step loop (ledger at 1.25×) |
|---|---|
| ![Fast: tokens stream in, citations render as source cards](docs/screenshots/demo-ask.gif) | ![Agent: live step ledger — plan, retrieve, grade, re-retrieve — then a cited answer](docs/screenshots/demo-agent.gif) |

| Ask | Agent mode | Quote-only | Graph |
|---|---|---|---|
| ![Ask home](docs/screenshots/ask-home.png) | ![Agent step ledger](docs/screenshots/ask-agent-ledger.png) | ![Verbatim answer](docs/screenshots/ask-quote-only.png) | ![Graph neighbors](docs/screenshots/graph.png) |

<details>
<summary>Full gallery (Clay theme, dark)</summary>

| | |
|---|---|
| ![Cited answer](docs/screenshots/ask-answer.png) | ![Scope menu](docs/screenshots/composer-scope-menu.png) |
| ![Transparency drawer](docs/screenshots/answer-details.png) | ![Search facets](docs/screenshots/search-facets.png) |
| ![Reader](docs/screenshots/reader.png) | ![Library](docs/screenshots/library.png) |
| ![Settings dark](docs/screenshots/settings-clay-dark.png) | ![History](docs/screenshots/history.png) |

</details>

## What it does

- **Ask across the whole library** — questions stream back over SSE with page-level `(Book, p.N)` citations and tappable source cards. Quoted passages appear only when the backend returns them — never fabricated.
- **Two depths: `fast` and `agent`** — single-pass retrieval by default; agent depth runs the backend's multi-step loop and renders a **live step ledger** in the thread (`plan → think → tool_call → observation → reflexion → done`). Escalate when a question needs decomposition and multiple lookups.
- **Book scoping** — a composer scope pill hard-filters retrieval to one book. Auto-scoping is transparent: answers disclose "auto-scoped to X" or "widened — dropped X (low confidence)".
- **Quote-only verbatim mode** — extractive answers assembled from verbatim source spans with zero LLM synthesis; mutually exclusive with agent depth (the composer enforces it visibly); verbatim-audit badges on every source card.
- **Answer transparency drawer** — per-answer pipeline signals (intent, query rewrite, scope, retrieval, evidence, grounding) so every answer shows its work.
- Also: concept-graph exploration (related concepts, weighted neighbors), an in-app book reader with chapter TOC, library with reading progress, resumable ask history, spaced review, on-device voice dictation, and a11y-audited components.

## Architecture

Native SwiftUI (Swift 6, MainActor-isolated app target) over a hand-rolled `URLSession` SSE client — no third-party packages. Observable stores own state; `KGClient` exposes the backend as `AsyncThrowingStream<KGEvent, Error>`.

The backend is a private knowledge-graph RAG service (Express + SQLite knowledge graph; hybrid retrieval with verification passes). Its API contract is documented in [docs/API.md](docs/API.md); the system shape is in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md). The implementation stays private by design — this repo is the client.

## Try it live

The app talks to my private backend. Reviewers and recruiters: **ask me for an access URL + key** (see contact on my GitHub profile), then enter both in **Settings → Graph Connection** (`api.base`, `api.key`). Without a key the app builds and runs, but answers require the backend.

## Build from source

Requires a recent Xcode beta (iOS 26 SDK, Swift 6) and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
xcodebuild build -project KGMobileIOS.xcodeproj -scheme KGMobileIOS \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

Or `xcodegen generate && open KGMobileIOS.xcodeproj` and run in Xcode.

## Testing

13 unit test files + 2 UI test files (`Tests/`): SSE event parsing, spaced-review scheduling, contrast/a11y checks, greeting logic, and an XCUITest screenshot tour that produced the gallery above.

```bash
xcodebuild test -project KGMobileIOS.xcodeproj -scheme KGMobileIOS \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -only-testing:KGMobileIOSTests
```

## License

[MIT](LICENSE) © 2026 sjcode9
