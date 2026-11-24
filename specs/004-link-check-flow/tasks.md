# Feature 004 — tasks

**Spec:** [spec.md](spec.md) · **Plan:** [plan.md](plan.md)
Every new or changed file maps to a task here (Constitution, Spec Kit
traceability gate).

## Phase 1: governance (must precede code — Constitution I, VIII)

- [X] T401 PRD Amendment 002 creating FR-24, extending §11 (API surface +
  rate limits), §6 (KPI applicability), S01 and US-01, in
  `docs/PRD_AMENDMENT_002_ai_free_url_check.md`
- [X] T402 Constitution v2.1.0 → v2.2.0: Principle IV "No level is also an
  answer"; Principle VIII envelope + FR-24; API-surface, no-network-to-URL,
  no-AI-key and separate-bucket constraints, in
  `.specify/memory/constitution.md`
- [X] T403 Feature spec in `specs/004-link-check-flow/spec.md`
- [X] T404 Plan with the Constitution Check in
  `specs/004-link-check-flow/plan.md`
- [X] T405 This task list

## Phase 2: server — request contract

- [X] T406 Strict `CheckUrlRequestSchema` (UUIDv4 `requestId`, `text` 1–2048
  non-whitespace, semver `clientVersion`, `.strict()`), failure message static
  and value-free, in `server/src/schemas/check_url_request.ts`
- [X] T407 Carry the validated body on the request context, in
  `server/src/context.ts`

## Phase 3: server — separate rate limiting, no AI cost reservation

- [X] T408 Optional `{ limit, windowMs }` override on `InstallRateLimiter
  .check()`, defaulting to the FR-24-unrelated analyze values, in
  `server/src/durable/install_rate_limiter.ts`
- [X] T409 Same for `IpRateLimiter.check()`, in
  `server/src/durable/ip_rate_limiter.ts`
- [X] T410 `enforceUrlCheckLimits` — `urlcheck:`-prefixed instances, 30/10 min
  per install, 180/h per IP, **no cost reservation**, in
  `server/src/middleware/limits.ts`

## Phase 4: server — the endpoint

- [X] T411 `handleCheckUrl`: call `analyseUrlsInText`, project to the wire
  shape, strip `basis` and `unparsedSample`, stamp `checkedAt` and
  `policyVersion`, emit an explicit no-URL finding, in
  `server/src/routes/check_url.ts`
- [X] T412 Mount `POST /v1/check-url` — auth → validate → url-check limits →
  handler, **without** `requireProviderConfigured`, in `server/src/router.ts`

## Phase 5: server — tests

- [X] T412a `bucketEnv()` test double — limiter namespaces that keep REAL
  per-instance sliding-window state (the existing `fakeEnv` returns one shared
  stub and so cannot show two buckets are independent), and a `COST_CEILING`
  that **throws on any access**, in `server/test/support/fake_env.ts`
- [X] T413 Schema tests: bounds, strictness, UUID/semver shapes, and that no
  failure message echoes the input, in `server/test/check_url_schema.test.ts`
- [X] T414 Endpoint tests: 200 with every AI secret empty; the response carries
  no risk vocabulary; malformed / unsupported-scheme / Unicode / shortened /
  bidi / raw-IP / credential-bearing / no-URL shapes each answered; 401 and 400
  paths, in `server/test/check_url.test.ts`
- [X] T414a No-network test: `fetch` and `WebSocket` replaced with throwing
  stubs, and the route still answers 200 — requirement 11 and the
  Constitution's "no network access to a checked URL, ever", in
  `server/test/check_url.test.ts`
- [X] T415 Limit tests: separate buckets, exhausted analyze bucket still allows
  a check, `COST_CEILING` never touched, 429 carries `retryAfterMs`, in
  `server/test/check_url_limits.test.ts`
- [X] T416 Privacy tests: no path/query/fragment/userinfo in any response
  field across the M1+M2a corpora, in `server/test/check_url_privacy.test.ts`
- [X] T417 workerd runtime test: the real runtime, no key, end-to-end through
  the router, in `server/test-workers/check_url.spec.ts`

## Phase 6: client — data and domain

- [X] T418 Domain model + `UrlEvidenceKind` / `UrlEvidenceCode` enums with
  `unknown` sentinels, in `lib/domain/urlcheck/url_check_result.dart`
- [X] T419 Tolerant DTO parsing — an unrecognised `kind`/`code` degrades to the
  sentinel instead of throwing, in `lib/data/urlcheck/url_check_dtos.dart`
