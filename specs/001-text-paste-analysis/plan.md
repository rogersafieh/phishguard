# Implementation Plan: Text Paste Analysis

**Branch**: `001-text-paste-analysis` | **Date**: 2026-11-19 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `specs/001-text-paste-analysis/spec.md`

**Constitution**: [v2.0.0](../../.specify/memory/constitution.md)

## Summary

Deliver the end-to-end "paste a suspicious message → get a trustworthy categorical
risk report" path for PhishGuard AI's Hebrew-first Android MVP. The client is a Flutter
app with a layered architecture (presentation → application → domain → data). Analysis
runs through a project-owned HTTPS proxy that fronts an LLM provider; provider API keys
never reach the device. The AI response is validated against a fixed schema; anything
else is treated as a failure. Cancellation is explicit, idempotency is enforced by
client-generated requestId, and the app behaves honestly when offline (compose yes,
send blocked until network returns — no auto-send). Reports are session-only in this
slice; durable local history is a later slice.

Technical approach, in one line: **Flutter + Riverpod + Dio + freezed on the client,
TypeScript on Cloudflare Workers (compatibility_date 2026-11-17 or later) calling
Anthropic Claude Haiku 5.5 on the proxy with a one-shot Sonnet 5.5 retry on refusal,
schema-validated structured output, connection-close cancellation propagation via
explicit `request.signal` chaining into the SDK, Durable Object per install token
for atomic persistent rate limiting, and a global Durable Object for cost control
using reserve-and-reconcile.**

## Technical Context

**Language/Version** — Client: Dart 3.5+ / Flutter 3.24+ (pinned via `pubspec.yaml`
`environment.sdk ^3.13.7` already present; bump to the Flutter stable at plan-sign
time and record the exact version in `pubspec.lock`). Proxy: TypeScript 5.x on the
Cloudflare Workers runtime (`@cloudflare/workers-types`).

**Primary Dependencies** —
- *Client*: `flutter_riverpod` (state), `go_router` (navigation), `dio` + `dio_cache_interceptor` (http + cancellation tokens), `freezed` + `json_serializable` + `build_runner` (immutable models and codegen), `connectivity_plus` (offline detection), `flutter_localizations` + `intl` (Hebrew/English ARB), `uuid` (requestId).
- *Client dev*: `mocktail` (mocks, no codegen), `golden_toolkit` (optional for Hebrew RTL golden tests), `very_good_analysis` (stricter lints on top of `flutter_lints`).
- *Proxy*: `@anthropic-ai/sdk` (Claude), `zod` (schema validation), `@cloudflare/workers-types`, `itty-router` (routing). Cloudflare runtime bindings: Durable Object class `InstallRateLimiter` (one instance per install token, atomic persistent sliding window), Durable Object class `IpRateLimiter` (one instance per client IP, backup against bulk token rotation), Durable Object class `CostCeiling` (single named instance, reserve-and-reconcile for the daily $ cap with stale-reservation expiry). `wrangler.toml` pins `compatibility_date = "2026-11-17"` (or later) and `compatibility_flags = ["nodejs_compat"]` for the Anthropic SDK and `AbortSignal.timeout()`.

**Storage** — Not applicable in this slice. Session memory only (Riverpod providers).
Durable encrypted SQLite comes in the history slice.

**Testing** —
- Client: `flutter_test` for unit + widget; `integration_test` for the single end-to-end happy/failure/offline flow; `mocktail` for service doubles.
- Proxy: `vitest` + `miniflare` (local Workers emulator) for schema validation and cancel-endpoint unit tests.
- Corpus: a text-only evaluation set of 100 messages under `test/corpus/text_corpus_v1/` with a `manifest.json` (id, lang, label, text) — authored for this project. Checked in, re-runnable, no PII.

**Target Platform** — Android 10 (API 29) and above. Portrait and landscape phones;
widths 360–480 lg px for MVP acceptance. iOS/Web/desktop: explicitly out of scope.

**Project Type** — Mobile app (Flutter) + lightweight proxy (TS Worker). This repo
holds the client; the Worker code lives in `server/` of the same repo for simplicity
and to let the constitution's gates apply uniformly.

**Performance Goals** —
- p95 analysis latency ≤ 15 s on stable broadband (PRD NFR-01, spec SC-002).
- UI transition from "confirm upload" tap to a visible progress indicator: ≤ 300 ms (PRD NFR-03).
- First meaningful paint of the home screen on cold start: ≤ 1.5 s on the baseline device.

