# Feature 010 research: audit, AI configuration, security, beta scope

**Date:** 2026-12-08. **Branch:** `010-beta-readiness`. Every statement below was
checked on this branch, on the emulator (emulator-5556, Android 16, API 36) or
in the server's test suites. Nothing was deployed and no billable request was made.

## R1. Feature 009 verification

| Item | Result |
|---|---|
| Commits | Feature 009 is in local history (last commit `b782fae`, checklist); not pushed, not merged |
| Regression after 010 changes | `flutter test` 1,152 pass; `flutter analyze` clean (R7 has the full run) |
| Source provenance | `specs/009-official-references/research.md` names the UPU S10 standard and the two official addresses, with the date they were found; G-009-R still requires the owner to open both by hand |
| S10 wording (BR-01) | **Fixed.** A format match said "matches the documented format", and the item heading named Israel Post as if it were the issuer. It now says the number is only well formed, not who issued it or that it exists, and the heading says "to check with Israel Post". Invariant test: `test/unit/references/invariants_test.dart` |
| Release exclusion | FR-30 is still compiled out of release: 0 FR-30/FR-28 strings in a release `libapp.so` built **with** both development flags (R6) |

## R2. Capability audit

Classes: **Fully functional** (works in a release build, needs nothing external);
**Locally functional** (works end to end against the real local Worker; needs a
deployment and, for AI, a key); **Development-only** (compiled behind a flag that
release ignores, or a test tool); **Externally blocked** (needs a decision, account,
licence or permission from outside engineering); **Not implemented**.

| Capability | Class | Evidence / what is missing |
|---|---|---|
| FR-23 share text into the app | Fully functional | Profile APK on emulator: `am start SEND` opened the input with the text and the "came from another app" notice |
| FR-29 Hebrew/English, RTL/LTR | Fully functional | `language_switch_test`, `language_switch_flow_test`; only the code is stored |
| Input, consent gate, cancel, progress, failure states | Fully functional | Widget suites; device journeys; one consent per text |
| "Not configured" when the build has no valid address | Fully functional | New: refused before sending (`NotConfiguredInterceptor`), HTTPS-only in release (`Env.isAllowedBaseUrl`) |
| FR-24 structural link check | Locally functional | Real Worker, no AI, no key: `link_check_live_worker_test` 5/5 together with the summary test, against the production entry. Needs only a deployment |
| FR-02 AI message check | Locally functional (stand-in upstream) | The real Worker's whole AI path, with only `api.anthropic.com` replaced by the loopback stand-in: `ai_check_live_worker_test` 7/7 (both languages, fallback, unknown, schema, provider error, progress). Never run against Anthropic: needs a key and billing (owner) |
| FR-27 "What the checks found" | Locally functional | Both sections done on device through the real Worker; AI section "not configured" against the keyless Worker |
| Server limits, cost ceiling, kill switch | Locally functional | 988 node tests + 122 workerd tests. Kill switch was documented but **not implemented**; now implemented (R3) |
| FR-28 community reports | Development-only | `COMMUNITY_REPORTS_DEV`, ignored in release. Gate G-008-R |
| FR-30 reference numbers | Development-only | `OFFICIAL_REFERENCES_DEV`, ignored in release. Gates G-009-R, G-009-V |
| AI stand-in (`server/staging/ai-stub`) | Development-only | Loopback only, placeholder key, never in the production entry (R3) |
| Real AI answers | Externally blocked | Anthropic key and a spend ceiling: owner |
| Deployment of `phishguard-proxy` | Externally blocked | Cloudflare account and owner approval |
| Distribution of a signed beta | Externally blocked | Upload key, applicationId, channel: owner |
| Physical-phone pass | Externally blocked | Needs the owner's phone; everything is prepared (R5) |
| FR-25 threat-list check | Externally blocked | Licensing gates G2b, G3b, G7 to G9; not in any user surface |
| FR-26 Israeli scam patterns | Externally blocked | No admitted rule; G-006-2 to G-006-5; engine unwired |
| S04 History, FR-13 to FR-15 | Not implemented | MVP "Must" (Principle VIII): encrypted local DB, keystore key, 30-day retention. Needs no outside permission; it is the largest remaining MVP item |
| S06 privacy settings, FR-17 | Not implemented | Depends on S04 (disable history, delete all) |
| FR-03, FR-05 screenshot and OCR | Not implemented | MVP "Must"; needs an OCR provider decision (cost) and its own consent gate |
| FR-16 shared summary | Not implemented | MVP "Must" |
| FR-18 to FR-22 | Not implemented, by rule | Post-MVP; must not be exposed (Principle VIII) |

