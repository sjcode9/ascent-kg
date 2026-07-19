# Ascent — Architecture

## Client

Swift 6 SwiftUI app, MainActor-isolated app target, zero third-party packages.

| Module | Responsibility |
|---|---|
| `App/` | Entry point (`KGMobileIOSApp`) |
| `API/KGClient.swift` | The only networking layer — REST + SSE over `URLSession`, exposed as `AsyncThrowingStream<KGEvent, Error>`; typed event decoding |
| `Views/` | 13 screens (Ask home, Search, Graph, Related, Library, Book detail, Reader, Reading, History, Notes, Settings, root tabs, appearance) |
| `Components/` | Answer details drawer, source cards, refine dock, did-you-mean, marks |
| `Models/` | 11 `Codable` models + pure helpers (citations, search hits, signals, greeting) |
| `Store/` | Observable stores + services (chat, library, history, books, reading progress, speech, telemetry, ask routing) |
| `Theme/` | Design tokens — palettes (Clay/Loam/Dune × light/dark), type scale, instrument grammar |
| `Track/` | Event tracking helper — every feature ships with tracked events |

**Data flow:** user intent → store → `KGClient.stream(query:depth:bookSlug:…)` →
SSE frames decode to `KGEvent` → store reduces events into message state
(tokens, live agent ledger, citations, transparency signals) → SwiftUI renders.

## System context

```mermaid
flowchart LR
    A["Ascent iOS app<br/>SwiftUI · Swift 6"] -- "HTTPS + x-kgm-key" --> G["Private gateway<br/>auth · rate limit"]
    G --> B["KG-RAG backend<br/>Express · SQLite knowledge graph<br/>hybrid retrieval · verification passes"]
    B --> C[("Book corpus<br/>private")]
    style B fill:#eee,stroke:#999,stroke-dasharray: 5 5
    style C fill:#eee,stroke:#999,stroke-dasharray: 5 5
```

Dashed boxes are private. The knowledge graph acts as the central knowledge
repository; retrieval is graph-guided and combined with document context
before synthesis — the KG-RAG pattern described in *Knowledge Graphs and LLMs
in Action* (ch. 13).

## Why two depths

`fast` is a single-pass retrieve→synthesize→verify pipeline — right for
bounded questions. `agent` hands the question to a multi-step loop (plan,
tool calls, reflexion) — right when a question needs decomposition and
multiple lookups (*AI Engineering*, ch. 6). The client treats depth as a
first-class composer control and renders the loop honestly as a step ledger.
