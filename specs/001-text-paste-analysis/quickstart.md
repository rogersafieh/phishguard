# Quickstart — 001-text-paste-analysis

Run and validate the slice end-to-end. This is a checklist for a developer (or the
project owner) to confirm the slice behaves as specified before signing off on the
MVP release gate.

**Not an implementation guide.** Code lives in `lib/` (client) and `server/` (proxy);
step-by-step tasks come from `/speckit-tasks`. This file only tells you what to run,
what to watch for, and how to know it worked.

---

## Prerequisites

| Requirement | Version | Verify |
|---|---|---|
| Flutter SDK | stable, 3.24+ | `flutter --version` |
| Dart SDK | 3.5+ (bundled with Flutter) | `dart --version` |
| Android SDK | API 29+ emulator or physical device | `adb devices` |
| Node.js | 20.x LTS | `node --version` |
| Wrangler CLI | 3.x | `wrangler --version` |
| Anthropic API key | — | stored via `wrangler secret put ANTHROPIC_API_KEY` in `server/`; never in the app bundle |
| Baseline device for KPI-5 | Xiaomi Redmi Note 11 (or equivalent 4 GB / Android 13) | physical device on the lab bench |

Spec and plan artefacts to have open: [spec.md](./spec.md), [plan.md](./plan.md),
[data-model.md](./data-model.md), [contracts/](./contracts/).

---

## Phase A — Proxy up and healthy

1. In `server/`, install deps and run the Worker locally:
   ```bash
   cd server
   npm install
   wrangler dev
   ```
2. Confirm the Worker is listening on the port Wrangler prints (usually 8787).
3. Confirm `wrangler.toml` sets:
   - `compatibility_date = "2026-11-17"` (or later),
   - `compatibility_flags = ["nodejs_compat"]`,
   - Durable Object bindings for `InstallRateLimiter`, `IpRateLimiter`, and
     `CostCeiling` (with the required `[[migrations]]` block on first
     deploy).
4. Set `ANTHROPIC_API_KEY` in a local `.dev.vars` file (gitignored). Do **not**
   commit this file; `.gitignore` already covers `.env*`.
5. Validate the contract surface:
   - `POST http://127.0.0.1:8787/v1/analyze` with a minimal valid body returns
     a response that validates against
     [contracts/risk-report.schema.json](./contracts/risk-report.schema.json).
   - A body with text length 0 or 5001 returns `400 BAD_REQUEST`.
   - A body whose input prompt exceeds 8000 tokens returns `400 BAD_REQUEST`
     before any upstream call.
   - Missing `X-Install-Token` returns `401 UNAUTHORIZED`.
   - Firing 11 requests in rapid succession with the same install token:
     the 11th returns `429 RATE_LIMITED` with a `retryAfterMs` ≤ 600000.
   - Rapid-firing with rotating install tokens from the same IP: trips the
     `IpRateLimiter` after its configured limit, returns `429 RATE_LIMITED`.
   - Cancellation (local smoke test only — see Phase E for the real one):
     open `POST /v1/analyze` with `curl --max-time 1` so the client closes
     the connection mid-flight; `wrangler tail` should show the request
     ending with the upstream Anthropic call aborted, not running to
     completion.

**Expected outcome**: zero schema failures, zero 5xx. `wrangler tail` shows only
`requestId`, `duration_ms`, `code` per request. All limiter tests reject at the
expected thresholds.

---

## Phase B — Client builds and runs (baseline device)

1. From repo root, fetch deps and codegen:
   ```bash
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```
2. Point the app at the local Worker:
   ```bash
   flutter run \
     --dart-define=API_BASE_URL=http://10.0.2.2:8787 \
     -d <device-id>
   ```
   (Use your machine's LAN IP for a physical device; `10.0.2.2` only works on the
   Android emulator.)
3. The Home screen (S01) loads in Hebrew, right-to-left, with a single primary
   action.

**Expected outcome**: `flutter analyze` returns zero warnings; the app opens on
the Home screen in under 1.5 s.

---

## Phase C — Happy path (P1, US-01 + US-03)

1. On S01, tap the primary action. Land on S02 (input).
2. Paste a plausible Hebrew phishing SMS (use any sample from
   `test/corpus/text_corpus_v1/`, labelled `phishing`).
3. Review the consent step. Confirm you see:
   - the exact text that will be uploaded,
   - the Hebrew reminder not to share passwords / credit cards / OTPs,
   - the service the text will be sent to, in Hebrew.
4. Confirm upload. Watch the progress state appear within 300 ms (NFR-03).
5. Within the response-time budget, land on S03 (report).

**Expected outcome**: the report screen shows:

- a Hebrew risk word plus an icon (never colour alone),
- at least one Hebrew reason (optionally with a short redacted snippet),
- at least one recommended action in Hebrew,
- the limitations block,
- the analysis completion time,
- a "view the text I analysed" affordance that opens a modal with the exact
  pasted text,
- no clickable link anywhere,
- no numeric probability, no "guaranteed safe" phrasing.

