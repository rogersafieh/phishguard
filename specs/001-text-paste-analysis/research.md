# Phase 0 Research — 001-text-paste-analysis

Every decision below is either **Confirmed** (the right pick for this slice has been
made and the plan assumes it) or **Assumed** (a reasonable default I'm proceeding with
unless you tell me otherwise). Every decision cites the spec/constitution/PRD it
answers to and names the rejected alternatives.

Decisions that genuinely cannot be made without external information (provider
pricing, device availability) are marked **Pending** with the trigger that will
resolve them.

---

## 1. State management — Riverpod

- **Decision (Confirmed)**: `flutter_riverpod` 2.x with code-generation off (manual
  providers); keep provider definitions beside the feature that owns them.
- **Rationale**: Explicit, compile-time-safe, testable without a DI container. Fits
  the constitution's four-layer rule (inward dependencies) because providers at any
  layer can depend on providers at inner layers without the UI having to construct
  services. Riverpod's `AsyncNotifier` maps cleanly to the `AnalysisAttempt` state
  machine (idle / pending / done / failed / cancelled). Cancellation integrates well
  with `ref.onDispose` and `CancelToken`.
- **Alternatives considered**:
  - *BLoC*: more ceremony per feature, boilerplate heavier for a solo developer on a
    time-boxed MVP. Not worse technically, just more code to defend.
  - *Provider (original)*: fine for simple cases, but lacks AsyncValue / robust
    disposal semantics we need for in-flight cancellation.
  - *GetX*: rejected — service-locator pattern hides dependencies and discourages
    the layered architecture the constitution requires.
  - *setState + InheritedWidget*: works for toy apps but does not scale to the
    multi-screen flow this slice already has.

## 2. HTTP client — Dio

- **Decision (Confirmed)**: `dio` 5.x with a single shared `Dio` instance exposed
  via a Riverpod provider. `CancelToken` per analysis, keyed by the client-generated
  `requestId` (UUIDv4). A single `LogInterceptor` wrapper that logs only
  `requestId`, status and duration (never body, never URL querystring) — matching
  PRD NFR-07 and Constitution III.
- **Rationale**: First-class cancellation support is essential for FR-009 / SC-009.
  Timeout, interceptors, and typed error semantics beat the vanilla `http` package
  without pulling in a heavier framework.
- **Alternatives considered**:
  - *`http`* (pub.dev/http): no first-class cancellation; would require wrapping
    streams and losing readable stack traces.
  - *`chopper`*: adds code-generation overhead; its generated clients are nice but
    the one endpoint doesn't justify the toolchain.

## 3. JSON codegen — freezed + json_serializable

- **Decision (Confirmed)**: `freezed` 2.x + `json_serializable` 6.x for `RiskReport`,
  `RiskFinding`, `AnalyzeRequest`, `AnalyzeResponse`, `ErrorEnvelope`. `riverpod` DTOs
  stay plain. `build_runner` is a dev-only dependency.
- **Rationale**: Immutable DTOs with copy / equals / toString / sealed unions. We
  want the `Result<T, AppError>` pattern for the analysis service, which `freezed`'s
  sealed classes model cleanly.
- **Alternatives considered**:
  - *Hand-written DTOs*: fewer dependencies, but means every schema change edits five
    files; wrong trade-off even for one endpoint because we also want sealed types.
  - *`dart_mappable`*: viable modern alternative; `freezed` chosen for its larger
    installed base and better error messages when generation drifts.

## 4. AI output schema validation — manual validator + zod mirror

- **Decision (Confirmed)**: The canonical schema lives in
  `contracts/risk-report.schema.json`. The **proxy** validates using `zod` before it
  ever returns a payload (any non-conforming model output becomes a 502 with a
  `SCHEMA_INVALID` error code). The **client** also re-validates after JSON decode
  via a small hand-written validator that checks enum membership, required fields,
  and the shape of `findings[]`. Belt and suspenders because NFR-12 says malformed
  AI output must never become a report.
- **Rationale**: Double validation is cheap and catches both a compromised proxy and
  a bug where the proxy's schema drifts out of sync with the client's expectations.
  Using the same JSON Schema file as the source of truth keeps them aligned.