**Constraints** —
- Hebrew-first RTL, mixed-bidi correctness on URL hostnames (NFR-14).
- No provider API keys in the app bundle (NFR-04, Constitution III).
- No clickable links from suspicious content anywhere (NFR-13, Constitution III).
- AI output validated against a fixed JSON schema; non-conforming responses are failures, never reports (NFR-12, Constitution III).
- Explicit consent per upload (Constitution II).
- Baseline device for perf claims: **Xiaomi Redmi Note 11** (Android 13, 4 GB RAM) — picked because the course lab has one available and it sits at the lower end of the declared minimum (deferred in spec; now confirmed here).

**Scale/Scope** —
- Single user per device, no account.
- Rate limit: ≤ 10 analyses per 10-minute window per install token (PRD NFR-15).
- Daily proxy ceiling: TBD at sign-time based on provider pricing; target ≤ US$5/day cap.
- Slice scope: 3 user-facing screens (Home S01, Input+Consent S02, Report S03), 1 modal ("view the text I analysed"), 1 persistent offline indicator.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Check | Status |
|---|---|---|
| I. PRD Compliance & Traceability | Every spec FR cites a PRD FR/NFR; plan references them in Technical Context and Summary. | **Pass** |
| II. Privacy First — User-Initiated, Explicit Consent | Flow is user-initiated throughout; `POST /v1/analyze` is only invoked after explicit consent; no clipboard polling; FR-015 blocks auto-send on reconnect. | **Pass** |
| III. Security — No Embedded Keys, Validated AI Output, Untrusted Input | Provider keys live only in Cloudflare Worker secrets; client talks HTTPS to the Worker; `zod` schema validation on the Worker + `freezed`/manual schema validator on the client; message text passed to the model as data, model has no tools. | **Pass** |
| IV. Trustworthy Analysis — Categorical Risk, No False Certainty | Risk level is a `RiskLevel` enum of exactly {`low`,`medium`,`high`,`unknown`}; UI renders Hebrew word + icon (no colour-only, no %); report screen is screenshot-safe and does not echo the pasted text by default. | **Pass** |
| V. Hebrew-First Design & Accessibility | `MaterialApp` locale forced to `he`, `textDirection: TextDirection.rtl`; Material 3 semantics labels mandatory; bidi helpers for hostnames; contrast ≥ 4.5:1 and 48 × 48 tap targets enforced by widget tests. | **Pass** |
| VI. Data Minimization & Local-Only Retention | No persistence in this slice; Risk Report entity explicitly carries no full text; `view the text I analysed` reads from session memory, not the report. | **Pass** |
| VII. Engineering Quality — Modular, Tested, Robust | Four-layer architecture with inward dependencies; unit tests on risk mapping, schema validation, redaction, bidi helpers; widget tests on S02 and S03 state transitions; one integration test for the happy / failure / offline paths. `flutter analyze` with zero warnings enforced in CI. | **Pass** |
| VIII. MVP Scope Discipline | Slice ships S01/S02/S03 only; S04/S05/S06 and OCR/QR/chat/share/history/stats deferred; no dead buttons for deferred features anywhere in the diff. | **Pass** |
| IX. Incremental, Verified Development | Slice is one feature branch with discrete, demoable sub-steps (see `quickstart.md`); every merge satisfies the pre-merge gates in the constitution. | **Pass** |

**Result: all gates pass; no Complexity Tracking entries required.**

## Project Structure

### Documentation (this feature)

```text
specs/001-text-paste-analysis/
├── spec.md                     # Feature specification (frozen after /speckit-clarify)
├── plan.md                     # This file (/speckit-plan output)
├── research.md                 # Phase 0 output — provider / library / architecture decisions
├── data-model.md               # Phase 1 output — entities, state machines, validation
├── contracts/                  # Phase 1 output — proxy API contracts
│   ├── analyze.openapi.yaml    # POST /v1/analyze (cancellation via request.signal)
│   ├── risk-report.schema.json # The canonical AI output JSON Schema
│   └── errors.md               # Error envelope and codes
├── quickstart.md               # Phase 1 output — how to run and validate end-to-end
├── checklists/
│   └── requirements.md         # Spec quality checklist (re-validated after /clarify)
└── tasks.md                    # Phase 2 output (/speckit-tasks — NOT created by /speckit-plan)
```

### Source Code (repository root)