## R3. AI integration review

**Request path** (`server/src/router.ts`): install token (32 to 128 chars) →
zod validation (text ≤ 5,000 UTF-16 units, locale, semver client version) →
**kill switch** → key present → install limiter (10 per 10 min) → IP limiter
(`IP_LIMIT_PER_HOUR`, fallback 60) → cost reservation (worst case 6 ¢ per request,
derived from the caps) → Claude → zod validation of the tool output → stamping
(`modelVersion`, `policyVersion` 1.1.0) → reconcile actual cost in `waitUntil`,
which may raise a spending alert (R11).

**Models and request settings** (`providers/claude.ts`, `providers/budget.ts`):

| | Primary | Fallback (after a refusal) |
|---|---|---|
| Model | `claude-haiku-5-5` | `claude-sonnet-5-5` |
| Tool choice | forced (`emit_risk_report`) | `auto`, `disable_parallel_tool_use` (**fixed**: Sonnet 5.5 answers a forced choice with HTTP 400, so every refusal had become UPSTREAM_ERROR) |
| Thinking | adaptive | adaptive, `effort: low`, so thinking cannot spend the 2,048-token cap before the tool call |
| Timeout | 20 s | 25 s |
| Sampling parameters, prefill, thinking budget | none (rejected by these models) | none |

The message goes in a `<suspicious_message>` block with a system prompt that
treats it as data. Output that fails the schema becomes 502 SCHEMA_INVALID; the
app shows no level. Two refusals become `unknown`, never a guessed level.

**Privacy controls.** The client sends only the text the user confirmed, once per
consent. The server logs `requestId`, `duration_ms` and `status` only
(`middleware/logging.ts`); alerts log ids and codes only. No storage after the
response. The stand-in logs model, status and duration only (tested).

**Budget protections.** Per-request worst case reserved before the call; daily
ceiling `DAILY_CEILING_CENTS` (fallback 500 = $5.00); reservations expire in 60 s;
the kill switch stops all AI spend without a redeploy.

**Gaps found and their state**

| Gap | State |
|---|---|
| Fallback could never succeed (forced tool choice on Sonnet 5.5) | Fixed, tested (`request_settings.test.ts`), device-tested through the stand-in |
| `DISABLED` documented but never read | Fixed (`kill_switch.test.ts`) |
| `ALERT_WEBHOOK_URL` declared, never read; hourly cron commented out in `wrangler.toml` | **Fixed** (R11): spend alerts, off by default, raised by the cost-ceiling object itself; no cron needed |
| The report tool was sent with an empty schema; the prompt names only two of the five fields, and the route validates strictly | **Fixed** (`58792f5`): the tool carries the JSON Schema derived from `ModelAssessmentSchema`; token allowance 3,200, reservation still 6 ¢ |
| The request shape was never accepted by the real API | **Open, owner.** One real request (quickstart step R) confirms the model ids, `anthropic-version` 2026-10-21, tool choice per model and thinking within `max_tokens` |
| Effort on the primary is the API default | Open, tuning. Measure latency and cost on real traffic before changing |
| The model always answers in Hebrew (`localeHint` unused) | **Fixed** (R10, owner's request): the answer follows the app language, policy 1.1.0 |

**What the owner must configure** (the full list is in `docs/FEATURE_010_BETA_CHECKLIST.md`):

1. `npx wrangler secret put ANTHROPIC_API_KEY`, only on the deployed beta Worker.
   Never in a file, never in the app.
2. `DAILY_CEILING_CENTS` (e.g. `300` = $3.00 a day), `IP_LIMIT_PER_HOUR` (60),
   and leave `DISABLED` unset (`true` switches AI off).
3. A spend limit in the Anthropic Console as a second, independent ceiling.
   Optionally `SPEND_ALERT_PERCENTS` (for example `50,80`) and, with
   `npx wrangler secret put`, an `ALERT_WEBHOOK_URL` (R11).
4. Deploy (`npx wrangler deploy`) and note the `https://…workers.dev` URL.
5. Build the beta with `--dart-define=API_BASE_URL=<that https URL>`.

## R4. Bidi, accessibility, loading and errors

Checked on device in both languages (screenshots in §R7):

- Hebrew screens lay out RTL with Latin domains and URLs isolated LTR, without
  reordering (`delivery-fee.example`, `israelpost.delivery-fee.example/pay`).
- English screens lay out LTR; the language button reads "שפה · Language" in both.
- **Fixed:** on the English report, the model's Hebrew sentences were laid out
  left to right (left-aligned, full stop on the wrong side). The model's words
  now take their own direction, like message text (FR-29-05); in the summary they
  are isolated after the interface label. Test:
  `test/widget/report_content_direction_test.dart`.
- **Open, owner:** the system prompt tells the model to "Write all user-facing
  strings in Hebrew" whatever the interface language (`localeHint` is validated
  but not used), so English-interface users get the AI's reasons in Hebrew. The
  T111 language-scope caveat is also matched against the interface's wording, so in
  English it stays in the limitations list instead of under the badge. Answering
  in the interface language is a prompt change (policy 1.1.0) that only real
  requests can evaluate.