- **Alternatives considered**:
  - *Trust the proxy*: violates Constitution III ("validate AI responses"). Rejected.
  - *Full `json_schema2` runtime validator on the client*: adds a few hundred KB and
    reflection semantics; overkill for a 4-field object.

## 5. Routing — go_router

- **Decision (Confirmed)**: `go_router` 14.x with three routes (`/home`, `/input`,
  `/report`) and one shell route for the persistent offline indicator.
- **Rationale**: Declarative, type-safe routing; good deep-link support (we don't
  need deep links in this slice but will in later slices); works smoothly with
  Riverpod via `refreshListenable` + a provider.
- **Alternatives considered**:
  - *Navigator 1.0*: adequate for three screens but doesn't scale once share / chat
    slices land.
  - *Auto-generated routes (auto_route)*: codegen cost not justified for three
    screens.

## 6. Connectivity detection — connectivity_plus

- **Decision (Confirmed)**: `connectivity_plus` 6.x behind a `ConnectivityService`
  façade so tests can inject a fake.
- **Rationale**: FR-015 requires a persistent offline indicator and blocking the
  "confirm upload" action while offline. `connectivity_plus` is the de-facto
  standard, maintained by Flutter Favorites, and gives us both one-shot and stream
  APIs. We only use it as a UX hint; the actual send-time check is HTTP failure of
  the request itself (connectivity can lie — captive portals, localhost only).
- **Alternatives considered**:
  - *Platform channel per OS*: too much code for a widely-solved problem.
  - *Trusting HTTP errors only*: works for the block itself but gives us no
    indicator to show on the input screen.

## 7. Localisation — flutter_localizations + ARB

- **Decision (Confirmed)**: `flutter_localizations` + `intl` with ARB files. `he` is
  the primary locale and the app default; `en` is a secondary locale used only for
  the handful of "language outside supported scope" strings and dev test fixtures.
- **Rationale**: Native Flutter path; works with `MaterialApp`'s locale
  resolution; ARB files are diff-friendly. Externalising strings is mandated by
  Constitution V ("every user-facing string MUST be externalised for localisation").
- **Alternatives considered**:
  - *`easy_localization`* (JSON files): simpler author ergonomics but non-standard
    and less well supported by tooling.
  - *Hard-coded Hebrew strings*: violates the constitution.

## 8. Mocks for tests — mocktail

- **Decision (Confirmed)**: `mocktail` over `mockito`.
- **Rationale**: No codegen, cleaner null-safe API, less brittle. Smaller dev-time
  footprint for a solo project.

## 9. Backend/proxy stack — Cloudflare Workers + TypeScript

- **Decision (Confirmed, revisable)**: Cloudflare Workers runtime with
  TypeScript + `itty-router` + `@anthropic-ai/sdk`. Deployment via
  `wrangler publish`.
- **Rationale**: Zero cold starts for a small proxy, generous free tier (100k
  requests / day), HTTPS by default, built-in secret management (`wrangler secret
  put ANTHROPIC_API_KEY`), KV for rate-limit counters, and an in-process cancellation
  path via `AbortController` into `fetch` (which the Anthropic SDK honours). It
  minimises operational surface area for a solo developer on a time-boxed MVP.
- **Alternatives considered**:
  - *FastAPI on Fly.io*: Python ecosystem is first-class for LLM SDKs, but adds a
    Dockerfile, container deploys, and cold-start concerns on free tiers. Would
    pick this if the course prefers Python end-to-end. Documented as a fallback.
  - *Node/Express on Render*: workable; slightly heavier than a Worker.
  - *Vercel / Netlify Serverless*: both viable; Workers chosen because Vercel's
    dev-tier retention on logs has defaulted to longer windows in the past.
  - *Supabase Edge Functions*: comparable to Workers; Workers picked for the KV
    primitive used by rate limiting.

## 10. LLM provider — Anthropic Claude Haiku 5.5 (identity verified)

- **Decision (Confirmed, revisable)**: Primary model is **Anthropic Claude Haiku
  5.5**, exact model id **`claude-haiku-5-5`**. Fallback model (invoked proxy-side
  on refusal only) is **Anthropic Claude Sonnet 5.5** (`claude-sonnet-5-5`).
  Google Gemini Flash remains an out-of-band fallback for provider-outage
  scenarios, toggled by server config — not by the client.
