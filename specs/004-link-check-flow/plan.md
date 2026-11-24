# Feature 004 — implementation plan

**Spec:** [spec.md](spec.md) · **Branch target:** `004-link-check-flow`
**Stack:** unchanged — Cloudflare Workers + TypeScript (server), Flutter + Riverpod
+ go_router (client). No new runtime dependency on either side.

---

## 1. Constitution Check (v2.2.0)

| Principle | How this plan complies |
|---|---|
| **I. PRD traceability** | Every file maps to a task below; FR-24 created by PRD Amendment 002 before any code was written. The amendment and the constitution bump are themselves tasks (T401–T402). |
| **II. Privacy, explicit consent** | One transmission site in the whole flow (`_confirmSend`), wired to an `onPressed` and nothing else. Fresh single-use `ConsentDecision` per send. Consent block shows the exact bytes, the destination, and the path/query-token risk. Cancelling transmits nothing. No new permission; no background read. |
| **III. Security** | No key is added to the client. The new endpoint needs **no** provider secret. Input is untrusted: strict zod, 2048 cap, no value echoed in errors. The engine is pure and reads no network. Output is a fixed shape the client validates. No clickable link. |
| **IV. No false certainty** | **No risk level is emitted** — the amended "No level is also an answer" clause. The absence of findings is stated as "nothing found is not nothing present", never as an empty result or a reassurance. Screen titled בדיקת קישור, never דוח. |
| **V. Hebrew-first, accessible** | All new copy in `app_he.arb` (template) + `app_en.arb`. Every evidence code gets a Hebrew string; unknown codes degrade without English leaking. Hosts bidi-isolated. Reuses `AppWidgets`, so 48 px targets, word+icon, contrast and 200 % scaling hold by construction. |
| **VI. Data minimisation** | Nothing persisted: no history row, no `ScanRecord`, no stored URL. Server logs only `requestId`/duration/status. Response omits `basis` and `unparsedSample`. 2048 cap over 5000 because less is received. |
| **VII. Engineering quality** | Unit tests for the pure mapping and the code coverage; widget tests for consent, non-clickability, evidence rendering and the no-URL case; one integration test for the end-to-end flow; backend tests for the endpoint, buckets, key-absence and privacy. `flutter analyze` and `flutter test` green before review. |
| **VIII. MVP scope** | FR-24 is inside the envelope as amended. No new screen number — the flow is a second path out of S01. No dead buttons. |
| **IX. Incremental, verified** | One demoable slice. Claims backed by test output and an emulator run, not inspection. |

**Gate outcome:** no violations. The two principles this feature pressed on
(IV and the API-surface constraint) were amended *first*, with written rationale,
rather than reinterpreted.

---

## 2. Server changes

| File | Change |
|---|---|
| `src/schemas/check_url_request.ts` | **new** — strict zod schema, 2048 cap, static failure message |
| `src/routes/check_url.ts` | **new** — calls `analyseUrlsInText`, projects to the wire shape, strips `basis`/`unparsedSample` |
| `src/middleware/limits.ts` | **edit** — add `enforceUrlCheckLimits`: the two buckets, **no** cost reservation |
| `src/durable/install_rate_limiter.ts` | **edit** — `check()` takes optional `{ limit, windowMs }` |
| `src/durable/ip_rate_limiter.ts` | **edit** — same |
| `src/router.ts` | **edit** — mount `POST /v1/check-url` without `requireProviderConfigured` |
| `src/context.ts` | **edit** — carry the check-url body |

No change to `providers/`, `cost_ceiling.ts`, `routes/analyze.ts`, the AI prompt,
`wrangler.toml` (no new DO class ⇒ no migration), or anything under `src/url/`.

**The engine is reused, not reimplemented.** `check_url.ts` calls
`analyseUrlsInText(text)` and projects the result. It contains no parsing, no
PSL logic, no brand logic and no evidence construction.

## 3. Client changes

| File | Change |
|---|---|
| `lib/domain/urlcheck/url_check_result.dart` | **new** — domain model + evidence kind/code enums |
| `lib/data/urlcheck/url_check_api.dart` | **new** — Dio client for `/v1/check-url`, reusing `dioProvider` |
| `lib/data/urlcheck/url_check_dtos.dart` | **new** — hand-written parsing with unknown-code tolerance |
| `lib/domain/urlcheck/url_check_service.dart` | **new** — Riverpod state machine (idle/pending/ready/failure) |
| `lib/features/linkcheck/link_input_screen.dart` | **new** — paste + inline consent + the one send action |
| `lib/features/linkcheck/link_result_screen.dart` | **new** — the four evidence sections |
| `lib/features/linkcheck/evidence_strings.dart` | **new** — `EvidenceCode` → ARB key, with safe fallback |
| `lib/features/home/home_screen.dart` | **edit** — second action (FR-01 as amended) |
| `lib/app.dart` | **edit** — `/link`, `/link/result` routes |
| `lib/l10n/app_he.arb`, `app_en.arb` | **edit** — new copy incl. one string per evidence code |

Layering matches the existing app: `features/` → `domain/` → `data/`, inward only.

### Why hand-written DTO parsing rather than freezed/json_serializable

The existing `analysis_dtos` are generated. Here the parsing must be **tolerant
in one specific way** — an unrecognised `code` or `kind` must degrade to a
sentinel rather than throw — because the server may add codes before the client
is rebuilt. Generated `fromJson` throws on an unknown enum value, which would
turn a new finding into a total parse failure and show the user an error instead
of the other findings. Hand-writing the two enum decoders is a dozen lines and
makes the tolerance explicit and testable.

---

## 4. Test plan

| Layer | Files |
|---|---|
| Server (Node) | `test/check_url.test.ts`, `test/check_url_schema.test.ts`, `test/check_url_limits.test.ts`, `test/check_url_privacy.test.ts` |
| Server (workerd) | `test-workers/check_url.spec.ts` — real runtime, no key |
| Flutter unit | `test/unit/url_check_dto_test.dart`, `test/unit/evidence_strings_test.dart` |
| Flutter widget | `test/widget/link_input_test.dart`, `test/widget/link_consent_test.dart`, `test/widget/link_result_test.dart`, `test/widget/link_result_a11y_test.dart` |
| Flutter integration | `integration_test/link_check_flow_test.dart` |
| Emulator | Pixel 8, local `wrangler dev`, `ANTHROPIC_API_KEY` empty |

## 5. Risks

| Risk | Mitigation |
|---|---|
| The registry is silent (0 approved domains), so brand detection does nothing in this flow | Stated in the spec §7 and on screen. The flow still delivers M1 structural findings and zone observations. Owner review of the registry is the unblock |
| Users read "no findings" as "safe" | Explicit on-screen notice; no `low`; no empty-state reassurance; `no_evidence_found` rendered as a limitation |
| A future evidence code reaches an older client | Tolerant decoding + fallback row, unit-tested across the whole `EvidenceCode` union |
| The endpoint is abused | It has no AI-provider cost but does consume hosting request quota, CPU and DO operations, so abuse is a denial-of-wallet surface even with the AI path untouched. Two bounded buckets; IP bucket as the backstop against token rotation |
| Emulator cannot reach `localhost` | `10.0.2.2` is the host loopback from an Android emulator; recorded in the task |
