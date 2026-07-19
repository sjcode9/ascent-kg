# Ascent — Backend API Contract

The app is a client of a private knowledge-graph RAG service. This documents the
facade the app consumes — URLs, verbs, auth, bodies, and the SSE vocabulary —
per the gateway pattern: contract public, implementation private.

**Base URL:** user-configurable (Settings → Graph Connection, `api.base`).
**Auth:** `x-kgm-key: <access key>` header on every request (keys issued personally
by the owner). The service also rate-limits.

## Endpoints

| Method | Path | Purpose | Body / params |
|---|---|---|---|
| POST | `/api/v1/rag` | Fast single-pass answer (SSE) | `query` (≤500 chars), `history` (≤6 `{role, content}`), `threadId?`, `bookSlug?` (hard scope), `extractive?` (quote-only mode) |
| POST | `/api/v1/agent` | Multi-step agent answer (SSE) | `query`, `history`, `reflection: true` |
| POST | `/api/v1/search` | Full-text corpus search | `query`, `bookSlug?`, `topK` (default 20) |
| GET | `/api/v1/concepts/related` | Related concepts for a seed | query params |
| GET | `/api/v1/concepts/:id/neighbors` | Weighted graph neighbors | — |
| GET | `/api/v1/chunks/:id` | Source text behind a citation | — |
| GET | `/api/v1/books/:slug/toc` | Book chapter TOC | — |
| GET | `/api/v1/books/:slug/chunks` | Book reading stream | paging params |
| GET | `/api/v1/typo-suggestions` | "Did you mean" suggestions | `q` |
| POST | `/api/v1/memory/save-lesson` | Save a kept answer as a lesson | answer payload |
| GET | `/healthz` | Liveness + corpus manifest | — |

## SSE vocabulary

Both streaming routes emit `data:` frames of JSON objects with a `type` field.

**Fast path (`/rag`):** `token` (incremental text), `cite` (one citation),
`intent` / `retrieved` / `verification` (truthful phase signals),
`done` (final `cites[]`, `durationMs`), `refused`, `error`, `failure`.

**Agent path (`/agent`):** `plan`, `agent_start` (`maxIterations`),
`think` (`iteration`), `tool_call` (`tool`, `thought`), `observation`,
`reflexion` / `reflexion_result`, `reflection`, then `answer`
(final `text` + `citations[]`) and `agent_done` (`iterations`, `durationMs`).
The app renders these as a live step ledger.

**Transparency signals:** additive `signal` frames carry per-answer pipeline
disclosures (intent, query rewrite, scope — including `scopeDropped` widening,
retrieval, evidence, grounding). Kinds enumerated in
`Sources/Models/AnswerSignal.swift`.

## Citation shape

```json
{ "n": 1, "book": "ai-engineering", "bookTitle": "AI Engineering",
  "page": 590, "pageStart": 590, "auditStatus": "verbatim",
  "chunkId": 183764, "quote": "…", "heading": "Chapter 6. RAG and Agents" }
```

`auditStatus` ∈ `verbatim | paraphrase | synthesized | unverified` — surfaced
in the UI as audit badges. `quote` appears only when the backend extracted a
real span; the app never fabricates one.

## Errors

Non-2xx responses and stream `error`/`failure` frames map to typed client
errors (`rag_failed`, `agent_failed`, `chunk_failed`, `bad_url`). HTTP 401/403
means a missing or revoked `x-kgm-key`.