- **Source of truth for the model id and surface**: the Anthropic SDK reference
  (claude-api skill, Current Models table cached 2026-11-03) lists `claude-haiku-5-5`
  as the current Haiku, 1M context, $0.10 / $0.50 per million tokens for prompts
  ≤ 100K tokens (our inputs are ≤ ~1.3K tokens for 5000 chars, well under the
  break). Thinking configuration: `{type: "adaptive"}` or omitted; `budget_tokens`
  returns 400; non-default `temperature`/`top_p`/`top_k` returns 400; effort
  levels `low`–`max`, default `medium`. The Worker will send `thinking: {type:
  "adaptive"}` and leave sampling at default.
- **Refusal handling — new risk surfaced during verification**:
  Per the skill, **Haiku 5.5 has no server-side refusal fallback** (unlike the
  Opus/Sonnet tiers, which accept `betas: ["server-side-fallback-2026-07-01"]`
  plus `fallbacks: "default"`). A safety-classifier refusal on Haiku returns HTTP
  200 with `stop_reason: "refusal"` and must be handled by the proxy.
  Phishing-analysis prompts are a plausible refusal trigger because the input
  often contains urgent-financial, impersonation, or credential-extraction
  language that classifiers can mistake for the operator's own intent. Mitigation
  in the proxy:
  1. **Prompt framing**: the system prompt explicitly frames the task as
     defensive analysis of a user-supplied suspicious message, and names the
     structured risk-report contract as the only valid output path.
  2. **Proxy-side retry on refusal**: on `stop_reason: "refusal"`, the Worker
     retries once with `model: "claude-sonnet-5-5"` carrying the same prompt +
     the `server-side-fallback-2026-07-01` beta (Sonnet 5.5 supports it via the
     `fallbacks: "default"` form). We treat this as an architected recovery, not
     an outage path.
  3. **Honest surfacing of residual refusals**: if the Sonnet retry also refuses,
     the Worker returns a `RiskReport` with `riskLevel: "unknown"` and a
     `limitations` entry explaining the service could not evaluate the input.
     The client renders this exactly as any other `unknown` — no special "we
     were refused" UI, because telling an attacker what triggered the refusal
     helps the attacker.
- **Rationale for Haiku 5.5 over Opus/Sonnet as primary**: our inputs are short
  (≤ 5000 chars), the analysis is a bounded classification task, and we need
  predictable sub-15s p95. Haiku is 20× cheaper than Sonnet on input and output
  tokens, which makes the US$5/day ceiling realistic for a course project.
  Sonnet 5.5 earns its cost only on the refusal-retry path, where quality (and
  the server-side fallback support) matters.
- **Alternatives considered**:
  - *Claude Sonnet 5.5 as primary*: higher quality baseline and native
    server-side refusal fallback, at 20× the cost. If corpus testing shows
    SC-005 / SC-006 not met on Haiku, promote Sonnet to primary.
  - *Claude Opus 5.5 as primary*: overkill for this classification shape;
    rejected on cost (40× Haiku).
  - *GPT-4o-mini (OpenAI)*: comparable on Hebrew; different retention terms;
    not ruled out but would mean swapping the SDK and the structured-output
    mechanism. Kept as an escape hatch, not an active choice.
  - *Gemini 2.x Flash*: strong Hebrew, generous free tier; kept as an
    out-of-band option if Anthropic becomes unavailable.
  - *Open-source models self-hosted*: rejected (hosting cost + ops complexity).