Screenshot the default report view and confirm the pasted text does NOT appear
in the screenshot (SC-007 + Clarification #5).

---

## Phase D — Failure path (P2, FR-010)

1. Return to S01. Start a new scan with the same input.
2. Before confirming upload, enable airplane mode.
3. Confirm upload. Observe the Hebrew "no network" blocker (FR-015), not a
   failure screen — because the request was never sent.
4. Disable airplane mode. The user's input is preserved. Confirm again.
5. Immediately after confirm (while `pending`), toggle airplane mode on.
6. Observe the Hebrew "analysis not completed" state with "retry" and
   "edit input" actions. No risk level anywhere; no report is created.

**Expected outcome**: no risk level shown for a failed attempt; input preserved;
retry/edit affordances visible; `wrangler tail` shows a `CANCELLED` or
`UPSTREAM_TIMEOUT` entry depending on timing.

---

## Phase E — Honest cancellation (SC-009)

**Must be tested against the deployed Worker, not just local `wrangler dev`,
because TCP close propagation and Cloudflare routing differ between the two.**
Confirm `wrangler.toml` has `compatibility_date = "2026-11-17"` or later
before deploying — this is what makes `request.signal` propagation into the
Anthropic SDK's underlying `fetch` reliable.

1. Build the client pointing at the **deployed** Worker URL:
   ```bash
   flutter run \
     --dart-define=API_BASE_URL=https://<your-worker-subdomain>.workers.dev \
     -d <device-id>
   ```
2. Start a fresh analysis with a long Hebrew message (~1500 chars) to give
   you time to interact.
3. As soon as the progress indicator appears, tap "cancel".
4. Observe the Hebrew cancel confirmation. Verify it:
   - says the abort is best-effort;
   - does NOT claim the message was never processed;
   - does NOT claim the service received the cancel within any specific
     deadline;
   - does NOT claim the upstream call was guaranteed to stop.

**Pass/fail gates (SC-009)**:
- **10 of 10** cancel actions move the client out of the pending state
  immediately — the UI must not wait for any further server response.
- **0 of 10** cancelled attempts produce a report shown or stored on the
  client, including when a late response from the Worker arrives (test this
  by scripting a scenario where the upstream call has already completed
  before the client disconnect reaches the Worker — easiest to reproduce
  with a short input and a slow network tap).
- **0 of 10** show user-facing wording that violates the honesty clauses
  above.

**Observed but not pass/fail (report in release notes)**: via
`wrangler tail` on the deployed Worker, record how often the request shows
termination by client disconnect and how often the chained `AbortSignal`
fires on the upstream SDK call. These numbers characterise best-effort
behavior and inform ops expectations; they do NOT gate release, because TCP
close propagation and upstream-provider abort honouring are not under the
app's control.

---

## Phase F — Unknown verdict (Clarification #4)

1. Paste an input that is linguistically ambiguous or almost empty (e.g. a
   10-character fragment of English like `"Hello."`).
2. Confirm upload.
3. The report should show `unknown` with a Hebrew limitation explaining why.
4. Confirm there is **no** "retry analysis" button, only an
   "edit input and analyse again" button.
5. Tap it. Land back on S02 with the text preserved.

---

## Phase G — Unsupported language (Clarification #3, FR-016)

1. Paste a short Russian or Arabic message.
2. Confirm upload (no client-side gate).
3. The report shows a Hebrew limitation naming the language scope and the
   verdict is `unknown` or explicitly labelled best-effort.

---

## Phase H — Automated test gates

Run from repo root:

```bash
# Static analysis — must be zero warnings
flutter analyze

# Unit + widget tests — must all pass
flutter test

# Integration test on a connected device — must pass
flutter test integration_test/paste_to_report_flow_test.dart

# Server tests
cd server && npm test
```

---

## Phase I — KPI acceptance run (pre-release only)

Run on the baseline device, on a stable Wi-Fi connection, against the deployed
Worker (not local).

1. Script 30 analyses of ≤ 2000-character texts from the corpus. Record the
   p95 elapsed time from "confirm upload" tap to report render.
   - **Pass criterion** (SC-002): p95 ≤ 15 s.
2. Run the full 100-message corpus end-to-end. Record risk level per message.
   - **Pass criteria**:
     - SC-004: ≥ 90/100 analyses return a determinate level.
     - SC-005: ≥ 45/50 phishing samples → `medium` or `high`.
     - SC-006: ≤ 5/50 legitimate samples → `medium` or `high`.
3. Script 10 cancellation scenarios and 10 refusal scenarios.
   - **Pass criteria**:
     - SC-003: 0 uploads without explicit consent (verify via `wrangler tail`).
     - SC-009 (see Phase E): 10/10 cancel actions exit the client pending
       state immediately, 0/10 produce a shown or stored report even if a
       late response arrives, 0/10 show user-facing wording that claims a
       guaranteed stop, guaranteed non-processing, or a specific
       server-receipt deadline. Worker-log observations (termination by
       client disconnect, upstream `AbortSignal` firing) are reported but
       not pass/fail-gated.
4. Script 10 failure scenarios (airplane mode, forced 504, malformed Worker
   response).
   - **Pass criterion** (SC-008): 0 reports shown, 10 failure states shown.
5. Run the 5-user comprehension study per SC-001.
   - **Pass criterion**: ≥ 4/5 users restate risk + next action within 60 s.

If any of these fails, the slice does NOT ship. File a follow-up task and
re-run.

---

## Known deviations (recorded here, acknowledged, not blockers)

- Install token is held in plain app preferences in this slice (no encrypted
  storage yet). Moves to platform secure storage when the history slice lands.
- The on-demand "view the text I analysed" modal reads from in-session state;
  closing and reopening the app loses the text (by design — no persistence yet).
- Logs show no content, but client log files on the device are not themselves
  encrypted; logs are limited to `requestId`, `duration_ms`, `code` by
  construction so there is nothing sensitive to protect.