- Loading: the progress view appears and can be cancelled; a slow answer (4 s)
  then shows the report.
- Errors: each failure has its own text, "no level", and keeps the text for
  retry. **Fixed:** the failure screens said "not completed" twice (app bar and
  heading); the app bar now names the screen.
- Home: **fixed** the English title, which repeated the button's words, and
  removed the always-zero "Saved reports" box that advertised a missing feature.
- Accessibility: existing semantics tests pass. A TalkBack pass and 200 % text on a
  physical phone remain (owner, with the phone).

## R5. Physical-phone testing

- Build: **profile** (AOT like release; debuggable and debug-signed, so it cannot
  be published), `API_BASE_URL=http://127.0.0.1:8787`.
- Connection: the Worker binds 127.0.0.1 only; `adb reverse tcp:8787 tcp:8787`
  makes the phone's own 127.0.0.1:8787 a tunnel over the USB adb connection. Nothing
  listens on the computer's network interfaces, and no firewall rule is needed.
- Plain HTTP is allowed only in debug and profile, only to 127.0.0.1, localhost and
  10.0.2.2, both by Android's network config and by the app itself (R6).
- `tool/device_test/phone_test.ps1` checks the Worker is up, sets the tunnel,
  installs and opens the app. It was run against the emulator; the same commands
  serve a USB phone.

## R6. Release security review

