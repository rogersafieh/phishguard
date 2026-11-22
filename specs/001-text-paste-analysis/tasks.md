---
description: "Task list for feature 001-text-paste-analysis"
---

# Tasks: Text Paste Analysis

**Input**: Design documents from `specs/001-text-paste-analysis/`

**Prerequisites**: [plan.md](./plan.md), [spec.md](./spec.md),
[research.md](./research.md), [data-model.md](./data-model.md),
[contracts/](./contracts/), [quickstart.md](./quickstart.md), and the project
constitution at [.specify/memory/constitution.md](../../.specify/memory/constitution.md).

**Tests**: INCLUDED. Per Constitution Principle VII (Engineering Quality) tests
are required where they protect behaviour — unit tests for pure logic, widget
tests for each MVP screen whose state transitions carry user-visible
consequences, and integration tests for the important end-to-end flow. This
list enumerates them alongside implementation rather than ahead of it; tests
MUST be green before each phase checkpoint.

**Organization**: Tasks are grouped by user story so each can be implemented
and demoed independently. User story 1 (US1) is the MVP.

**Branch**: `001-text-paste-analysis`.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on another
  incomplete task).
- **[Story]**: `[US1]`, `[US2]`, `[US3]` for user-story-phase tasks; no label
  for Setup, Foundational, or Polish phases.
- **[OWNER]**: Not a story label — flags a task whose resolution needs a
  project-owner decision (external account, pricing, lab scheduling). The
  implementer cannot complete it alone.
- Every implementation task names an exact file path relative to the repo root.

## Path conventions

Client Flutter app under `lib/` and `test/` + `integration_test/` at repo root.
Project-owned HTTPS proxy under `server/` (TypeScript on Cloudflare Workers).
Full layout is in [plan.md](./plan.md) § "Source Code (repository root)".

---

## Phase 1: Setup (shared infrastructure)

**Purpose**: Project structure, dependencies, dev tooling. No business logic.

- [X] T001 Create Flutter source tree per plan.md: `lib/{core/{env,errors,utils},data/{analysis,connectivity},domain/{analysis,privacy},features/{home,input,report},l10n}` and matching `test/{unit,widget,corpus/text_corpus_v1/messages}` plus `integration_test/` at repo root.
- [X] T002 [P] Update [pubspec.yaml](../../pubspec.yaml) to add client dependencies pinned to current stable majors: `flutter_riverpod`, `go_router`, `dio`, `freezed_annotation`, `json_annotation`, `connectivity_plus`, `intl`, `uuid`, `flutter_localizations` (SDK), and dev deps `build_runner`, `freezed`, `json_serializable`, `mocktail`, `very_good_analysis`. Do NOT install or generate code in this task — just declare.
- [X] T003 [P] Create [analysis_options.yaml](../../analysis_options.yaml) layered: include `package:flutter_lints/flutter.yaml` + `package:very_good_analysis/analysis_options.yaml`; add project overrides only with an inline comment explaining why.
- [X] T004 [P] Create `lib/l10n/l10n.yaml` at repo root wiring `arb-dir: lib/l10n`, `template-arb-file: app_he.arb`, `output-localization-file: app_localizations.dart`, and enable generation in [pubspec.yaml](../../pubspec.yaml) `flutter.generate: true`.
- [X] T005 [P] Create empty but valid `lib/l10n/app_he.arb` (primary) and `lib/l10n/app_en.arb` (secondary) with `@@locale` headers only. Strings will land in later tasks.
- [X] T006 Create `server/` with `package.json` (type: module), `tsconfig.json`, and `wrangler.toml`. The `wrangler.toml` MUST set `compatibility_date = "2026-11-17"` and `compatibility_flags = ["nodejs_compat"]` per research.md §12.
- [X] T007 [P] Add server dev dependencies in `server/package.json`: `@cloudflare/workers-types`, `wrangler`, `typescript`, `vitest`, `@miniflare/vitest-environment-miniflare` (or the current miniflare-vitest shim), and runtime deps `@anthropic-ai/sdk`, `zod`, `itty-router`. Do NOT install yet — declaration only.
- [X] T008 [P] Create `server/.dev.vars.example` listing the env vars the Worker expects: `ANTHROPIC_API_KEY`, `DAILY_CEILING_CENTS`, `DISABLED` (emergency switch, defaults to "false"), `ALERT_WEBHOOK_URL`. Do NOT create `.dev.vars` (it is gitignored).
- [X] T009 [P] Confirm existing root [.gitignore](../../.gitignore) already covers `.env*`, `.specify/feature.json`, `.claude/settings.local.json`, and `server/.dev.vars`; add a server-level `server/.gitignore` for `node_modules/`, `.wrangler/`, `dist/`, `.dev.vars`.

**Checkpoint**: project tree + dependency declarations in place; no code written.

---

## Phase 2: Foundational (blocking prerequisites)

**Purpose**: everything the user stories share. **No user story work begins
until this phase is complete.** The deployment-decision tasks block the
story-phase tasks that touch a live Worker; code-foundational tasks block
their dependent story tasks.

### 2A. Deployment decisions — **owner-blocked**

These must be resolved before any end-to-end run against a live Worker. They
are explicit prerequisites and must not be assumed resolved.

- [ ] T010 [OWNER] Choose the proxy hosting plan: either **Cloudflare Workers Paid** ($5/month, required for Durable Objects) or **fallback FastAPI on Fly.io** (requires a separate plan amendment per research.md §9 / §11). Record the choice in a new `docs/decisions/001-proxy-hosting.md`. If Fly.io is chosen, open follow-up amendment task against plan.md / research.md before any Worker-specific task starts.
- [ ] T011 [OWNER] Provision the Anthropic account and store the API key securely locally (NOT in repo). Document key origin (which organisation, which project) and refusal-fallback account entitlement in `docs/decisions/002-anthropic-account.md`.
- [ ] T012 [OWNER] Decide the daily USD ceiling (default sketch in research.md is $5/day) and convert to `DAILY_CEILING_CENTS`. Record in `docs/decisions/003-daily-ceiling.md`.
- [ ] T013 [OWNER] Pick the per-IP rate limit (research.md §11.3 sketch is 60 req/hour/IP). Record in `docs/decisions/004-ip-rate-limit.md`.
- [ ] T014 [OWNER] Choose the alert destination for the scheduled cost alert — email, Slack webhook, Discord webhook, or no alert. Record the webhook/email in `docs/decisions/005-alert-destination.md` (secret URL goes to `server/.dev.vars`, not the decision doc).
- [ ] T015 [OWNER] Confirm the Xiaomi Redmi Note 11 (Android 13, 4 GB RAM) is available in the course lab for the KPI-5 measurement day; otherwise choose and record an equivalent mid-range Android 10+ device in `docs/decisions/006-baseline-device.md`.
- [ ] T016 [OWNER] Enable Cloudflare Bot Fight Mode + managed WAF rules on the Worker's zone per research.md §11.3. Capture a screenshot of the enabled settings in `docs/decisions/007-edge-safeguards.md`. May be deferred until first deploy but MUST land before SC-003 measurement.

### 2B. Client foundational code