- **Token, timeout and cost accounting (Confirmed)** — applies to both the
  primary Haiku call and the one Sonnet retry on refusal:

  | Parameter | Haiku 5.5 primary | Sonnet 5.5 retry |
  |---|---|---|
  | `max_tokens` (output cap) | 2048 | 2048 |
  | Input ceiling (prompt + system + tool schema) | 8000 tokens; requests whose encoded input exceeds this are refused with `BAD_REQUEST` before the upstream call | 8000 tokens (same request, same cap) |
  | Upstream call timeout (`AbortSignal` with `setTimeout`) | 20 s | 25 s |
  | End-to-end budget (incoming request to response) | 30 s hard ceiling at the Worker, enforced by chaining `AbortSignal.timeout(30_000)` with `request.signal` | same window; retry re-uses the remaining budget, never exceeds it |
  | Thinking | `thinking: {type: "adaptive"}` (per the claude-api skill: `budget_tokens` → 400 on Haiku 5.5 and Sonnet 5.5; non-default sampling → 400) | same |
  | Sampling | all default (per the skill) | same |
  | Cost reserved per request (max) | `8000 × $0.10/M + 2048 × $0.50/M = $0.0018` | `8000 × $2/M + 2048 × $10/M = $0.0365` |
  | Max reserved per attempt (includes worst-case retry) | — | **$0.0383** (sum of both lines) |
  | Cost accounting | After each call completes, the Worker reads `response.usage.input_tokens` + `cache_*` + `output_tokens`, multiplies by the per-model rate, and reconciles against the reservation held in the `CostCeiling` DO (see §11); on upstream failure / refusal / cancel, the reconcile path is still invoked to release the unspent reservation. | same, with separate per-model rates |

  Both numbers assume the Haiku ≤ 100K-token price band, which we are always
  in (our inputs are far below 100K). Reconcile semantics and the "stale
  reservation expiry" safeguard are spelled out in §11.

- **Pending**: final confirmation of the Anthropic account / key under which the
  Worker calls the API; trigger: account provisioned.

## 11. Rate limiting and cost control — Durable Objects (reserve-and-reconcile)

**This decision was revised after the technical risk review. KV is unsafe under
concurrency; the Workers Rate Limiting API was not approved. Both the
per-install limiter and the global cost ceiling are now backed by Durable
Objects. The architecture is reserve-before-call, reconcile-after-call, with
stale-reservation expiry to survive crashes.**

### 11.1 Per-install rate limiter — DO per install token

- **Decision (Confirmed)**: `InstallRateLimiter` Durable Object class, addressed
  by `env.INSTALL_LIMITER.idFromName(installToken)`. One instance per active
  install token. The DO persists a list of request timestamps (Unix ms) using
  its `state.storage`:

  ```ts
  // InstallRateLimiter.check()  — conceptual
  const now = Date.now();
  const windowMs = 600_000;              // 600 s, per PRD NFR-15
  const limit   = 10;                    // 10 requests per window
  const stored  = await state.storage.get<number[]>("ts") ?? [];
  const live    = stored.filter(ts => now - ts < windowMs);
  if (live.length >= limit) {
    return { allowed: false, retryAfterMs: windowMs - (now - live[0]) };
  }
  live.push(now);
  await state.storage.put("ts", live);   // atomic, durable per DO
  return { allowed: true };
  ```

- **Why this is atomic**: the Workers runtime serialises invocations per DO
  instance. Two concurrent requests on the same install token queue at the
  same `InstallRateLimiter` instance and execute in order — no read-then-write
  race. Storage writes are durable (persist across isolate eviction and Worker
  restarts).
- **Why DO per install token (not a single DO for all installs)**: a single DO
  would serialise *all* install tokens' rate-limit checks through one
  instance, creating a bottleneck. Per-install sharding costs one DO instance
  per active install, which the Workers free/paid tier handles comfortably at
  our MVP scale.
- **On exceeding the limit**: the Worker returns HTTP 429 + `RATE_LIMITED`
  with a `retryAfterMs` the client formats into "try again in X minutes" per
  PRD FR-014.

### 11.2 Global cost ceiling — single DO with reserve-and-reconcile

- **Decision (Confirmed)**: `CostCeiling` Durable Object, addressed by
  `env.COST_CEILING.idFromName("global")` — a single named instance for the
  whole deployment. Holds the authoritative daily spend state atomically.

  Persisted fields:

  ```ts
  type CostState = {
    ceilingCents:          number;        // configured daily cap, e.g. 500 ($5)
    spentCents:            number;        // settled spend for the current day
    reservedCents:         number;        // in-flight reservations
    reservations:          Reservation[]; // list of pending reservations
    resetAtUtc:            string;        // ISO 8601, next midnight UTC
  };
  type Reservation = {
    requestId:    string;
    reservedCents: number;                // max possible cost for this request
    expiresAt:    number;                 // Unix ms, now + 60 s hard expiry
  };
  ```