- [X] T420 Dio client for `/v1/check-url` reusing `dioProvider` and the privacy
  log interceptor, in `lib/data/urlcheck/url_check_api.dart`
- [X] T421 Riverpod service: idle → pending → ready/failure, single-flight,
  consumes a single-use `ConsentDecision`, in
  `lib/domain/urlcheck/url_check_service.dart`

## Phase 7: client — screens and copy

- [X] T422 Hebrew + English copy, including one string per `EvidenceCode` and
  the path/query-token disclosure, in `lib/l10n/app_he.arb`, `app_en.arb`
- [X] T423 `EvidenceCode` → ARB lookup with a safe fallback for unknown codes,
  in `lib/features/linkcheck/evidence_strings.dart`
- [X] T424 Paste screen with the inline consent block and the single
  transmission site, in `lib/features/linkcheck/link_input_screen.dart`
- [X] T425 Findings screen: registrable domain first, then indicators,
  attribution, observations, limitations; all inert, in
  `lib/features/linkcheck/link_result_screen.dart`
- [X] T426 Second home action (FR-01 as amended), in
  `lib/features/home/home_screen.dart`
- [X] T427 Routes `/link` and `/link/result`, in `lib/app.dart`

## Phase 8: client — tests

- [X] T427a `FakeUrlCheckApi`, `validCheckUrlJson()`, `checkFinding()` and
  `linkCheckOverrides()` added to the shared scaffolding, in
  `test/support/harness.dart`. `sentBodies` being empty is how every consent
  test proves nothing was transmitted
- [X] T428 DTO tolerance unit test, in `test/unit/url_check_dto_test.dart`
- [X] T429 Every `EvidenceCode` has a Hebrew string; unknown degrades, in
  `test/unit/evidence_strings_test.dart`
- [X] T430 Input + consent widget tests: nothing sent before confirm; the
  disclosure names the token risk; cancel transmits nothing, in
  `test/widget/link_input_test.dart`
- [X] T431 Result widget tests: sections render by kind, no risk wording, no
  clickable link, no-URL case, unknown-code fallback, in
  `test/widget/link_result_test.dart`
- [X] T432 Accessibility test for the new screens (tap targets, labels,
  word+icon), in `test/widget/link_result_a11y_test.dart`
- [X] T433 Integration test for the whole flow against a fake API, in
  `integration_test/link_check_flow_test.dart`

## Phase 9: verification

- [X] T434 `npm run typecheck`, `npm test`, `npm run test:workers`
- [X] T435 `flutter analyze`, `flutter test`
- [X] T436 **Debug-only** Android cleartext exception for the emulator host
  alias `10.0.2.2`, in `android/app/src/debug/AndroidManifest.xml` and
  `android/app/src/debug/res/xml/network_security_config.xml`. Base config
  keeps `cleartextTrafficPermitted="false"`; release builds do not contain
  these files, so HTTPS-only enforcement is untouched (Constitution III)
- [X] T437 Live-Worker integration test — the only test in the repo that makes
  a real network request, skipped without `--dart-define=API_BASE_URL`, in
  `integration_test/link_check_live_worker_test.dart`
- [X] T438 Pixel 8 emulator run against local `wrangler dev` with
  `ANTHROPIC_API_KEY` empty, reaching the host Worker at
  `http://10.0.2.2:8787`. Measurements recorded in spec.md §5.1
- [X] T439 `server/.dev.vars` with an explicitly EMPTY `ANTHROPIC_API_KEY`,
  documenting the test condition. Gitignored, never committed

### Environment repair found along the way (no repo change)

Six pub-cache entries were **empty directories** — extracted packages with no
contents — which caused two long-standing symptoms that looked unrelated:

| Empty entry | Symptom it caused |
|---|---|
| `connectivity_plus-7.3.2` | `flutter analyze` reported 6 errors in `connectivity_service.dart` ("Undefined class 'Connectivity'") |
| `jni-1.2.1` | **every Android build failed**: `'JType' isn't a type` inside `shared_preferences_android`'s generated code |
| `shared_preferences_linux-2.4.1`, `shared_preferences_windows-2.4.1`, `path_provider_linux-2.2.2`, `path_provider_windows-2.3.0` | the recurring "references X as the default plugin, but the package does not exist" warnings on every flutter command |

Repaired by deleting each empty directory and re-running `flutter pub get`.
**Nothing in the repository was changed** — no pubspec edit, no version
change, no override. `pubspec.lock` is byte-identical. The warnings and the
analyzer errors are gone, and Android builds again.