| Area | Finding |
|---|---|
| **Cleartext** | **Fixed, important.** A release APK given an `http://` URL sent the message in plain text on the emulator: Dart's HTTP client does not consult Android's network security config. `Env.isAllowedBaseUrl` now refuses anything but `https://` in release; re-tested on device: "not configured", 0 requests reached the server |
| Permissions | App manifest: INTERNET only (it was **missing** from release, so a release build could not reach the server at all: fixed). Merged release manifest adds ACCESS_NETWORK_STATE (connectivity_plus, normal) and the app-private `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` (androidx, signature). No dangerous permission |
| Backup | `allowBackup="false"`, `fullBackupContent="false"`, extraction rules exclude every domain from cloud backup and device transfer (verified in the release APK's manifest) |
| Secrets | No key in the app or repository (scan of tracked files: the only match is a test canary string). `server/.dev.vars` is untracked; its key is empty; it was never printed. The stand-in uses a public placeholder |
| Logging | App: one `developer.log` with no message text. Server: ids, durations, status codes only |
| Release contents | Release APK built **with** both development flags: 0 FR-28/FR-30 strings, 0 stand-in strings, 0 `sk-ant-`; Hebrew positive controls found, so the search works |
| Signing and id | Release is signed with the **debug key**, and `applicationId` is `com.example.phishguard`. Both must change before any distribution (owner: upload key) |
| App dependencies | `flutter pub outdated`: no advisories; go_router 18.1.4 → 18.2.0 available (minor) |
| Server dependencies | `npm audit --omit=dev`: **0** vulnerabilities in what the Worker ships. Dev tooling (wrangler, miniflare, vitest-pool-workers and their sharp, undici, ws, zod copies): 7 high, local-only; fix is a breaking upgrade of `@cloudflare/vitest-pool-workers` to 0.12.21. Recommended before deploying, as its own change |
| CORS | No CORS headers: browsers cannot read responses cross-origin. Correct for a mobile-only client |
| Server exposure | Production `wrangler.toml` has no routes; a deploy publishes on `workers.dev` only |

## R7. Test record (this branch)

| Suite | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 1,152 passed (full run in `tasks.md` T1027) |
| Server `npm test` (node) | 988 passed, 0 failed, 3 todo |
| Server `npm run test:workers` (workerd) | 122 passed |
| Server `npm run typecheck` | clean (covers `src/` only) |
| `ai_check_live_worker_test` (stand-in Worker, emulator) | 7/7 |
| `link_check_live_worker_test` + `evidence_summary_live_worker_test` (production entry, no key) | 5/5 |
| Other device journeys (community, evidence, hostname vectors, language, link, paste-to-report, references, scam-intel harness) | 45/45 after one test fix: the redaction journey tapped "confirm" with the keyboard still open and failed 3 or 4 of its cases, **equally on the pre-010 commit** `b782fae`; it now closes the keyboard first (19/19, twice) |
| Profile APK, driven by hand-equivalent taps (no test harness) | share → consent → report → summary → link run, and a failure screen |
| Release APK (plain-HTTP URL, both dev flags) | content scan 0 violations; request refused before sending |

**Rerun after the final pre-beta changes (Phase 8):**

| Suite | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 1,157 passed |
| Server `npm test` (node) | 1,020 passed, 0 failed, 3 todo |
| Server `npm run test:workers` (workerd) | 122 passed |
| Server `npm run typecheck` · `npm audit` | clean · 0 vulnerabilities |
| `ai_check_live_worker_test` (stand-in Worker, emulator) | 9/9, both cross-language cases included; 9/9 again after the tool-schema fix |
| `link_check_live_worker_test` + `evidence_summary_live_worker_test` (production entry, no key) | 5/5; the AI route answers 503 NOT_CONFIGURED |
| Other device journeys (same 8 files) | 45/45 |
| Profile APK via `phone_test.ps1`, driven by hand | installed and opened; English app with a Hebrew message gives an English answer, and the reverse |
| Release APK (both dev flags) | 0 stand-in or secret strings (English label included), 0 FR-28/FR-30 strings |
| Spend alerts in local workerd (stand-in Worker, loopback webhook) | 5 %, 10 % and ceiling alerts each once; 4th check refused |

Screenshots: `%LOCALAPPDATA%\phishguard-screenshots\010-beta-readiness\`
(`live-ai\`, `device-test-apk\`, `release-cleartext-probe\`, `answer-language\`),
with `SHA256SUMS.txt`.

## R8. Minimum useful beta

**In:** FR-02 AI check, FR-24 link check, FR-27 summary, FR-23 share into the app,
FR-29 language. Every one is built and tested. None needs an organisation's
permission.

**Out:** FR-25, FR-26, FR-28, FR-30 (their gates stay closed), and the stand-in.

**Needs only the owner:** a key with a ceiling, one deployment, a signing key, a
tester list and channel, a privacy notice, one real request, and one phone pass.

**Not in the beta, but MVP Musts:** S04 History with S06 settings, OCR and the
shared summary. They are the next engineering work and need no outside permission.
FR-16 is clarified in R12; the OCR plan, on the device with no provider, is in R13.

## R9. Development tooling upgrade (T1028)

`npm audit` reported 7 high advisories, all in local development tooling
(`wrangler`, `miniflare`, `@cloudflare/vitest-pool-workers` and what they pull in),
none in the Worker's runtime dependencies. Its suggested fix was a forced **downgrade**
of `@cloudflare/vitest-pool-workers` from 0.23.0 to 0.12.21. That was rejected.

What was done instead (`d935301`):

- `wrangler` 4.165.0 → 4.171.1, the latest 4.x. Its own `miniflare` already ships the
  patched `ws`, `sharp` and `undici`.
- `@cloudflare/vitest-pool-workers` 0.23.0 is the newest release, and pins its own
  older `wrangler` and `miniflare`. Every flagged path ended in four leaf packages, so
  `package.json` overrides exactly those: `sharp ^0.35.5`, `undici ^7.30.1`,
  `ws ^8.23.0` (each the advisory's first fixed release or later, within the same
  major) and `zod` pinned to the root's `^4.6.7`.

Verified: `npm audit` 0 vulnerabilities; `npm ls` no invalid or unmet dependency;
node tests, workerd tests and the type check pass; `wrangler deploy --dry-run`
bundles without uploading.

## R10. The answer follows the app's language (T1041)

The owner asked for the AI to answer in the language the user chose for the app,
whatever the language of the suspicious message. Before, the app always sent the
default `localeHint` (`he`) and the prompt said "Write all user-facing strings in
Hebrew".

- **App** (`analysis_service.dart`): the request carries the selected app language
  code (`he` or `en`) as `localeHint`. Only the two-letter code is sent.
- **Worker** (`content/response_language.ts`, `providers/claude.ts`): `localeHint`
  decides the answer language. English for `en`; Hebrew for anything else, the default.
  The system prompt states the language "whatever language the message itself is
  written in", for both attempts (primary and fallback). The Worker's own sentences
  follow it too: the "could not be evaluated" answer after refusals, and the
  language-scope limitation. The English limitation is byte-identical to the app's
  string, tested against both ARB files. Policy version **1.1.0**, which also covers
  the report tool's real schema (R3). The cost bound covers the longer of the two
  prompts (983 bytes).
- **Stand-in:** answers in the language the prompt asks for, labelled "Local stand-in
  answer" in English. A literal backspace byte in its language check first made it
  answer only in Hebrew. It was caught on the emulator and fixed, with a test that
  starts the stand-in (`6ea1c5f`).
- **Not yet confirmed with the real model:** that Haiku 5.5 follows the instruction
  for every message. The first real request (quickstart R) checks it.

## R11. Spending alerts (T1042)

The ceiling was a hard stop with no warning. Spend alerts are now built, **off by
default** (`c5a2f7b`):

| Setting | Meaning |
|---|---|
| `SPEND_ALERT_PERCENTS` | Unset or empty: no alert. Otherwise whole percentages of `DAILY_CEILING_CENTS`, at most 5, for example `50,80` |
| `ALERT_WEBHOOK_URL` | Optional secret. `https://` only (`http://` only to loopback, for tests); never logged |

- `spend_threshold`: settled spend passed a threshold. Once per threshold per UTC day.
  If one request passes several thresholds, one alert is sent, for the highest.
- `ceiling_reached`: the ceiling refused a check. Once a day, only when alerts are on.
- The content is only `kind`, `day`, `percent`, `spentCents` and `ceilingCents`.
  There is no message, request id, install token or IP address. The webhook body is
  that alert plus one English sentence (Slack-compatible). It goes out after the
  state is stored, off the request's path, with a 3-second limit, and never throws: an
  alert can be lost, but it is never sent twice by the same object and never delays a
  check.
- **Unchanged:** the ceiling and the kill switch. Alerts read the state after a
  decision and never feed back into one. A randomised 300-request run gives the same
  decisions and spend with alerts on and off.
- Verified in local workerd through the stand-in Worker, with a 7-cent ceiling,
  thresholds 5 and 10, and a loopback receiver. The 5 %, 10 % and `ceiling_reached`
  alerts each arrived once. The 4th check was refused (429). No Worker log line held
  the webhook address.

## R12. The shared summary (FR-16) and the evidence summary (FR-27)

**FR-16** (PRD §8, US-05 "sharing a reduced warning"). Create a preview of a summary
to share, containing no source content, identifying details or clickable addresses.
Open the system share sheet only when the user approves it. US-05 acceptance:

1. From a report, "Share" shows a preview of **the risk level and the advice only**,
   with the statement that it is an assessment.
2. Cancel: no share sheet opens. Confirm: the system share sheet opens, with no
   recipient chosen automatically.
3. If the input held a phone number and a link, the summary contains neither.
   Cancelling the share leaves the report unchanged.

Its purpose is to let the user warn someone else **without passing on their own
message**.

**FR-27** (Feature 007, Amendment 005) is a different thing:

| | FR-27 evidence summary (built) | FR-16 shared summary (not built) |
|---|---|---|
| Direction | A screen inside the app | Leaves the app through the system share sheet |
| Reader | The user | Someone the user chooses |
| Content | Every check, with its status, evidence, provenance and limitations; link findings show real hostnames | Risk level and advice only, plus the disclaimer; no source text, identifying details or clickable addresses (a hostname counts, since messaging apps turn it into a link) |
| Network | Offers checks that were not run, each with its own consent to the server | Sends nothing to the server; the user picks the recipient |
| Storage | None | None |

**How to build FR-16 without duplication** (a later feature, not done here):

- One "share a warning" action on the report (S03), with a preview screen. If the
  owner wants it, the same action can also be offered from the FR-27 screen. Either
  way there is **one** summary builder, not one per screen.
- Build the text from data the app already holds: the risk-level label, the advice,
  the "assessment only" disclaimer and the app name, in the app's language. Do not use
  the model's free text. Its reasons and actions can quote the message (names,
  numbers, sites), and FR-16 forbids that. Instead, map the report's reason
  **categories** to fixed advice sentences from the ARB files. Never include
  hostnames, links, phone numbers or reference numbers.
- Opening the system share sheet needs a plugin (`share_plus`, BSD-3-Clause) or a
  small platform channel. No new permission.
- Tests: no source text or digit runs in the preview; no URL-like or hostname-like
  token; cancel opens nothing; the report is unchanged afterwards.

No amendment is needed: FR-16 is already a PRD "Must". It needs its own specification.

## R13. Next capability: on-device OCR

The plan is in `docs/PLAN_ON_DEVICE_OCR.md`: Tesseract 5 with Hebrew and English data
(Apache-2.0), on the device. ML Kit is out because it has no Hebrew; cloud OCR is out
because it sends the screenshot away. The plan also covers the privacy design, the
phases and the owner decisions.