- **Request lifecycle** — three DO calls per analyse:

  1. **Reserve (pre-call)**: the Worker calls `CostCeiling.reserve({ requestId,
     maxCents: 4 })` where `maxCents` is the worst-case cost for one
     attempt (Haiku primary + Sonnet retry on refusal) rounded up to the
     next cent — see §10's accounting table (`$0.0383` → 4 cents).
     The DO checks `spentCents + reservedCents + maxCents ≤ ceilingCents`,
     returns `{ allowed: false, retryAfterMs: msUntilResetAtUtc }` if not,
     otherwise appends the reservation and returns `{ allowed: true }`.
     If `allowed: false`, the Worker returns HTTP 429 + `RATE_LIMITED`
     without making any upstream call.
  2. **Upstream call**: Haiku first; on `stop_reason: "refusal"` retry on
     Sonnet; on timeout / schema failure, surface as a failure.
  3. **Reconcile (post-call, in `ctx.waitUntil`)**: the Worker calls
     `CostCeiling.reconcile({ requestId, actualCents })` with the sum of
     the two models' `usage.input_tokens × rate + usage.output_tokens ×
     rate`. If the call failed, was cancelled, or was refused without a
     retry, `actualCents` is the actual tokens consumed so far (often zero
     on cancel before the upstream SDK writes any output). The DO moves
     `actualCents` from `reservedCents` into `spentCents` and removes the
     reservation entry.

  `ctx.waitUntil(reconcile(...))` ensures reconciliation runs even after the
  response has been sent to the client — so cancellations and interrupted
  requests still release their reservations, up to the Worker's per-request
  CPU/time budget.

- **Concurrent requests**: the DO's per-instance serialisation gives us
  atomic reserve / reconcile. A reservation reserved by request A and a
  reserve call from request B are processed in order; B sees the updated
  `reservedCents` from A's call.

- **Stale-reservation expiry (survives crashes)**: on every `reserve` and
  `reconcile` call, the DO first removes any reservations whose `expiresAt
  < Date.now()`. Expiry is set to `now + 60 s` at reserve time — long
  enough to cover our 30 s end-to-end budget plus retry, short enough that
  a crashed/leaked reservation is cleaned up on the next request. If no
  request arrives for a long time, the daily reset at `resetAtUtc` also
  clears stale state. These two mechanisms together bound reservation
  leakage to at most 60 s of over-booking at any moment.

- **Daily reset**: on every call, the DO checks `now >= resetAtUtc`; if so,
  it resets `spentCents = 0`, clears any lingering reservations, and bumps
  `resetAtUtc` to the next UTC midnight.

- **Cancellation-safe**: the `ctx.waitUntil(reconcile(...))` path is
  invoked in a `try…finally` wrapping the upstream call, so a client
  disconnect (§12) that aborts the upstream fetch still releases the
  reservation with the actual token usage recorded up to that point.

- **Refusal-retry-safe**: the Worker tracks both models' `usage` and sends
  the sum at reconcile time. Partial charges (Haiku refused, Sonnet
  succeeded) are billed accurately.

- **Alternatives considered and rejected**:
  - *Workers Rate Limiting API*: rejected by the project owner on review —
    first-party atomicity isn't guaranteed at the 10-req/600-s granularity
    required, and the API doesn't carry the reserve/reconcile shape cost
    control needs.
  - *KV with a sliding-window script*: unsafe under concurrency, as
    documented above.
  - *A single DO for all installs*: serialises every rate check through
    one instance; bottleneck.
  - *No reservation (bill-after-the-fact only)*: a burst of concurrent
    requests can collectively exceed the ceiling before any of them bills.
    Reservation is the mechanism that bounds the exposure.

### 11.3 Install token safeguards

- **Install token** (unchanged) — 128-bit random value generated on first
  app launch, sent as `X-Install-Token`. Not a credential; not for identity;
  not stable across reinstalls.

- **Acknowledged limitation**: an install token is **client-generated and
  user-rotatable**. A user who reinstalls the app, wipes app data, runs the
  app on multiple emulators, or scripts token generation gets a fresh
  per-install allowance each time. **The per-install rate limit alone does
  NOT prevent a determined abuser** from issuing thousands of requests in a
  minute by rotating tokens; it only prevents a casual single-user runaway
  loop.

- **Additional deployment safeguards (confirmed as part of the deployment
  contract, not application code)**:

  1. **Global cost ceiling** (§11.2) — the ultimate backstop. Whatever
     per-install limits an abuser dodges, the daily US$5 reserve/reconcile
     ceiling caps the project's total exposure.

  2. **Per-IP rate limit at the Cloudflare edge** — a second
     `IpRateLimiter` Durable Object keyed by `request.headers.get("CF-Connecting-IP")`,
     with a looser bound (e.g. 60 requests / hour / IP). Catches bulk
     token rotation from a single network location. Documented as
     best-effort because mobile IPs change often and NAT is common, but
     cheap to implement and meaningful against single-attacker abuse.

  3. **Cloudflare WAF managed rules + Bot Fight Mode** enabled on the
     Worker's zone (deployment-level config, no code change): auto-blocks
     known abuse signatures and headless-browser signatures.

  4. **Firewall rule**: block requests whose `User-Agent` does not look
     like a reasonable Dart/Flutter HTTP client (e.g. refuse browsers,
     curl without an explicit allowlist header — documented, not hard
     enforced in the MVP).

  5. **Alerts** — a scheduled Worker (cron trigger, hourly) queries
     `CostCeiling` and sends an email / webhook when `spentCents +
     reservedCents > 0.5 × ceilingCents` before 12:00 UTC on the same day.
     Gives the owner a chance to disable or throttle before the ceiling
     hits.

  6. **Emergency switch** — a `DISABLED` env var (not a secret) that the
     owner can flip and `wrangler publish` within minutes. All analyze
     calls return HTTP 503 immediately. This is the "Cloudflare dashboard
     emergency brake" of last resort.

  7. **Future hardening (documented, not in MVP)**:
     - **Signed install attestation** — the client proves it is a signed
       release (Play Integrity / App Attest). Not practical for a course
       project with sideloading.
     - **Per-account tokens** — tied to a Firebase / Supabase / Sign-in
       account the user creates. Introduces accounts, which the PRD
       explicitly rules out in the MVP.
     - **Device-bound tokens issued only after an OTP flow** — same
       objection.

- **Trade-off (documented honestly)**: without accounts and without app
  attestation, the MVP's defences are: per-install sliding window (casual),
  per-IP sliding window (single-attacker), global cost ceiling (absolute
  cap), hourly spend alert (human in the loop), emergency switch
  (recovery). These are enough for a course project with a $5/day budget.
  They are **not enough for a production launch** — any such launch would
  require adding signed-attestation or account-based rate limits before
  removing the ceiling.

- **Pending**: confirm the Cloudflare account tier includes Durable Objects
  (Workers Paid plan or higher — $5/month). Trigger: before first
  `wrangler publish`. If the account is free-tier only, Durable Objects
  are unavailable and we must either upgrade the plan or move the proxy
  to a different runtime (FastAPI on Fly.io documented as the fallback in
  §9).

## 12. Cancellation propagation — connection-close signal, not a separate endpoint

**This decision was revised after review. The original "shared `Map<requestId,
AbortController>` across Worker invocations" design cannot work on Cloudflare
Workers and has been dropped. The user-facing promise from Clarification #2 is
preserved; only the mechanism changes.**

- **Why a separate `POST /v1/analyze/{id}/cancel` endpoint on a stateless
  Worker is wrong**: Cloudflare Workers run in per-request V8 isolates with no
  shared process memory across invocations. Two calls that arrive at the same
  Worker script — even on the same Point of Presence, even milliseconds apart —
  land in independent isolates by default, and there is no guarantee that the
  isolate handling `POST /v1/analyze` is the same one that later handles
  `POST /v1/analyze/{id}/cancel`. A `Map<requestId, AbortController>` stored at
  module scope therefore cannot be reached by the cancel call. Addressable
  shared state on Workers requires **Durable Objects** (`idFromName(requestId)`
  → the runtime routes to a single named instance), WebSockets (shared
  connection), or an external store.
- **Decision (Confirmed)**: Use the **incoming request's `AbortSignal`** as the
  cancellation channel. The Flutter client cancels its Dio request via
  `CancelToken`, which closes the HTTP connection to the Worker. The Worker
  explicitly chains `request.signal` into the Anthropic SDK call via the SDK's
  `{ signal }` request option, combined with a per-attempt timeout:

  ```ts
  // src/routes/analyze.ts  — conceptual, not implementation
  const attemptTimeout = AbortSignal.timeout(20_000);          // 20 s Haiku cap
  const combined       = anyAbort([request.signal, attemptTimeout]);
  const upstream       = await anthropic.messages.create(
    {
      model:      "claude-haiku-5-5",
      max_tokens: 2048,
      thinking:   { type: "adaptive" },
      // ...
    },
    { signal: combined },                                       // explicit
  );
  ```

  When the client disconnects, `request.signal` fires, the Anthropic SDK
  aborts its underlying `fetch` with the same signal, and the upstream model
  call is cancelled on the provider's side on a best-effort basis. All of
  this happens inside a single Worker isolate, so no shared state is needed
  and no second HTTP round-trip is required. **The `{ signal: combined }`
  option on the SDK call is mandatory** — without it the SDK uses its own
  internal timeout and does not observe client disconnect.

- **`wrangler.toml` requirement — Confirmed**: pin the Workers runtime to a
  compatibility date that supports current Fetch API `AbortSignal` semantics
  and the `AbortSignal.timeout()` static constructor:

  ```toml
  # wrangler.toml
  compatibility_date = "2026-11-17"
  compatibility_flags = ["nodejs_compat"]   # for the Anthropic SDK
  ```

  2026-11-17 was approved by the project owner as the floor; later dates are
  acceptable. Older dates may miss `AbortSignal.timeout()` and the
  propagation-into-subfetches behavior we rely on; any revision of this field
  requires re-running the Phase H deployed-Worker cancellation test (see
  quickstart Phase E).

- **Honest guarantees — Confirmed**: neither this spec nor the contracts nor
  the UI MUST promise:
  - that the upstream call is actually aborted (it depends on SDK signal
    propagation to the provider's side plus the provider honouring the
    abort, and may be racing a response already in flight);
  - that the Worker receives / observes the client disconnect within any
    specific deadline (TCP close propagation, Cloudflare routing, and
    Worker scheduling all introduce variable latency).

  What we *do* guarantee, and test: the client stops waiting immediately on
  user cancel; no report is created or stored for a cancelled attempt even
  if a late response arrives; and the user-facing wording after a cancel is
  honest about "best effort".

- **How this maps to Clarification #2's wording**: the clarification said *"The
  client MUST signal cancellation to the proxy using the request identifier;
  the proxy MUST attempt a best-effort abort of the upstream model call; any
  late response MUST be discarded locally and never stored; user-facing wording
  after a cancel MUST be honest that the abort is best-effort."* All four
  clauses are satisfied by the connection-close mechanism — the `requestId` is
  already in the open request body for correlation with the Worker's log line,
  and "signalling cancellation" is exactly what closing the connection does.
  The mechanism is simpler and more reliable than a separate endpoint.
- **Consequence**: the `POST /v1/analyze/{requestId}/cancel` endpoint originally
  drafted in `contracts/cancel.openapi.yaml` is **removed from the MVP contract
  surface**. If a future slice needs an out-of-band cancel (e.g. a user wants
  to cancel analyses from a different device, or after the client crashed), we
  can add it then — backed by a Durable Object per requestId (see below).
- **Alternatives considered**:
  - *Separate cancel endpoint backed by a Durable Object per requestId*:
    correct and works, but adds one DO instantiation per analysis (every call
    gets `env.CANCELLERS.idFromName(requestId)`) plus a second HTTP round-trip
    on cancel. For a slice whose SC-009 target is 10/10 cancels signalled in
    ≤ 500 ms and whose Clarification #2 commitment is best-effort, the extra
    latency and cost are unjustified when connection-close already gives us
    best-effort. Documented as a fallback if we later need pure out-of-band
    cancel semantics the connection-close path cannot provide.
  - *Stateful backend (FastAPI on Fly.io)*: a single long-running process can
    hold the `Map<requestId, AbortController>` natively. This would make the
    original design work, at the cost of switching the entire proxy runtime
    for one feature. Not worth it.
  - *Client-only discard (no server-side abort at all)*: rejected by the
    Clarification #2 outcome.
- **Client-side wording**: the Hebrew cancel confirmation remains honest about
  "best effort" and does not claim the message was never processed (SC-009).
  Exact localised string decided in the l10n pass.

## 13. Logging — requestId + duration + code only

- **Decision (Confirmed)**: Both client and Worker log exactly three fields per
  request: `requestId`, `duration_ms`, `code` (HTTP or app-defined). No bodies, no
  text snippets, no URLs beyond the route. The `LogInterceptor` on Dio and the
  Worker's `middleware/logging.ts` enforce this by construction (they never see
  the payload).
- **Rationale**: PRD NFR-07 + Constitution VI. Making "no content logging"
  structural rather than policy-only removes a whole class of privacy defects.
- **Alternatives considered**:
  - *Structured JSON logs with redaction*: works but harder to prove correct than
    an interceptor that doesn't touch the body in the first place.

## 14. Baseline device for KPI-5 measurements

- **Decision (Confirmed)**: **Xiaomi Redmi Note 11** (Android 13, 4 GB RAM). The
  course lab has one on hand and it sits near the lower end of the declared
  minimum (Android 10+), which makes the p95 ≤ 15 s measurement defensible rather
  than optimistic.
- **Rationale**: PRD §15 Q-07 flagged this as a decision owed before KPI measurement.
  Measuring on a 2026 flagship would understate real latency; measuring on a
  2019 1 GB device would overstate it. A 2022 4 GB device is a fair proxy for the
  target audience's hardware.
- **Alternatives considered**: Pixel 7 (too fast, flatters the result), Samsung A03
  (too slow, likely fails KPI-5 for reasons unrelated to the app).

## 15. Evaluation corpus — in-repo, project-authored

- **Decision (Confirmed)**: `test/corpus/text_corpus_v1/` holds 100 messages — 50
  plausible phishing, 50 plausible legitimate — split roughly evenly between
  Hebrew and English. A `manifest.json` maps each message id to language,
  ground-truth label, and source note. Authored for this project; no PII; no
  verbatim real-world messages (paraphrased to remove identifying details).
- **Rationale**: Keeps SC-004/005/006 measurable locally without pulling a
  third-party dataset and inheriting licence or retention obligations.
- **Alternatives considered**:
  - *PhishTank / open datasets*: licences vary and most samples are English URLs
    only, not the SMS-length Hebrew text we actually need.
  - *External storage with a URL*: adds CI network cost and fragility.

## 16. Linting — flutter_lints + very_good_analysis

- **Decision (Confirmed)**: Keep `flutter_lints` (already present as dev dependency)
  and layer `very_good_analysis` on top for stricter lints that help a solo
  developer avoid common pitfalls. Rules that contradict this slice's needs are
  explicitly disabled in `analysis_options.yaml` with a comment.
- **Rationale**: Constitution VII requires `flutter analyze` with zero warnings.
  Stricter rules catch issues earlier.

## 17. Secrets handling in the client

- **Decision (Confirmed)**: The client holds **no secrets** for this slice. The
  install token is a random identifier, not a credential. The API base URL is
  supplied at build time via `--dart-define=API_BASE_URL=…` and is not sensitive
  (the Worker is public by design; authentication is at the request level).
- **Rationale**: Constitution III mandates no provider keys in the bundle. We have
  no other secrets to manage in this slice.

## Open items carried forward (Pending)

| Item | Blocker | Who resolves | When |
|---|---|---|---|
| Anthropic account/key under which the Worker calls the API | Account provisioning | Project owner | Before first `wrangler deploy` |
| Final daily $ cap for the Worker + Anthropic account | Provider pricing confirmation | Project owner | Before launch |
| Confirmation that Xiaomi Redmi Note 11 is actually available in the course lab on the measurement day | Lab scheduling | Project owner | Before the KPI-5 measurement run |