Worth recording because the symptoms pointed at three different causes
(a dependency constraint bug, a plugin-platform misconfiguration, our own
code) and had one.

## Owner decisions — resolved 2026-11-24

- [X] T440 PRD Amendment 002 and Constitution v2.2.0 **approved by the project
  owner**, each with one correction, both applied:
  - **Amendment 002:** FR-24 stays `Must`; separate rate limits, KPI
    exclusions, explicit consent and the no-risk-level / no-safety-claim
    prohibition all retained. **Correction:** the amendment said FR-24 "costs
    nothing per request", which overstated it. It now states that FR-24 incurs
    **no AI-provider cost** while still consuming hosting request quota, CPU
    time and Durable Object operations — real infrastructure and operational
    costs. "AI-free" is now defined in the document as "no AI-provider cost",
    never "no cost".
  - **Constitution v2.2.0:** MINOR classification and the Principle IV changes
    retained. **Correction:** "No network access to a checked URL, ever" was
    scoped. The restriction is unchanged in force **for the FR-24 offline
    structural path**, and a paired clause defers rather than forbids a future,
    separately specified threat-intelligence / reputation / advanced
    verification capability, behind five preconditions. That clause authorises
    nothing now.
- [X] T441 Branch `004-link-check-flow` created from `0784be6` with all
  uncommitted work preserved; `specs/004-ai-free-url-check/` renamed to
  `specs/004-link-check-flow/` to satisfy the Constitution's "branch name
  matching the spec directory", and all 11 internal references updated
- [ ] T442 Regenerate the PRD PDF from Amendments 001 and 002 before MVP
  submission. **Owner decision 2026-11-24: deferred.** The original PDF stays
  unchanged; both amendment Markdown files remain normative for the sections
  they name; PDF consolidation is pending and this task stays open.

  **The PDF was generated by a script, not written in a word processor.** Its
  metadata reads `producer: ReportLab PDF Library - (opensource)`,
  `creationDate: 2026-11-18 18:21:34 +02:00`, with a bookmark outline and
  selectable text (no page images). **That generator script is not in this
  repository** — `docs/` holds only the two PDFs and the two amendment
  Markdown files, and a repo-wide search finds no `.docx`, `.odt`, `.tex` or
  equivalent source.

  So T442 has two possible paths, and which one applies is the owner's to
  answer:

  1. **The ReportLab script still exists outside the repo.** Then T442 is:
     bring it into `docs/` (so the PRD stops being un-regenerable), apply the
     section edits below, re-run it, bump the version block from
     `1.0 | 18.11.2026`, and commit the script alongside the PDF.
  2. **The script is lost.** Then the PDF's text is still fully extractable
     (21 pages, selectable Hebrew), so the content can be recovered — but the
     layout, fonts and RTL handling would have to be rebuilt. In that case the
     honest options are to reconstruct a generator, or to declare the PDF
     frozen at v1.0 and let the amendment Markdown files remain normative, as
     each one's header already states.

  **Sections requiring edits, from both amendments:**

  | § | Amendment 001 (FR-23) | Amendment 002 (FR-24) |
  |---|---|---|
  | §6 KPIs | — | KPI-2/3/4/5 applicability note; KPI-6 gains the new consent path |
  | §7 scope table | clarifying sentence on background reading | home row gains the second check action |
  | §8 FRs | new FR-23 row | new FR-24 row; FR-01 gains the second action |
  | §9 US-01 | mapping + 3 scenarios | mapping + 6 scenarios |
  | §10 screens | — | S01 shows two check actions |
  | §11 interfaces | — | new `POST /v1/check-url` row |
  | §12 permissions | new inbound-share row | — |
  | §13 NFRs | — | NFR-15 gains the separate bucket with no AI-provider cost |

  Until T442 is done, both amendment files govern the sections they name —
  which is already stated in each file's header, so the MVP is not blocked on
  this; submission is.
- [ ] T443 Owner review of the brand registry (Feature 003 T383) — until then
  the link check produces no brand attribution for any URL, which is the
  largest gap between what this flow can do and what it does

## Carried forward, still open

T074 (ajv), T077 (miniflare burst), T089 (deployed Worker), T103 (live-key
eval), T116 (Durable Object runtime tests), T343 (re-pin workerd compat date),
T344 (`@cloudflare/vitest-plugin` migration), T370 (`THIRD_PARTY_NOTICES.md`,
release blocker), T371 (dispute contact channel, release blocker), T382/T392/
T393 (registry evidence), T326/T372 (M2b).