```text
lib/
├── main.dart                   # entry point; runs ProviderScope + App
├── app.dart                    # MaterialApp.router, theme, l10n, RTL default
├── core/
│   ├── env/env.dart            # dart-define-sourced constants (API base URL)
│   ├── errors/app_error.dart   # sealed class hierarchy for UI-facing errors
│   └── utils/
│       ├── bidi.dart           # bidi-isolate URL hostnames inside Hebrew runs
│       ├── url_extract.dart    # pure URL finder for FR-005 host extraction
│       └── redact.dart         # PII masking helpers used in logs and snippets
├── data/
│   ├── analysis/
│   │   ├── analysis_api.dart           # Dio client (POST /v1/analyze, cancel)
│   │   ├── analysis_dtos.dart          # freezed DTOs + json_serializable
│   │   └── risk_report_validator.dart  # schema check on top of JSON decode
│   └── connectivity/
│       └── connectivity_service.dart   # connectivity_plus wrapper
├── domain/
│   ├── analysis/
│   │   ├── risk_level.dart             # enum {low, medium, high, unknown}
│   │   ├── risk_report.dart            # domain model (no transport concerns)
│   │   ├── analysis_attempt.dart       # state machine (idle → pending → done/failed/cancelled)
│   │   └── analysis_service.dart       # orchestration (idempotency, cancel, retry gating)
│   └── privacy/
│       └── consent_notice.dart         # static text contracts for the consent step
├── features/
│   ├── home/                           # S01
│   │   ├── home_screen.dart
│   │   └── home_controller.dart
│   ├── input/                          # S02 paste → consent step
│   │   ├── input_screen.dart
│   │   ├── consent_step.dart
│   │   ├── offline_indicator.dart
│   │   └── input_controller.dart
│   └── report/                         # S03 verdict + "view the text I analysed"
│       ├── report_screen.dart
│       ├── view_text_modal.dart
│       └── report_controller.dart
└── l10n/
    ├── app_he.arb                      # Hebrew (primary)
    ├── app_en.arb                      # English (dev + "language outside scope" strings)
    └── l10n.yaml

test/
├── unit/
│   ├── risk_level_test.dart
│   ├── risk_report_validator_test.dart
│   ├── url_extract_test.dart
│   ├── bidi_test.dart
│   ├── redact_test.dart
│   └── analysis_service_test.dart
├── widget/
│   ├── home_screen_test.dart
│   ├── input_screen_test.dart
│   ├── consent_step_test.dart
│   ├── offline_indicator_test.dart
│   └── report_screen_test.dart
└── corpus/
    └── text_corpus_v1/
        ├── manifest.json               # id, lang, label, text per message
        └── messages/                   # 100 .txt files (50 phishing / 50 legit, he+en)

integration_test/
└── paste_to_report_flow_test.dart      # happy + offline + failure + cancel + unknown

server/                                 # project-owned HTTPS proxy
├── src/
│   ├── index.ts                        # Worker entry: itty-router
│   ├── routes/analyze.ts               # orchestrates reserve → upstream (with request.signal) → reconcile; ctx.waitUntil-safe
│   ├── providers/claude.ts             # Anthropic SDK wrapper: claude-haiku-5-5 primary, claude-sonnet-5-5 one-shot retry on refusal, explicit { signal } + per-attempt AbortSignal.timeout, max_tokens 2048, adaptive thinking
│   ├── schemas/risk_report.ts          # zod schema mirroring contracts/risk-report.schema.json
│   ├── durable/install_rate_limiter.ts # DO: per-install 10/600s sliding window, atomic persistent timestamps
│   ├── durable/ip_rate_limiter.ts      # DO: per-IP backup limiter against bulk token rotation
│   ├── durable/cost_ceiling.ts         # DO: reserve-and-reconcile daily $ cap with stale-reservation expiry
│   ├── middleware/limits.ts            # calls InstallRateLimiter.check() + IpRateLimiter.check() + CostCeiling.reserve() in order
│   ├── middleware/auth.ts              # install-token presence check (not a credential)
│   ├── middleware/logging.ts           # requestId + duration + error code only
│   └── scheduled/alert.ts              # hourly cron: query CostCeiling, email/webhook if >50% consumed before 12:00 UTC
├── test/
│   ├── analyze.test.ts                 # includes connection-close cancellation propagation (local via miniflare)
│   ├── refusal_retry.test.ts           # Haiku refusal → one-shot Sonnet retry path, cost reconcile across both
│   ├── install_rate_limiter.test.ts    # concurrent requests same install token → serialised by DO, no over-count
│   ├── cost_ceiling.test.ts            # reserve/reconcile under concurrency; stale-reservation expiry; daily reset; cancellation path still reconciles
│   └── schema.test.ts
├── wrangler.toml                       # compatibility_date = "2026-11-17", DO bindings, cron trigger for alert.ts
└── package.json
```

**Structure Decision**: Mobile-app-plus-proxy layout, kept in a single repository so the
constitution's pre-merge gates apply to both. The Flutter app follows the standard
Flutter project layout with an explicit four-layer split (`core` / `data` / `domain` /
`features`) under `lib/`; test code mirrors the split. The proxy lives beside the app
under `server/` with its own `package.json` and `wrangler.toml`.

## Complexity Tracking

Not needed for this slice. All constitution gates pass without justification entries.
Any later slice that wants to introduce a new layer, a new provider, or a dependency
that touches the message payload MUST revisit this table and record the trade-off.