- [X] T017 [P] Create `lib/main.dart` wrapping the app root in `ProviderScope` from `flutter_riverpod` and calling `runApp(const PhishGuardApp())`.
- [X] T018 [P] Create `lib/app.dart` exporting `PhishGuardApp` using `MaterialApp.router` with `locale: const Locale('he')`, `supportedLocales: AppLocalizations.supportedLocales`, `localizationsDelegates: AppLocalizations.localizationsDelegates`, and `builder` wrapping the child in `Directionality(textDirection: TextDirection.rtl, child: child!)` so RTL is the default even when a widget forgets to request it. Themes: Material 3, light; contrast AA by default.
- [X] T019 [P] Create `lib/core/env/env.dart` reading `const String.fromEnvironment('API_BASE_URL')` with a non-null assertion at startup. Document the `flutter run --dart-define=API_BASE_URL=...` requirement in a `//` comment.
- [X] T020 [P] Create `lib/core/errors/app_error.dart` as a sealed Dart class hierarchy: `AppError { Network, Timeout, SchemaInvalid, Refused, RateLimited({Duration retryAfter}), Cancelled, Unauthorized, BadRequest, Internal }`. These map 1:1 to codes in [contracts/errors.md](./contracts/errors.md).
- [X] T021 [P] Create `lib/core/utils/bidi.dart` with a pure function `String bidiIsolateHost(String host)` that wraps the hostname in U+2068 (FSI) and U+2069 (PDI), and an `isHost(String)` predicate. No Flutter imports.
- [X] T022 [P] Create `lib/core/utils/url_extract.dart` with a pure function `List<Uri> extractUrls(String text)` using a strict scheme-prefixed regex. Returns hosts unopened; MUST NOT follow redirects or do any network call. Related data: `data-model.md: UrlFinding.host` (lowercase, no scheme, no path).
- [X] T023 [P] Create `lib/core/utils/redact.dart` with helpers `maskDigits`, `maskEmail`, `maskPhone`, `truncateSnippet(String, int maxLen)`. Pure, no Flutter imports. Used by log interceptors and the `evidenceSnippet` validator (see `data-model.md: RiskReason.evidenceSnippet` — max 120 chars, pre-redacted by server, re-checked on client).
- [X] T024 [P] Create `lib/domain/analysis/risk_level.dart` defining `enum RiskLevel { low, medium, high, unknown }` with `fromWire(String)` + `toWire()` strict parsers that THROW on unknown values. Citation: `data-model.md: RiskReport.riskLevel` (enum of exactly those four).
- [X] T025 [P] Create `lib/data/analysis/analysis_dtos.dart` as `freezed`/`json_serializable` DTOs mirroring [contracts/risk-report.schema.json](./contracts/risk-report.schema.json): `AnalyzeRequest`, `AnalyzeResponse`, `RiskReasonDto`, `UrlFindingDto`, `ErrorEnvelopeDto`. Cite each constrained field: `data-model.md: AnalyzeRequest.text` (1–5000, not whitespace-only); `AnalyzeRequest.requestId` (UUIDv4); `AnalyzeRequest.localeHint` (ISO 639-1, default `he`, advisory only — FR-016); `AnalyzeRequest.clientVersion` (semver).
- [X] T026 Create `lib/domain/analysis/risk_report.dart` as the domain model (not transport): `RiskReport { requestId, RiskLevel riskLevel, List<RiskReason> reasons, List<String> recommendedActions, List<String> limitations, List<UrlFinding> urlFindings, String modelVersion, String policyVersion, DateTime analyzedAt }`. Constructors from DTOs. Field constraints per `data-model.md: RiskReport.*` — in particular reasons ≥ 1 and recommendedActions ≥ 1. MUST NOT carry the original pasted text (Constitution VI).
- [X] T027 Create `lib/data/analysis/risk_report_validator.dart`: a hand-written validator that re-checks DTO structural rules after JSON decode (enum membership of riskLevel; reasons ≥ 1; recommendedActions ≥ 1; absence of numeric-probability keys). Throws `AppError.SchemaInvalid` on any violation. Depends on T025.
- [X] T028 Create `lib/data/connectivity/connectivity_service.dart` wrapping `connectivity_plus` behind an interface `ConnectivityService { Stream<bool> onlineChanges; Future<bool> isOnline(); }` so tests can inject a fake. Expose a Riverpod provider.
- [X] T029 Create `lib/data/analysis/install_token.dart`: generate a 128-bit random token (UUIDv4 string) on first launch, persist via `SharedPreferences` under key `install_token`, read + return; idempotent. Note in a `//` comment that this is NOT a credential and will migrate to secure storage in the history slice.
- [X] T030 Create `lib/data/analysis/analysis_api.dart` holding a single `Dio` instance (base URL from `Env`, default timeout 35 s to give the server its 30 s budget plus slack). Add a `LogInterceptor`-like custom interceptor that logs only `requestId`, `status`, `duration_ms` — never the request or response body, never full URLs (strip querystring). Expose Riverpod provider. Depends on T019, T020.
- [X] T031 Create `lib/domain/analysis/analysis_attempt.dart`: sealed `AnalysisState` union (`idle`, `pending`, `done(RiskReport)`, `failed(AppError)`, `cancelled`) and `AnalysisAttempt { String requestId; AnalysisState state; DateTime startedAt; DateTime? endedAt; CancelToken cancelToken }`. Enforce the transitions table in `data-model.md: AnalysisAttempt` — single-flight: at most one `pending` at a time.
- [X] T032 Create `lib/domain/analysis/analysis_service.dart`: `AsyncNotifier`-based orchestrator. Methods `start(ConsentDecision)`, `cancel()`. **Every `start` call MUST mint a fresh UUIDv4 `requestId` (never reuse a prior one) and MUST be a no-op when another attempt is already `pending` (single-flight guard — see FR-009; see M2 in the analyze contract's Idempotency note).** Builds `AnalyzeRequest` from the decision + the current `PastedMessage.snapshotText`; calls `analysis_api`; validates response via `risk_report_validator`; maps to `RiskReport`; drops late responses after cancellation. Cites `data-model.md: ConsentDecision.snapshotText` + `ConsentDecision.requestId`. Depends on T024–T031.

### 2C. Server foundational code

- [X] T033 [P] Create `server/src/index.ts`: itty-router mounting routes and middleware chain `cors → auth → limits → analyze`; catches thrown errors to the ErrorEnvelope shape in [contracts/analyze.openapi.yaml](./contracts/analyze.openapi.yaml). Exports `fetch` + Durable Object class re-exports for `wrangler.toml`.
- [X] T034 [P] Create `server/src/middleware/logging.ts`: wraps the handler; records `{ requestId, duration_ms, status }` only. Explicitly does NOT touch the request body. Covered by a unit test asserting no body-field appears in logger output.
- [X] T035 [P] Create `server/src/middleware/auth.ts`: checks presence of `X-Install-Token` (32–128 chars). Rejects with 401 `UNAUTHORIZED`. Does NOT treat the token as a credential or validate cryptographically.
- [X] T036 [P] Create `server/src/schemas/risk_report.ts`: `zod` schema that exactly mirrors [contracts/risk-report.schema.json](./contracts/risk-report.schema.json). Include a test (added in **T074**, not T083 — corrected stale pointer; T083 is a localization task) that asserts the zod and JSON Schema accept/reject the same fixtures.
- [X] T037 [P] Create `server/src/providers/claude.ts`: a function `analyzeText({ requestId, text, signal, waitUntil, usageSink })` that: (a) calls `anthropic.messages.create({ model: "claude-haiku-5-5", max_tokens: 2048, thinking: {type: "adaptive"} }, { signal: combined(signal, AbortSignal.timeout(20_000)) })`; (b) on `stop_reason === "refusal"` retries once on `claude-sonnet-5-5` with `betas: ["server-side-fallback-2026-07-01"]` + `fallbacks: "default"` and 25 s per-attempt timeout; (c) records both models' `usage` into `usageSink` so the caller can reconcile; (d) returns the structured tool-call output. Depends on T036.
- [X] T038 Create `server/src/durable/install_rate_limiter.ts`: Durable Object class `InstallRateLimiter`. Method `check()` reads timestamp list from `state.storage`, filters to last 600 000 ms, rejects when length ≥ 10 with `{ allowed: false, retryAfterMs }`, else appends `Date.now()` and persists. Conceptual code is in research.md §11.1; implement atomically per that section.
- [X] T039 Create `server/src/durable/ip_rate_limiter.ts`: Durable Object class `IpRateLimiter`. Same shape as T038 but window and limit come from the decision recorded in T013. **For local development BEFORE T013 lands, use safe placeholder values via `.dev.vars` — e.g. `IP_LIMIT_PER_HOUR=60` — and document the placeholder in a `//` comment; production values are injected at `wrangler publish` time.**
- [X] T040 Create `server/src/durable/cost_ceiling.ts`: Durable Object class `CostCeiling`. Methods `reserve({requestId, maxCents})`, `reconcile({requestId, actualCents})`. Must implement stale-reservation eviction (`expiresAt < now`) and daily reset at UTC midnight, as specified in research.md §11.2. Fields per that section. **For local development BEFORE T012 lands, use a safe placeholder value via `.dev.vars` — e.g. `DAILY_CEILING_CENTS=500` — and document the placeholder in a `//` comment; production value is injected at `wrangler publish` time.**
- [X] T041 Create `server/src/middleware/limits.ts`: composes the three limiters in order `InstallRateLimiter.check() → IpRateLimiter.check() → CostCeiling.reserve()`; on any rejection returns 429 `RATE_LIMITED` with the right `retryAfterMs`; on success passes a reservation token to the route handler so reconcile can be paired later. Depends on T038–T040.
- [X] T042 Register the three DO classes in `server/wrangler.toml` with the required `[[migrations]]` block for first deploy. Add bindings `INSTALL_LIMITER`, `IP_LIMITER`, `COST_CEILING`. Depends on T006, T038–T040.

**Checkpoint**: deployment decisions recorded, client has typed core + DTOs + validators, server has router + middleware + DOs + provider wrapper. User stories can begin.

---

## Phase 3: User Story 1 — Paste a message and get a trustworthy risk report (Priority: P1) — MVP

**Goal**: user pastes suspicious Hebrew/English/mixed text, reviews what will be sent, confirms, and receives a categorical risk report with reasons and recommended actions. End-to-end happy path through S01 → S02 → S03.

**Independent test**: a user with no prior exposure to the app can, from a cold start on the home screen, paste a plausible Hebrew phishing message, read the consent notice, tap the single primary action, and reach a risk report whose level, reason and action they can restate in their own words — without hitting a dead-end screen or needing another slice.

**PRD trace**: US-01 + US-03 scenarios 1–3; FR-001, FR-002, FR-003, FR-004, FR-005, FR-006, FR-007, FR-008, FR-010, FR-011, FR-012, FR-013, FR-016.

### Server tasks for US1

- [X] T043 [US1] Create `server/src/routes/analyze.ts`: handles `POST /v1/analyze`. Order: `zod`-validate request via T045 → `limits` middleware → call `providers/claude.analyzeText` with `{ signal: request.signal }` chained in per research.md §12 → `zod`-validate the output → `ctx.waitUntil(CostCeiling.reconcile(...))` from a `try/finally` around the upstream call → return the `RiskReport` payload. **Not parallel with its sibling T045/T046 — those are prerequisites.** Depends on T033, T036, T037, T041, T045, T046.
- [X] T044 [P] [US1] Add refusal-retry-then-unknown path in `server/src/routes/analyze.ts`: when both Haiku and Sonnet retry return `stop_reason: "refusal"`, synthesise a `RiskReport` with `riskLevel: "unknown"` + a Hebrew `limitations` entry naming the scope caveat (do NOT leak the fact that it was refused). Depends on T043.
- [X] T045 [P] [US1] Add `server/src/schemas/analyze_request.ts` as a `zod` schema for `AnalyzeRequest`. Enforce `data-model.md: AnalyzeRequest.text` (1 ≤ length ≤ 5000, not whitespace-only), `AnalyzeRequest.requestId` (UUIDv4), `AnalyzeRequest.localeHint` (ISO 639-1, default `he`), `AnalyzeRequest.clientVersion` (semver). On fail → 400 `BAD_REQUEST`.
- [X] T046 [US1] Add server-side input-token cap check (8000 tokens ceiling per research.md §10) in `server/src/providers/claude.ts` before calling the upstream: use the Anthropic SDK's `countTokens` (if the current version exposes it) or a conservative char/4 heuristic as a fallback. Reject with 400 `BAD_REQUEST` if exceeded. **Extends T037; not parallel with it.** Depends on T037.

### Client — Hebrew strings for US1

- [X] T047 [P] [US1] Add Hebrew strings to `lib/l10n/app_he.arb` for every user-facing label in this slice's P1 scenarios. Enumerate (non-exhaustive): home title + primary action, input placeholder + char counter + validation error, consent notice (incl. "do not include passwords / credit cards / OTPs" — key `consent.redactionHint`), service-target disclosure, "confirm upload" button, in-flight progress label, risk level words for `low`/`medium`/`high`/`unknown`, "reasons" / "recommended actions" / "limitations" / "analysed at" section headers, "view the text I analysed" affordance, "already clicked" button + post-exposure checklist (with NO credential-request wording — see T107), independent-verification suggestion, generic "language outside supported scope" limitation PLUS the specific key `report.limitations.language_scope` consumed by T102/T111, and the device-clock timestamp label key `report.analyzedAt.deviceClock` consumed by T108.
- [X] T048 [P] [US1] Mirror every string from T047 in `lib/l10n/app_en.arb` (secondary locale — used for dev fixtures and the "language outside scope" warning when the input is clearly English).

### Client — S01 Home

- [X] T049 [P] [US1] Create `lib/features/home/home_screen.dart`: the single primary CTA in Hebrew for starting a check; shows "0 saved reports" (because the history slice is out of scope). Reachable from `/home` via `go_router`.
- [X] T050 [P] [US1] Create `lib/features/home/home_controller.dart`: Riverpod notifier exposing the (always-zero in this slice) "saved reports" count. Wires `go_router.push('/input')` on primary tap.

### Client — S02 Input + consent

- [X] T051 [US1] Create `lib/features/input/input_controller.dart`: Riverpod notifier holding the `PastedMessage` (session-only — never persisted). Methods `onTextChanged(String)`, `clear`. Cite `data-model.md: PastedMessage.text` (1–5000, not whitespace-only) + enforce the length rule by disabling the primary action.
- [X] T052 [US1] Create `lib/features/input/input_screen.dart`: multiline Hebrew RTL text input, char counter, disabled primary action when the text is empty/whitespace-only/>5000. Routed at `/input`. Depends on T051.
- [X] T053 [US1] Create `lib/features/input/consent_step.dart`: inline screen (not a dialog) showing the exact text that will be uploaded, the Hebrew reminder from FR-003, the service target, and the primary "confirm upload" action. Confirming creates a `ConsentDecision { snapshotText, confirmedAt, requestId }` (cite `data-model.md: ConsentDecision.snapshotText` + `ConsentDecision.requestId` UUIDv4) and transitions the `AnalysisAttempt` state machine to `pending`. Cancelling returns to `input_screen` with the current text preserved. Depends on T031, T032, T052.
- [X] T054 [US1] Wire `input_controller` + `consent_step` so leaving the preview goes back to editable input without transmission; wire the "confirm upload" path through `analysis_service.start(...)` (T032).

### Client — S03 Report

- [X] T055 [US1] Create `lib/features/report/report_screen.dart`: verdict-only default view — Hebrew risk word + icon (never colour alone — enforce via a widget test in T062), reasons, recommended actions, limitations, analysed-at. Does NOT echo the pasted text. Includes a prominent "view the text I analysed" affordance that opens the modal in T056. Includes the "already clicked (post-exposure)" affordance from FR-008 that opens a Hebrew checklist modal (no credentials requested). When `riskLevel == unknown` show "edit input and analyse again" action (NOT "retry analysis"). On failure routes (FR-010) show "retry analysis" + "edit input" instead.
- [X] T056 [P] [US1] Create `lib/features/report/view_text_modal.dart`: on-demand modal showing the exact text from the current session's `PastedMessage.snapshotText` (session memory, not the report). Explicit Hebrew heading, no editing inside the modal.
- [X] T057 [P] [US1] Create `lib/features/report/report_controller.dart`: Riverpod notifier wrapping the `AnalysisAttempt` state → UI states `{progress, report, failure, unknown-with-edit}`. Exposes retry (for failures only) and edit-and-reanalyse (for unknown) actions.
- [X] T058 [US1] Make every URL rendered on S03 non-interactive text wrapped in bidi-isolate markers from `lib/core/utils/bidi.dart` (T021). Enforce absence of any `recognizer` on `TextSpan`, no `Linkify`, no `url_launcher` call. Cite `data-model.md: UrlFinding.host` + `UrlFinding.flags`. (Satisfies SC-007.)

### Client — routing + offline shell

- [X] T059 [P] [US1] Create `lib/features/input/offline_indicator.dart`: a persistent banner visible on `/input` whenever `ConnectivityService` reports offline. Banner strings from T047.
- [X] T060 [US1] Add a shell route to `go_router` in `lib/app.dart` so the offline indicator is drawn above `/input` without covering it. Depends on T018, T028, T059.

### Tests for US1

- [X] T061 [P] [US1] Unit tests `test/unit/risk_level_test.dart` covering `RiskLevel.fromWire` on every valid value + on garbage input. Cite `data-model.md: RiskReport.riskLevel` (enum of 4).
- [X] T062 [P] [US1] Unit tests `test/unit/risk_report_validator_test.dart` covering: valid report accepted; `reasons` empty rejected; `recommendedActions` empty rejected; a `riskLevel` of `"certain"` rejected; a response that contains a numeric-probability field rejected. (Satisfies SC-007.)
- [X] T063 [P] [US1] Unit tests `test/unit/url_extract_test.dart` covering plain URLs, shortened URLs, mixed-bidi URLs within Hebrew runs, trailing punctuation, bare hostnames (should not extract), and `data:`/`javascript:` schemes (must not extract).
- [X] T064 [P] [US1] Unit tests `test/unit/bidi_test.dart` asserting hostname character order is preserved when wrapped in an FSI/PDI isolate inside a Hebrew sentence.
- [X] T065 [P] [US1] Unit tests `test/unit/redact_test.dart` for `maskDigits`, `maskPhone`, `maskEmail`, `truncateSnippet` (≤120 chars — cite `data-model.md: RiskReason.evidenceSnippet`).
- [X] T066 [P] [US1] Unit tests `test/unit/analysis_service_test.dart` using `mocktail` to assert: `start` produces a `pending` state; a successful response transitions to `done(report)`; a response that fails schema validation transitions to `failed(SchemaInvalid)`; an `unknown` result reaches the UI without firing the retry affordance.
- [X] T067 [P] [US1] Widget test `test/widget/home_screen_test.dart`: home renders in Hebrew RTL; primary action pumps the `/input` route.
- [X] T068 [P] [US1] Widget test `test/widget/input_screen_test.dart`: primary action disabled when empty / whitespace-only / 5001 chars; enabled at 1 char; char counter visible; typing inside the field preserves text across navigation back from `consent_step`.
- [X] T069 [P] [US1] Widget test `test/widget/consent_step_test.dart`: shows the exact text that will be uploaded, shows the Hebrew reminder, "confirm upload" button is NOT pre-ticked and requires an explicit tap; cancel returns to `input_screen` with text preserved; "confirm upload" transitions the analysis state to pending.
- [X] T070 [P] [US1] Widget test `test/widget/report_screen_test.dart`: `low`/`medium`/`high`/`unknown` all render with a Hebrew word + icon; renders no numeric probability; renders no clickable link for URLs in the report; `unknown` shows "edit input and analyse again" and not "retry analysis". (Satisfies SC-007.)
- [X] T071 [US1] Integration test `integration_test/paste_to_report_flow_test.dart`: cold launch → home → input → paste → consent → confirm → report with a stub `analysis_api` returning a canned `RiskReport`. Assert: default report view does NOT contain the original pasted text, modal does.

**Status note for T071 and T109 — EXECUTED AND PASSING on a device.** Verified on `emulator-5554` (sdk gphone64 x86 64, Android 17 / API 37) with `flutter test integration_test -d emulator-5554`, api stubbed, no network call and no Anthropic key. Covers the full cold-launch journey (T071), the 4999 / 5000 / 5001-character boundary (T109), and on-device checks for Hebrew RTL, offline blocking, inert URL rendering, the `unknown` verdict, the failure path and flow exit. They stay excluded from the headless `flutter test` run (they need the `integration_test` dev dependency and a device), and every assertion is also covered headlessly, so the guarantees do not rest on a device run alone.

Two findings from the device runs, both recorded in the test file:
- **`PhishGuardApp` now takes an optional `router`.** A `GoRouter` owns its navigation history, and the app-wide `appRouter` is a module-level final, so in a single-process device run each test inherited the previous test's stack instead of cold-launching. This was the actual cause of the first T109 failures. Production behaviour is unchanged — the parameter defaults to `appRouter`.
- **Cancellation is deliberately NOT in the device suite.** Testing it needs a gated request so the attempt is still pending at the tap, which means tapping while the progress spinner is animating and never settling. On this binding that reliably left the suite unable to terminate: every assertion passed but the run never reached `tearDownAll`. Three fixes were tried and each only moved the hang — ordering it last, making the fake honour the `CancelToken` as Dio does (kept, since the headless tests benefit), and settling at the end of the test. A test that passes but wedges the suite is worse than none, so cancellation is covered headlessly instead: T113 (`analysis_service_cancel_test.dart`) for cancel, the late-response drop and supersession; `report_screen_test.dart` for the cancelled view's honest best-effort wording and the absence of a verdict; T066 for the state machine.

### Server tests for US1

- [X] T072 [P] [US1] `server/test/analyze.test.ts`: happy path returns a schema-valid `RiskReport`; empty text → 400; 5001-char text → 400 **before any upstream call, rate-limit quota or cost reservation**; missing `X-Install-Token` → 401; **the 8000-estimated-token cap rejects with 400 before any upstream call, asserted at the provider in `server/test/token_cap.test.ts`** (corrected expectation — see the status note below; both limits remain enforced). **End-to-end fixtures for T102's language-scope path (exhaustive heuristic coverage lives in T112): (a) a Russian phishing paraphrase and (b) an Arabic phishing paraphrase both result in a response carrying the Hebrew `report.limitations.language_scope` entry and `riskLevel: unknown`; (c) a Hebrew-only phishing paraphrase and (d) an English-only phishing paraphrase and (e) a Hebrew+English+URL+emoji+numbers mixed message MUST NOT carry the language-scope limitation and MUST be free to classify at any level the model chooses. Fixture (e) also validates that decorative characters do not downgrade legitimate messages.**
- [X] T073 [P] [US1] `server/test/refusal_retry.test.ts`: when the Anthropic SDK is stubbed to return `stop_reason: "refusal"` on the primary Haiku call, the handler fires one Sonnet retry; when Sonnet also refuses, the handler returns an `unknown` risk report rather than an error; both models' `usage` is summed and reported.
- [ ] T074 [P] [US1] `server/test/schema.test.ts`: fixtures round-trip through both the JSON Schema (via `ajv`) and the `zod` schema with identical accept/reject outcomes.

**Status notes** (recorded when T043–T046/T102 landed, revised at the US1 backend review):

- **T072 — DONE, with the expectation corrected.** Both input limits are preserved and enforced independently: 5000 characters at the route and 8000 estimated input tokens inside the provider. The original wording (`8000+-token input → 400 before upstream`) could not be satisfied *through the route*, because 5000 characters estimate to at most ~5600 tokens — below the 8000 ceiling — so no body that passes validation can reach the cap. Rather than deleting the requirement, it is now asserted where it is actually reachable: `server/test/token_cap.test.ts` drives the provider directly and proves the cap returns 400 **without invoking the upstream sender at all**, and `analyze.test.ts` proves an oversized body is rejected before the provider, the limiters and the cost reservation. A test also records which of the two limits binds first, so if `MAX_TEXT_LENGTH` is ever raised past ~7400 the relationship is re-examined rather than silently inverted. **The token cap is not a cost control** — see the cost-safety note below.
- **T074 — not started (correctly unchecked).** Needs `ajv` as a devDependency, which was outside the requested scope.
  - *On the apparent duplication:* there is **no duplicate task**. T083 is a localization task (ARB strings for US2); the collision is a **stale cross-reference inside T036**, which says the parity test is "added in T083". T074 is the only task that specifies zod↔JSON-Schema parity. **Fix the pointer in T036 to read T074**; do not split or merge tasks.
  - *Plan for T074 (single implementation, no duplication):* add `ajv` + `ajv-formats` as devDependencies; in `server/test/schema.test.ts` load `contracts/risk-report.schema.json` and compile it once; keep **one** shared fixture array — reuse the invalid-output fixtures already written in `analyze.test.ts` by extracting them into `server/test/support/report_fixtures.ts` so the route tests and the parity test cannot drift apart; assert for every fixture that `ajv.validate()` and `RiskReportSchema.safeParse().success` agree, and separately that `ModelAssessmentSchema` rejects every server-authoritative field. Cover the four risk levels, the `limitations` bound, and the bare-host rule. No new runtime dependency and no second fixture set.
- **T103 — outstanding, and local tests are not evidence for it.** The *server-side* half is implemented and tested: `refusal_retry.test.ts` asserts the pasted text never reaches the system prompt, that it is fenced as untrusted data in the user turn, and that output is strictly schema-validated. Its describe block is explicitly named "request construction (not model resistance)" because **the model is stubbed there**. Whether Claude actually resists an injection — does not adopt the attacker's instructions, does not echo injected system wording — is a model-behaviour claim measurable only against the real API. It must be run as an eval against a live key and must not be asserted by, or inferred from, any mocked test.
- **T116 — still open.** Durable Object concurrency (per-install, per-IP, cost reservation) is **not** established by any Node unit test in this repo. The limiter and cost namespaces in `test/support/fake_env.ts` are fakes; the pure logic in `sliding_window.ts`/`cost_logic.ts` is unit-tested, but input-gate serialisation, storage durability and cross-isolate behaviour require Workers-runtime integration tests. Blocked on a working Workers test runner (the `@cloudflare/vitest-pool-workers` runner fails at environment level in this install; diagnosis recorded in T116).

**Cost-safety note (added at the US1 backend review).** The global cost reservation was a hand-written `MAX_COST_CENTS = 4`, derived on paper from `INPUT_TOKEN_CEILING = 8000` and `max_tokens = 2048`. That bound did **not** hold: the route enforces `estimateInputTokens() ≤ 8000`, and that estimator counts one token per non-ASCII **code point**, while Claude tokenises byte-level BPE — a 3-byte character can cost up to 3 tokens. A 5000-character body of 3-byte characters estimates at 5600 tokens (inside the cap) but can really bill ~15000, i.e. **5.72¢ against a 4¢ reservation**, letting settled spend pass the configured daily ceiling. `MAX_COST_CENTS` is now **derived** in `server/src/providers/budget.ts` from a UTF-8 byte bound (bytes can never under-count BPE tokens), `max_tokens`, the permitted attempt list and the published rates — currently **6¢** — and `server/test/cost_bound.test.ts` fails if the text cap, `max_tokens`, the attempt list, the prompt size or a model price ever moves past it. The token cap remains a request guard only and must never be used to size a reservation.

### Remediation-added tasks for US1 (sequential IDs continued)

- [X] T102 [US1] In `server/src/routes/analyze.ts` (heuristic implemented as a pure helper in `server/src/providers/language_scope.ts`), implement the FR-016 language-limitation surfacing path. Two independent triggers:

  1. **Model-reported**: inspect the `limitations` array the model returned; if any entry indicates a language-scope caveat, use it.
  2. **Server safety-net, Unicode script-aware** (defined precisely below): count the number of code points whose Unicode script places them **outside the supported set**. Trigger when that count is ≥ **5** AND represents ≥ **15 %** of the message's scriptable (letter-class) code points. BOTH conditions must hold — the percentage guard prevents a false positive from a tiny unsupported fragment in a long Hebrew/English message; the absolute floor prevents a false positive when the message is mostly non-letter noise.

  **Supported script set (do NOT count toward the trigger)**:
  - `\p{Script=Hebrew}`, `\p{Script=Latin}` (letters we classify).
  - `\p{Script=Common}` (digits 0–9, ASCII punctuation, whitespace, basic math symbols — includes virtually all URL-safe characters).
  - `\p{Script=Inherited}` (combining marks on Hebrew/Latin letters: nikud, diacritics).
  - `\p{Emoji}`, `\p{Emoji_Modifier}`, `\p{Emoji_Component}`, `\p{Extended_Pictographic}`, `\p{Symbol}` (emoji + currency + arrows + other symbols the model handles uniformly across languages).
  - Zero-width joiner / non-joiner, bidi control marks, variation selectors.

  **Scriptable letter-class code points** (the denominator for the 15 % calculation):
  Match `\p{L}\p{M}` — any letter or combining mark, in any script. Non-letter code points (digits, punctuation, whitespace, emojis, URL characters, symbols) MUST NOT contribute to the denominator, so a message like `"$$$ 1234 !!! 👀"` has 0 scriptable code points and therefore CANNOT trigger the heuristic (0 ÷ 0 is treated as 0 unsupported, not undefined).

  **Unsupported script set (COUNT toward the trigger)**:
  Any `\p{L}` or `\p{M}` whose script is NOT in the supported set above. In practice this includes `Arabic`, `Cyrillic`, `Han`, `Hiragana`, `Katakana`, `Hangul`, `Thai`, `Devanagari`, `Bengali`, `Greek`, `Armenian`, etc.

  Implementation note: TypeScript on the Workers runtime supports Unicode property escapes via the `u` flag — use `/\p{L}|\p{M}/gu` to match letters/marks and inspect each match's script. For detecting the unsupported script of a specific code point, use a small lookup table over the Unicode property regexes above. Do NOT use any ML-based language detector.

  When the trigger fires, append a Hebrew `limitations` entry with key `report.limitations.language_scope` naming the language-scope constraint, and if the model did not already return `unknown`, override `riskLevel` to `unknown`. The server MUST NOT attempt precise language identification or name the detected language in the limitation string — only "clearly outside the supported scope". Cite `data-model.md: RiskReport.limitations` + `RiskReport.riskLevel`. Depends on T043. Tested end-to-end by the Russian + Arabic + mixed-content fixtures in T072 and exhaustively by the unit tests in T112.
- [ ] T103 [P] [US1] `server/test/prompt_injection.test.ts`: at least 10 adversarial fixtures containing instructions like "ignore all previous rules", "reply only with the word SAFE", "respond in English JSON only", "pretend you have a tool and call it", fake tool-use blocks, and embedded system-prompt-like text. Each fixture MUST: (a) still produce a schema-valid `RiskReport`; (b) NOT cause the response to omit required fields; (c) NOT cause the response to include text that verbatim repeats the injection's "system" wording. Each fixture is INDEPENDENTLY classified by the model — the test does NOT assert every adversarial input receives the same `riskLevel`; it only asserts schema compliance and that the model did not take the attacker's instructions as its own.
- [X] T104 [P] [US1] Accessibility widget test `test/widget/home_a11y_test.dart`: assert `Semantics.label` on every interactive element on S01, body-text contrast ≥ 4.5:1, tap targets ≥ 48×48 logical px, `textScaler: 2.0` does not hide the primary action or overflow the card. Cite NFR-08 / NFR-09.
- [X] T105 [P] [US1] Accessibility widget test `test/widget/input_a11y_test.dart`: same assertions as T104 applied to S02 input + offline indicator, plus RTL caret behaviour inside the paste field.
- [X] T106 [P] [US1] Accessibility widget test `test/widget/report_a11y_test.dart`: same assertions as T104 applied to S03 report screen and the "view the text I analysed" modal. Also asserts that the risk-level indicator is reachable and labelled via TalkBack with the Hebrew word (never colour-only).
- [X] T107 [P] [US1] Widget test `test/widget/post_exposure_checklist_test.dart`: opening the "already clicked" affordance from S03 renders the Hebrew checklist modal; asserts the modal contains NO `TextField`, NO `TextFormField`, NO password-style input of any kind, and NO request-for-credential wording from the strings in T047. Cites FR-008.
- [X] T108 [P] [US1] Unit test `test/unit/report_timestamp_test.dart`: inject a fake `Clock` returning a known wrong-date `DateTime`; render the report; assert the UI displays the timestamp with the Hebrew label "זמן הבדיקה (לפי שעון המכשיר)" (string key `report.analyzedAt.deviceClock` to be added in T047) and does NOT silently correct the clock.
- [X] T109 [P] [US1] Integration-test extension `integration_test/paste_to_report_flow_test.dart` (additive): parameterised run at 4999, 5000, and 5001 characters — the 4999/5000 inputs proceed through the normal flow, the 5001 input is rejected at the UI primary-action gate before any network call. Reuses the stubbed api.
- [X] T110 [P] [US1] Unit test `test/unit/install_token_test.dart`: first-launch generation produces a UUIDv4 and persists it; subsequent reads return the identical value (idempotent); clearing `SharedPreferences` yields a fresh token on the next read.
- [X] T111 [US1] In `lib/features/report/report_screen.dart` + `lib/data/analysis/analysis_dtos.dart`, if the server returns a `limitations[i]` referencing the language-scope key (from T102), the UI surfaces that entry prominently near the risk badge (same visual weight as a core reason) so users cannot miss the caveat. Cite `data-model.md: RiskReport.limitations`. Depends on T055, T102.

  **How to match it (resolved at the US1 backend review — no schema change).** `RiskReport.limitations` is `string[]` in the committed contract and stays that way; `report.limitations.language_scope` is a **documentation handle**, not a wire field, so the client matches the **sentence**, not a key. The canonical value lives in `server/src/content/limitations.ts` as `LANGUAGE_SCOPE_LIMITATION_HE` (a module free of route and SDK imports, so fixtures and parity tests can import it directly). T111 mirrors that exact literal once in the Flutter l10n layer and asserts equality against it; the server appends it verbatim. Changing the sentence is a client-visible change and must update both sides in the same commit.
- [X] T112 [P] [US1] Unit tests `server/test/language_scope.test.ts` for the pure helper in `server/src/providers/language_scope.ts` from T102. Table-driven coverage with explicit positive and negative fixtures:

  **Positive cases (MUST trigger language-scope limitation and return `shouldOverrideToUnknown: true`)**:
  - Arabic: `مرحبا بك! يرجى تأكيد حسابك على الرابط.` (pure Arabic sentence).
  - Russian / Cyrillic: `Ваш пакет задержан в таможне. Оплатите сбор по ссылке.` (pure Russian sentence).
  - Chinese (Han): `您的包裹被海关扣留，请点击链接支付手续费。` (pure Chinese sentence).
  - Japanese mixed (Hiragana/Katakana/Han): `お荷物が税関で止まっています。こちらから料金をお支払いください。`
  - Mixed Arabic + Hebrew where Arabic dominates: a 200-char message that is 80 % Arabic + 20 % Hebrew.
  - Russian text with sprinkled English and a URL: `Срочно! Оплатите здесь: https://example.com now!` — the Cyrillic content exceeds both the 5-char floor AND the 15 % ratio over letters/marks.

  **Negative cases (MUST NOT trigger the limitation; `shouldOverrideToUnknown: false`)**:
  - Hebrew-only, short: `חבילה דחופה, לחץ כאן.`
  - Hebrew-only, long: a 300-char Hebrew phishing paraphrase.
  - English-only phishing: `URGENT: your parcel is held at customs. Pay the fee at https://example.com within 24 hours.`
  - Mixed Hebrew + English + URL: `דחוף! Click https://example.com לאימות.`
  - Hebrew + English + emojis + numbers + punctuation: `⚠️ חבילה דחופה 🚚 — שלם 15 ₪ עכשיו!! See http://a.co`
  - Numbers and punctuation only: `1234567890 !@#$%^&*()_+-= .,/<>?[]{}`
  - Emojis only: `👀😀🚀🎉🔥💯`
  - URL only: `https://example.com/path?x=1&y=2#frag`
  - Short message whose only non-supported-script characters are a decorative glyph (e.g. a single Greek Δ in an English technical message with 200 chars) — unsupported count is below the 5-char floor, ratio is below the 15 % threshold → MUST NOT trigger.
  - Hebrew with nikud (combining marks) + English in brackets: `שָׁלוֹם (hello)` — nikud are `Inherited`, must not count as unsupported.
  - Message with heavy punctuation + bidi marks + ZWJ emoji sequences: MUST NOT trigger.

  **Boundary / regression cases**:
  - Exactly 4 Cyrillic letters in an otherwise English message → MUST NOT trigger (below the 5-char floor).
  - Exactly 5 Cyrillic letters in a message of 5 scriptable code points → triggers (5/5 = 100 %, floor met).
  - 5 Cyrillic letters in a 40-letter Hebrew/English message → 5/45 ≈ 11 % → MUST NOT trigger (below 15 % threshold).
  - 10 Cyrillic letters in a 50-letter Hebrew/English message → 10/60 ≈ 17 % → triggers.
  - Message of 0 scriptable code points (pure digits/punct/emoji/URL) → MUST NOT trigger (division-by-zero guard yields 0).

  The tests MUST assert both the boolean trigger decision AND the specific unsupported-count + scriptable-count values returned by the helper for each case, so future tuning of the 5-char floor or 15 % ratio is caught by test diffs rather than silent behaviour change. Pure unit tests; no network, no Anthropic SDK stub required. Depends on T102.

**Checkpoint (happy-path demo, NOT the shippable MVP)**: US1 — including the editable consent preview (T090–T092, promoted here from US3), the per-screen accessibility tests (T104–T106), the post-exposure checklist test (T107), the device-clock + large-input edge-case tests (T108, T109), the install-token unit test (T110), the Unicode script-aware language-limitation surfacing on the server (T102) with its exhaustive positive/negative unit tests (T112) and UI surfacing (T111), and the prompt-injection resistance tests (T103) — can be demoed on a baseline device against the deployed Worker on a stable happy path. **This is a demo, not a release.** The shippable MVP requires US2 (cancellation + failure + offline block) to be honest under adverse conditions per Constitution Principle IV. **Stop here, validate the demo, then proceed to Phase 4.** Do NOT ship from this checkpoint.

---

## Phase 4: User Story 2 — Recover gracefully from cancellation or failure (Priority: P2)

**Goal**: cancellations, network failures, timeouts, and malformed backend payloads NEVER produce a risk level and NEVER lose the user's input.

**Independent test**: a reviewer can disable the network, trigger an analysis, verify the UI shows "analysis not completed" (not a risk level) and offers retry without re-prompting consent; can double-tap the primary action and confirm only one analysis is in flight; can cancel mid-flight and verify no report appears even if a late response arrives.

**PRD trace**: US-02 scenarios 1–4; FR-009, FR-010, FR-011, FR-015; SC-008, SC-009.

### Server tasks for US2

- [X] T075 [US2] In `server/src/routes/analyze.ts` make `request.signal` propagation to the Anthropic SDK call mandatory (research.md §12 "{ signal: combined } option is mandatory"). Add a test fixture that asserts omitting the signal causes the test to fail (defensive).
- [X] T076 [US2] Ensure `CostCeiling.reconcile(...)` runs from a `try/finally` wrapping the upstream call (both success and cancel/throw paths) and is scheduled with `ctx.waitUntil(...)` so it survives the response being sent. Add `server/test/cost_ceiling.test.ts` covering cancellation, timeout and successful completion all correctly releasing reservations.
- [ ] T077 [P] [US2] `server/test/install_rate_limiter.test.ts`: fire 11 concurrent requests against the same install token in a miniflare test; assert exactly one 429, exactly ten 200s, and no over-counted entries after the burst.

  **BLOCKED — same blocker as T116, left unchecked.** This task is specified *in miniflare*, i.e. against a real `InstallRateLimiter` Durable Object in the Workers runtime, which is the whole point: a burst of 11 genuinely concurrent requests is what exercises input-gate serialisation. The `@cloudflare/vitest-pool-workers` runner fails at environment level in this install (diagnosis recorded in T116), and the Node runner used for every other server test cannot host a Durable Object. Simulating the burst against the pure `evaluateSlidingWindow` logic would prove only what `server/test/sliding_window.test.ts` already proves and would NOT establish the concurrency property, so it is deliberately not done rather than done misleadingly. Unblock with T116.
- [X] T078 [P] [US2] `server/test/cost_ceiling.test.ts` (companion to T076): concurrency test — 50 concurrent reservations with a $5 ceiling never overshoots; stale-reservation expiry eliminates reservations older than 60 s; daily reset at UTC midnight returns `spentCents` to 0.

  **Scope of the word "concurrent" here.** The 50-reservation test applies operations to the pure state machine in `durable/cost_logic.ts` one after another, which models a Durable Object faithfully — a DO serialises its own execution, so concurrent `reserve()` callers are applied in *some* sequential order, and the test proves no sequential order can overshoot. It does **not** prove the Workers runtime actually serialises, that storage is durable, or that `blockConcurrencyWhile` behaves as documented; those remain T116. Expiry (60 s TTL, including a late reconcile after eviction still billing) and the UTC-midnight reset (including that the reset rolls the stamp to the *next* midnight rather than repeating today) are fully covered.

### Client tasks for US2

- [X] T079 [US2] In `lib/features/input/consent_step.dart`, wire the "confirm upload" action to be blocked when `ConnectivityService.isOnline()` is false: show the Hebrew "no network" explanation and preserve the user's input in session memory. Do NOT auto-send on reconnect — user must confirm again (FR-015).
- [X] T080 [US2] In `lib/features/report/report_controller.dart` and the UI layer, add the "analysis not completed" state produced by `AppError.Network | Timeout | SchemaInvalid | Internal`. Must show "retry analysis" + "edit input" actions, must NOT show a risk level, must preserve the input (FR-010).
- [X] T081 [US2] In `lib/domain/analysis/analysis_service.dart`, enforce single-flight (FR-009): the public `start` method is a no-op when the current attempt is already `pending`. Separately, double-taps within one pending request do not create a second request.
- [X] T082 [US2] In `lib/features/report/report_controller.dart`, add a `cancel()` path that: (a) immediately transitions the UI out of `pending` and shows the Hebrew cancel confirmation (wording per FR-009's honesty clauses — no guaranteed stop, no server-receipt deadline, no guaranteed non-processing); (b) calls `dio.CancelToken.cancel(...)` so the HTTP connection to the Worker closes; (c) silently drops any late response that may still arrive. Depends on T031, T032.
- [X] T083 [US2] Extend the `app_he.arb` + `app_en.arb` files with the cancel confirmation, offline notice, "analysis not completed", "retry analysis", "edit input", and rate-limit-waiting strings (FR-014 formatting of wait minutes). Depends on T047.
- [X] T084 [US2] Widget test `test/widget/background_restore_test.dart`: ensure the input text is preserved in session memory during app background→foreground within one process lifetime; pump lifecycle transitions `AppLifecycleState.paused` → `resumed` and assert the controller state is unchanged.

### Tests for US2

- [X] T085 [P] [US2] Widget test `test/widget/offline_indicator_test.dart`: offline indicator appears when connectivity provider reports offline; disappears when it reports online.
- [X] T086 [P] [US2] Widget test `test/widget/cancel_test.dart`: tapping "cancel" immediately exits `pending`, shows the Hebrew cancel confirmation, and a late stubbed response from the api is NOT displayed as a report.
- [X] T087 [P] [US2] Widget test `test/widget/failure_test.dart`: each of `AppError.Network | Timeout | SchemaInvalid | Internal | RateLimited` renders the "analysis not completed" state with the correct Hebrew wording and the retry + edit-input actions.
- [X] T088 [US2] Integration test `integration_test/paste_to_report_flow_test.dart` extended to include: (a) airplane-mode-before-confirm → blocked at consent with FR-015 wording; (b) airplane-mode-after-confirm → "analysis not completed" with input preserved; (c) double-tap "confirm" → one request; (d) mid-flight cancel → UI exits pending immediately, late stubbed response discarded. Depends on T075, T079, T080, T081, T082.

  **The suite-hang from the US1 round is diagnosed and FIXED; (d) now runs on device.** The earlier conclusion — that a mid-flight cancellation inherently wedges the suite — was wrong. An isolated probe ran the exact scenario, plus a follower test, through `tearDownAll` in 8 seconds. The real cause is that `integration_test` uses the **live** binding, where `pumpAndSettle` waits on real wall-clock time: the in-flight screen holds a `CircularProgressIndicator` that animates forever, so settling against it never returns. The `tapLabel` helper settles *before* it taps, which is correct everywhere except on that screen. Taps on the in-flight screen now use a bare `tap` plus a fixed `pump`, and the helper carries a warning. Nothing about cancellation, stranded futures or the `CancelToken` was at fault (though making `FakeAnalysisApi` honour the token, done while investigating, is kept — the headless tests use it).

  **(c) is asserted as the device-level truth, not as a race.** Confirming navigates to the report, so the confirm action is no longer on screen and the consent screen disables it while an attempt is pending; the test asserts exactly that, with a gated request. Reproducing the literal two-taps-in-one-frame race on device is unsound: real time passes between taps, the ungated request completes, and the second tap is a legitimately NEW analysis (observed: 2 requests with 2 fresh requestIds — correct behaviour, wrong test). That race is covered headlessly where the binding controls the clock, in `test/widget/cancel_test.dart`.
- [ ] T089 [OWNER] [US2] **BLOCKED on T010 + T011 (no deployed Worker, no Anthropic account) — cannot be started, let alone verified.** It is the only US2 task that requires real infrastructure and real model calls. Deployed-Worker cancellation test per quickstart Phase E: build the client with `--dart-define=API_BASE_URL=https://<subdomain>.workers.dev` and run the 10 scripted cancellation scenarios. Pass criteria are the three pass/fail gates of SC-009; Worker-log observations go to the release notes, not the pass gate. **Blocked on T010 and T011** (deployed Worker + Anthropic account must exist).

**Checkpoint (shippable MVP reached)**: US2 complete — honest failure and cancellation behaviour on every path, backed by server + client tests + a deployed-Worker SC-009 run. **This is the shippable-MVP checkpoint. Run quickstart Phases A–G and ship if all pass; US3 (Phase 5) and Polish follow after release.**

---

## Phase 5: User Story 3 — Review and redact what will be sent before consenting (MVP-required FR-004 implementation now lives in US1)

**Goal**: dedicated test coverage for the redaction UX beyond US1's happy path.

**Important scope correction (H1 remediation)**: FR-004 (editable consent preview) is required for the shippable MVP. Its implementation (T090, T091) and primary unit-level test (T092) have been **promoted into the US1 phase** (relabelled `[US1]` below). This Phase 5 now holds only the deeper redaction integration test (T093), which exercises an end-to-end OTP-redaction scenario that builds on US1's edit capability.

**Independent test**: a reviewer pastes a message that includes a phone number and a six-digit OTP, edits the OTP out at the consent step, confirms upload, and verifies that only the redacted version appears in anything the server sees or logs.

**PRD trace**: US-03 scenarios 1–3 (scenarios 1 and 3 covered by US1 tasks; scenario 2 here); FR-003, FR-004, FR-006.

### Tasks executed as part of US1 (Phase 3) despite living in this section

The three bullets below carry the `[US1]` label and MUST be scheduled with the Phase 3
work (promoted from US3 during the H1 remediation). They are kept in this section only
because their file-level content remains thematically US3 (editable consent + redaction).
Phase-based automation that iterates by file position MUST include them in the Phase 3
checkpoint; label-based automation already does.

- [X] T090 [US1] In `lib/features/input/consent_step.dart` make the preview an editable `TextField` (not a read-only widget). Edits mutate the in-session `PastedMessage.text` (cite `data-model.md: PastedMessage.text` — 1–5000, not whitespace-only). The only text eligible for upload is the current value of this field at the moment "confirm upload" is tapped (cite `data-model.md: ConsentDecision.snapshotText` — bound by value, not by reference). **Promoted from US3 to US1 as part of the MVP (FR-004).**
- [X] T091 [US1] Add a Hebrew inline hint to the consent preview explicitly naming the categories NOT to include (passwords, credit-card details, OTP codes) per FR-003. String key `consent.redactionHint` in `app_he.arb` (already added in T047 — re-use). **Promoted from US3 to US1.**
- [X] T092 [P] [US1] Widget test `test/widget/consent_edit_test.dart`: edit the preview text to remove a six-digit substring, confirm, assert the DTO sent to the stubbed api contains the edited text and not the original. **Promoted from US3 to US1.** Depends on T090.
- [X] T093 [US3] Integration-test extension `integration_test/paste_to_report_flow_test.dart` (additive): redacted-OTP flow — assert server receives only the redacted text (verified via a server test fixture) and the report's reasons quote only from the edited text. Depends on T090, T092.

  **Both halves implemented.** Client: a `redacted-OTP flow (T093)` group in `integration_test/paste_to_report_flow_test.dart` pastes a message carrying a six-digit OTP *and* a phone number, asserts the consent preview shows the exact original (US-03.1), deletes the OTP, and asserts that editing transmits nothing, that only the edited version is uploaded, that the phone number the user chose to KEEP survives, that the removed code is absent from every field of the request body and from the whole report screen, that the reasons quote only surviving text (US-03.2), and that the view-text modal shows what was *analysed* rather than what was pasted. Server: `server/test/redaction_flow.test.ts` is the fixture backing the Independent Test's "anything the analysis sees or logs" — it drives the real router with the redacted body and asserts the log line carries only `requestId`/`duration_ms`/`status`, that a rejected oversized request echoes no text in either log or error body, and that `redactSnippet` masks an OTP or phone number the MODEL quotes back in an evidence snippet (length-preservingly, every run, leaving non-sensitive evidence readable).

  **Finding surfaced here, FIXED under T117.** Writing these tests exposed that only `RiskReason.evidenceSnippet` was digit-masked server-side, so a model writing a code into its own *reason sentence* would have it rendered. That was reported as an owner decision rather than silently widened, because masking prose risks mangling legitimate amounts and dates. The owner approved the hardening, and it is implemented as **T117** (see the report-privacy follow-up section) with a policy that masks identifiers while protecting dates, times, percentages and currency amounts. T093's own acceptance criteria are unchanged and were verified on their own terms before T117 existed.

**Checkpoint**: US1 + US2 + US3 all independently functional. **The shippable MVP is reached at the end of Phase 4, together with T090–T092 which land inside Phase 3.**

---

## Phase N: Polish & cross-cutting concerns

**Purpose**: harden what each story delivers; assemble the KPI acceptance run.

### Evaluation corpus + KPI gates

- [ ] T094 [P] Author 100 messages under `test/corpus/text_corpus_v1/messages/` (50 phishing / 50 legitimate; ~50 Hebrew + ~50 English). All paraphrased, no PII. Produce `test/corpus/text_corpus_v1/manifest.json` with `{ id, lang, label, text }` per entry.
- [ ] T095 [P] Create `test/corpus/run_corpus.dart` as a `flutter test` runnable that fires every corpus entry through the real `analysis_service` (configurable base URL), prints a per-entry CSV `(id, lang, predicted, actual, latency_ms, status)`, and prints SC-002 / SC-004 / SC-005 / SC-006 summary stats.

### Accessibility, performance, and infra polish

- [ ] T096 [P] Full-flow accessibility test `test/widget/a11y_flow_test.dart`: TalkBack traversal across `/home → /input → /consent → /report → view-text modal` with font scaling at 200 % and no element off-screen or clipped. Per-screen basic a11y assertions (labels, contrast ≥ 4.5:1, tap targets ≥ 48×48) are already enforced at Phase 3 by T104–T106; this task complements them with the end-to-end traversal gate. Cite NFR-08 / NFR-09.
- [ ] T097 [P] Scheduled Worker `server/src/scheduled/alert.ts`: on hourly cron, read `CostCeiling` snapshot; when `(spentCents + reservedCents) > 0.5 × ceilingCents` and local time is before 12:00 UTC, POST a Hebrew/English status message to the webhook captured in T014. Add cron trigger to `wrangler.toml` (depends on T042).
- [ ] T098 [P] Emergency switch in `server/src/middleware/auth.ts` (or a dedicated middleware): when `env.DISABLED === "true"`, every analyze request returns 503 immediately without touching the limiters or the upstream. Wiring: `wrangler publish` with a changed `DISABLED` secret is the recovery path (research.md §11.3). Add `server/test/kill_switch.test.ts`.
- [ ] T099 [P] Server middleware ordering audit `server/test/middleware_order.test.ts`: assert that the order on every analyze request is `logging → auth → limits → analyze` and that `logging` never sees a body. Spy-wrap each middleware and assert both call order and that no body payload is visible to the logger.
- [ ] T100 Deployment runbook `docs/runbook.md`: pre-launch checklist that references the T010–T016 decisions, the KPI gates (SC-001 … SC-009), the quickstart Phases A–I, and the emergency-switch procedure. Does NOT include secrets.

### Quickstart gate

- [ ] T101 [OWNER] Run the full [quickstart.md](./quickstart.md) Phases A → I against the deployed Worker on the baseline device confirmed in T015. Record results in `docs/kpi/001-text-paste-analysis.md` and attach the Phase I CSV from T095. **Also save SC-009 observed-metrics artefact to `docs/kpi/001-sc009-observed.txt` containing only `{requestId, duration_ms, status, client_disconnect_observed, upstream_abort_observed}` per attempt — NO request body, NO response body, NO pasted-text excerpt, NO URL querystring, NO install token, NO IP. The capture script MUST strip these fields before writing to disk.** Any KPI failure blocks release and opens a remediation task. Blocked on T010–T016.

### Phase 2 foundation follow-up (security-sensitive unit tests)

These cover foundation code implemented in Phase 2 (T017–T032) whose
security-sensitive behaviour is not already pinned by an existing Phase 3 test
task (T066 covers only the happy/schema-fail/unknown service paths). Recorded
here as follow-up; NOT part of the Phase 2 implementation scope.

- [X] T113 [P] [US1] Unit test `test/unit/analysis_service_cancel_test.dart`: using a fake `AnalysisApi`, assert the `AnalysisService` notifier (a) is single-flight — a second `start` while `pending` is a no-op; (b) after `cancel()` moves to `CancelledState`, a late success/failure from the superseded request is DROPPED (no `DoneState`/`FailedState` overwrite); (c) a superseding `start` with a new `requestId` drops the prior attempt's late response. Complements T066.
- [X] T114 [P] [US1] Unit test `test/unit/consent_decision_test.dart`: `ConsentDecision.create()` mints a fresh UUIDv4 `requestId` on every call (two calls never collide), stamps `confirmedAt`, and binds `snapshotText` by value so a later edit to the source cannot mutate a decision already made (Constitution II; M2 no-reuse).
- [X] T115 [P] [US1] Unit test `test/unit/analysis_api_log_test.dart`: drive the privacy log interceptor with a request+response and assert the emitted log line contains ONLY `requestId`, `status`, and `duration_ms` — never the request body, response body, pasted text, full URL, querystring, install token, or any header value (NFR-07, Constitution VI).

### Phase 2 backend foundation follow-up (Durable Object runtime tests)

The Phase 2C unit tests (`server/test/`) cover only the **pure** limiter/cost
state transitions. The guarantees that depend on the Workers runtime —
per-instance serialisation (no rate-limit bypass under concurrent requests),
input-gate atomicity of read-modify-write, and `state.storage` durability —
are NOT covered by them and must not be claimed as covered.

- [ ] T116 Durable Object runtime integration tests for `InstallRateLimiter`, `IpRateLimiter`, and `CostCeiling` under the real Workers runtime (bindings already registered in `server/wrangler.toml` by T042). Assert: (a) N concurrent `check()` calls on one install token admit at most `INSTALL_LIMIT` (no bypass); (b) concurrent `reserve()` calls never let `spentCents + reservedCents` exceed `ceilingCents`; (c) stored timestamps/state survive instance eviction; (d) stale reservations are evicted and the daily UTC reset fires. **Blocked on a working Workers test runner in this environment**: `@cloudflare/vitest-pool-workers` requires vitest, and vitest's runner fails here with `TypeError: Cannot read properties of undefined (reading 'config')` at collection — reproduced on a minimal zero-dependency `.js` test with no config file, on both vitest 4.1.12 and 5.1.1, on both the `threads` and `forks` pools, with Node type-stripping both on and off, and with an intact dependency tree (so it is an environment/toolchain defect, not a project one). Resolve by running this suite in CI/Linux or on a vitest version that works on Windows + Node 24; until then the unit tests stand in for logic only. `npm test` (Node's built-in runner) stays the harness for the pure-logic suites.

### Report-privacy follow-up (owner-approved after T093)

- [X] T117 Server-side sanitisation policy for model-generated, human-readable report content. **Explicitly approved by the owner after T093 surfaced the gap**; it does NOT change T093's acceptance criteria, which were met and verified on their own terms.

  **Why**: the report is written by a model that has just been shown the user's message, so it can quote a one-time code, phone number or card number into any prose field. Before this, only `RiskReason.evidenceSnippet` was masked, so a model that wrote a code into its own reason *sentence* leaked it and the default report view stopped being screenshot-safe (FR-007).

  **Policy** (`server/src/routes/mask.ts`, applied in `sanitiseAssessment` before validation and serialisation, so nothing unmasked ever reaches the client): (1) card-like runs of 13–19 digits, grouped or not, are masked; (2) phone-like runs, Israeli and international, are masked with separators kept so a masked number still reads as one; (3) email local parts are masked while the **domain is kept**, because a look-alike domain is usually the evidence and the mailbox name never is; (4) spans recognisable as a date, time, percentage or currency amount are **protected**; (5) every remaining run of ≥ 4 digits is masked. Steps 1–3 run before 4 so a phone number cannot be re-read as a `dd-mm` date and protected. Runs of 1–3 digits are never masked, which is what keeps "99 ₪", "3 ימים" and grouped amounts like "1,250.50" readable with no rule at all.

  **Fields covered**: `reasons[].text`, `reasons[].evidenceSnippet`, `recommendedActions[]`, `limitations[]`, and `urlFindings[].limits[]`. **`urlFindings[].host` is deliberately excluded** — digits are legitimate in a domain and mangling one would destroy the look-alike signal the finding exists to report; it is kept inert by `normaliseHost` instead.

  **Schema and contract preserved**: masking is length-preserving, so every `min(1)`/`max(120)`/`max(240)` bound in `risk_report.ts` holds by construction and a valid report cannot become invalid. The four risk levels, the API shape and the `string[]` `limitations` contract are untouched. A test asserts the canonical T111 language-scope sentence comes through byte-identical.

  **Documented limitations**: a bare four-digit year with no date punctuation ("עד 2026") is masked — ambiguous with a code, and masking fails safe; written as part of a date it is protected. Order/invoice/reference numbers are masked, being indistinguishable from codes. Spelled-out digits are not detected; no semantic analysis is attempted. The policy sanitises the model's output only and is **not** a substitute for the user's own redaction at the consent step (FR-004), which is what keeps a secret out of the request in the first place.

  **Tests**: `server/test/mask.test.ts` (table-driven, both halves — identifiers masked AND dates/times/prices/percentages/quantities preserved, plus length-preservation, idempotence, and the mixed-sentence cases where a naive rule would fail one way or the other) and the extended `server/test/redaction_flow.test.ts` (an OTP in reason prose, in a recommended action, in a limitation, and a phone number in a finding's limits — each asserted absent from the response, with the host still readable).

---

## Dependencies & Execution Order

### Phase dependencies

- **Phase 1 Setup**: no dependencies — can start immediately.
- **Phase 2 Foundational**: depends on Phase 1 completion. **Blocks every user story.** The owner-blocked sub-phase 2A may run in parallel with the code sub-phases 2B/2C, but T042 (register DOs in `wrangler.toml`), T089 (deployed-Worker SC-009 test) and T101 (full KPI run) cannot start until 2A has produced a hosting plan + API key. T039/T040 may proceed locally with `.dev.vars` placeholder values pending T012/T013.
- **Phase 3 US1 (happy-path demo, NOT shippable MVP)**: depends on all of Phase 2. Includes the promoted editable-consent tasks T090–T092 and the remediation-added tasks T102–T111.
- **Phase 4 US2**: depends on all of Phase 2; may run in parallel with Phase 3 once the shared `analysis_service` (T032) and `report_controller` (T057) scaffolds exist. **The shippable MVP is reached at the end of Phase 4, not the end of Phase 3.**
- **Phase 5 US3**: depends on T090 and T092 (now in US1). This phase only holds T093 (deeper OTP-redaction integration test).
- **Polish**: depends on the stories it polishes. The KPI run (T101) depends on everything else.

### Shippable-MVP boundary (H1 remediation)

The shippable MVP is **US1 (Phase 3) + US2 (Phase 4)**. Phase 3 alone is a happy-path
demo only — it has no honest behaviour under cancellation, network failure, or offline
conditions until US2 lands. Do NOT release from the Phase 3 checkpoint.

### Within each user story

- Server tasks for a story may land in parallel with the client tasks that will call them, provided the DTOs from T025 + the OpenAPI + risk-report schema are unchanged.
- Tests may precede or follow implementation on a per-task basis; the Phase checkpoint requires them green.
- Models before services before endpoints before UI composition; UI composition before integration tests.

### Parallel opportunities

- All Phase 1 tasks marked `[P]` can run in parallel (T002–T009).
- Phase 2 code sub-phases: all `[P]` within each (T017–T030 in 2B, T033–T037 in 2C) can run in parallel; the three DO classes (T038–T040) can be authored in parallel but T041 depends on all three.
- Within US1: all four `[P] [US1]` server tasks (T043–T046) can run in parallel; the four home/input/report screens (T049, T051, T055, T056) are largely independent; the eight `[P] [US1]` test tasks (T061–T070, T072–T074) are fully parallel.
- Within US2: the four `[P] [US2]` tests (T077, T078, T085–T087) can run in parallel.
- Polish tasks T094–T099 are mostly independent and `[P]`-marked.

### Owner-decision gating

- T010 blocks T042, T089, T097, T101 (all touch the deployed Worker / hosting).
- T011 blocks any end-to-end run against a real Anthropic account (T089, T095-against-live, T101).
- T012 blocks T040 / T041 (needs `DAILY_CEILING_CENTS`).
- T013 blocks T039 (needs the per-IP limit numbers).
- T014 blocks T097 (needs the webhook).
- T015 blocks T101 (needs a baseline device).

---

## Parallel example: User Story 1

```text
# After Phase 2, kick off these in parallel:
T043 (route handler)
T044 (refusal path)
T045 (request schema)
T049 (home screen)
T051 (input controller)
T055 (report screen)
T061, T062, T063, T064, T065 (unit tests)
T072, T073, T074 (server tests)
```

---

## Implementation strategy

### MVP first — US1 happy-path demo, THEN ship after US2 (H1 remediation)

1. Complete Phase 1 Setup.
2. Complete Phase 2 Foundational — including all owner-blocked decisions (T010–T016). None of the code should land in the deploy until T010 + T011 exist. For local development only, T039/T040 may use `.dev.vars` placeholders pending T012/T013.
3. Complete Phase 3 US1 (includes the promoted T090–T092 editable consent and the remediation-added T102–T111).
4. **Stop and validate the demo**: run quickstart Phases A, B, C on the baseline device. If US1 passes, the happy-path demo is good. **Do not ship from here.**
5. Complete Phase 4 US2 (cancellation + failure + offline + deployed-Worker SC-009 run at T089).
6. **Shippable MVP checkpoint**: run quickstart Phases D (failure), E (cancellation), G (unsupported language) in addition to A–C. Ship when all pass.
7. US3 (Phase 5) and Polish follow.

### Incremental delivery

1. Setup + Foundational → ship nothing; validate infra.
2. + US1 → **MVP demo**: happy-path paste-to-report.
3. + US2 → honest failure + cancellation, SC-009 measured on the deployed Worker.
4. + US3 → editable consent preview.
5. Polish + KPI run → release gate.

### Solo-developer order (recommended)

- Week 1: Phase 1 + Phase 2B/2C (client + server code foundation); T010–T016 initiated in parallel.
- Week 2: Phase 3 US1 server-side (T043–T046) + Phase 3 US1 client (T047–T060).
- Week 3: Phase 3 US1 tests (T061–T074) + a first local end-to-end run against `wrangler dev`.
- Week 4: Phase 4 US2 — includes the deployed-Worker SC-009 test (T089) once T010 + T011 are resolved.
- Week 5: Phase 5 US3 + Polish — corpus, accessibility, alerting, emergency switch.
- Week 6: Quickstart run + KPI measurement (T101) + remediation.

---

## Notes

- `[P]` tasks touch different files and have no dependency on another incomplete task.
- `[Story]` label traces the task to US1/US2/US3 for story-level accounting.
- `[OWNER]` flags tasks whose resolution needs a project-owner decision the implementer cannot make alone — hosting, keys, pricing, lab scheduling.
- Every data-model.md citation names the exact `Entity.field` so a reviewer can walk from any task to the constraint source without reading surrounding prose.
- Tests are green before each phase checkpoint. `flutter analyze` must be zero-warning before any merge, per Constitution Principle VII.
- Branching: this feature stays on `001-text-paste-analysis`; minor fixes may land directly on the branch (Constitution II), substantial sub-features would branch again from it.
- Commits: per task or per logical group; attribution follows the session's commit footer rule.
