# PhishGuard AI Constitution

<!--
Sync Impact Report — v2.0.0 → v2.1.0 (MINOR)
Date: 2026-11-23
Motivation: PRD Amendment 001 (docs/PRD_AMENDMENT_001_shared_text_intake.md) adds
FR-23, inbound shared-text intake, as the approved Phase 1 of the "Instant SMS
protection" pillar. Google Play's SMS policy makes permissioned automatic
detection unavailable to this app (see specs/002-shared-text-intake/spec.md
§Background), so Phase 1 is user-initiated intake only.

Principles changed:
 - II (Privacy First) — EXPANDED, not relaxed. Receiving text the user explicitly
   shared from another app is named as a qualifying "explicit user action". The
   prohibition on background reading of SMS / notifications / clipboard is
   restated and tightened with the three permissions that may never be requested.
 - VIII (MVP Scope Discipline) — envelope extended with FR-23; the post-MVP
   exclusion list is unchanged.

Templates/artefacts requiring no change: plan, tasks and spec templates;
specs/001-text-paste-analysis/* (unaffected — no behaviour of US1/US2/US3 changes).
Added artefacts: docs/PRD_AMENDMENT_001_shared_text_intake.md,
specs/002-shared-text-intake/{spec,plan,tasks}.md.

Deferred: nothing. No principle was removed, inverted, or weakened, so this is
MINOR rather than MAJOR.
-->

## Core Principles

### I. PRD Compliance & Traceability
Every implemented feature, screen, API contract, data model, and test MUST trace back to a
specific identifier in `docs/PhishGuard_AI_PRD.pdf`: a functional requirement (FR-01…FR-22),
non-functional requirement (NFR-01…NFR-15), user story (US-01…US-08), screen (S01…S06),
data entity (§11), or KPI (KPI-1…KPI-6). Specs, plans, and tasks produced by Spec Kit
MUST cite these identifiers. Work that cannot be mapped to the PRD is out of scope and MUST
be rejected or deferred via a PRD amendment first.
**Rationale:** The PRD is the single authoritative source for the MVP. Traceability prevents
scope drift, enables KPI-based acceptance (PRD §6), and keeps the project aligned with the
course deliverable (PRD §15).

### II. Privacy First — User-Initiated, Explicit Consent
Every scan MUST be initiated by an explicit user action. The app MUST NOT read SMS,
WhatsApp, email, contacts, location, or the clipboard in the background. It MUST NOT
request `RECEIVE_SMS`, `READ_SMS`, notification-listener access
(`BIND_NOTIFICATION_LISTENER_SERVICE`), or an accessibility service, and MUST NOT claim
in any surface that it provides automatic SMS protection (FR-23).
Receiving text the user deliberately shared into the app from another app — the system
share sheet (`ACTION_SEND`) or the text-selection action (`ACTION_PROCESS_TEXT`) — DOES
qualify as an explicit user action: the user chose the text and chose this app, the app
holds no standing access to any message store, and nothing arrives unasked. Such text
MUST land in the editable input field, never in a transmission; it is subject to the same
single consent gate as pasted text, and a consent decision made for one text MUST NEVER
authorize a different text. Before any image
or text leaves the device the user MUST see exactly what will be sent and to which service,
and MUST actively confirm (consent is never pre-ticked, cached across sessions, or implied
by a previous confirmation). Cancelling MUST return to editable input without transmission.
OCR upload and analysis upload are two separate consent gates (FR-04). Settings MUST let
the user disable history saving and delete all local reports (FR-17, S06).
**Rationale:** The PRD positions the product as "proactive checking the user controls"
(§2, §4). Any silent transmission or background reading breaks the trust contract that
differentiates PhishGuard AI from a passive scanner, and violates FR-04, FR-17, NFR-05,
and the §4 permissions table.

### III. Security — No Embedded Keys, Validated AI Output, Untrusted Input
AI provider API keys (OCR, LLM) MUST NEVER appear in the Flutter app bundle, repository,
build artifacts, source control, or client-side logs — they live only in the project's
HTTPS proxy server (NFR-04). All client traffic MUST use HTTPS; plaintext requests MUST be
refused. AI responses MUST be validated against a fixed JSON schema (`riskLevel` ∈
{low, medium, high, unknown} plus declared fields in §11); any response that fails schema,
contains HTML, or uses an unknown category MUST be rejected without producing a report
(NFR-12). The suspicious message content is untrusted data: embedded instructions
("ignore previous rules", role-play, tool-use requests) MUST NOT be treated as system
instructions, and the analysis model MUST NOT be given browsing or action tools.
Links from suspicious content MUST NEVER be clickable in any screen, including saved
reports and share previews (NFR-13, FR-07).
**Rationale:** The app analyses adversarial input by design. The PRD's privacy, safety
and KPI commitments collapse if a key leaks, if the model is instructable by the attacker,
or if a malformed response is rendered as a valid verdict.

### IV. Trustworthy Analysis — Categorical Risk, No False Certainty
Risk MUST be expressed using exactly the four categories `low`, `medium`, `high`,
`unknown`, shown to the user in Hebrew with both a word and an icon — never colour alone
(NFR-08). The UI, API, logs, chat (post-MVP), and shared summaries MUST NOT display a
numeric probability, confidence percentage, or any wording that guarantees content is safe
("100% safe", "95% phishing", "confirmed legitimate"). Every report MUST include at least
one reason and one recommended action (FR-08), the limits of the evaluation (FR-09), and
an independent-verification suggestion even at `low` (PRD §2 "Result Definition"). Service
failures MUST be shown as failures, never silently downgraded to `low` (FR-12, flow §9).
**Rationale:** The proposal's illustrative "95% phishing" was explicitly rejected by the
PRD because the model is not calibrated. Over-confident output causes exactly the harm the
product exists to prevent.

### V. Hebrew-First Design & Accessibility
The Android UI MUST be built Hebrew-first, right-to-left, with correct bidi handling for
mixed Hebrew/English/URL text so character order in hostnames is never visually reordered
(NFR-14). All user-facing strings MUST be externalised for localisation (Hebrew primary,
English secondary for the analysis of English messages). Accessibility MUST meet NFR-08
and NFR-09: contrast ≥ 4.5:1 for body text, tap targets ≥ 48×48 logical px, 200 % font
scaling without hiding controls, every interactive element labelled for TalkBack,
risk level conveyed by word + icon, not colour alone. Input analysis MUST accept Hebrew,
English, and mixed text; other languages MUST surface a clear limitation notice.
**Rationale:** Target audience is Hebrew speakers with limited technical background
(PRD §4). Poor RTL or accessibility handling makes the product unusable for exactly the
users it was built for.

### VI. Data Minimization & Local-Only Retention
The device MUST NOT persist the original image or the full source message in storage or
logs (NFR-06, NFR-07). The `ScanRecord` entity (§11) MUST store only `riskLevel`,
`summary`, `recommendedActions`, `limitations`, `modelVersion`, `policyVersion`, and
timestamps; `Finding` entities MUST mask identifying evidence before save. The local
reports DB MUST be encrypted, its key stored in the platform secure keystore, and the DB
MUST be excluded from system cloud backup. Retention MUST be 30 days or until explicit
user deletion, whichever is sooner, enforced on every app open and on every new report
insertion. A deletion MUST remove the record, its findings, and its summary row within
2 seconds and MUST NOT be recoverable through reopening the app (NFR-07). There is no
cloud sync, no account, and no cross-device history in the MVP.
**Rationale:** Local-only, short-lived, encrypted storage is what lets the app ask users
for sensitive content in the first place without becoming a liability if the device is
lost or examined.

### VII. Engineering Quality — Modular, Tested, Robust
Flutter code MUST be organised into clearly separated layers (presentation / state /
domain / data / platform-services) with dependencies pointing inward. Automated tests
are required where they protect behaviour, in proportion to risk:
- **Unit tests MUST exist** for pure logic that an error in would silently mis-score or
  mis-handle data — at minimum: risk category mapping, AI-response schema validation,
  redaction/masking helpers, bidi/URL formatting helpers, and retention/expiry logic.
- **Widget tests SHOULD exist** for each MVP screen (S01, S02, S03, S04, S06) where a
  state transition carries user-visible consequences (consent dialogs, risk rendering,
  cancellation, deletion confirmation). Trivial purely-cosmetic widgets do not require
  dedicated widget tests.
- **Integration tests MUST exist** for the important end-to-end user flows — at minimum
  the `S02 → S03 → S04` scan-to-report-to-history path and the privacy flows in S06
  (consent refusal, history deletion). Internal refactors and small slices that do not
  change an end-to-end flow do not each require their own integration test.
The project MUST pass `flutter analyze` with zero warnings and `flutter test` green
before any merge. Error handling MUST be explicit: network/timeout/schema failures
surface as `FR-12` "not completed" states with retry, never as a fabricated risk level.
The AI test corpus (100 messages per KPI-2 / KPI-3) MUST live in-repo under
`test/corpus/` and be re-runnable.
**Rationale:** The MVP acceptance in PRD §6 is measured; without automated tests and
disciplined layering a single-developer project cannot defend the KPIs between
iterations. Scoping tests by risk — not by slice — keeps the obligation sustainable
for a solo developer while still protecting the behaviours that actually matter.

### VIII. MVP Scope Discipline
The MVP MUST implement screens S01 (Home), S02 (Input & Scan), S03 (Report),
S04 (History), and S06 (Settings & Privacy), plus FR-01 through FR-17, FR-23
(inbound shared-text intake, per PRD Amendment 001), and NFR-01 through
NFR-15. The AI consultation chat (S05, FR-19), QR camera scanning (FR-18), history
free-text search (FR-20), statistics (FR-21), and fraud-alert feed (FR-22) are
post-MVP ("Should" / "Could" in PRD §7) and MUST NOT be implemented, shipped, or exposed
as inactive buttons in the MVP. iOS and Web are out of scope for the MVP (PRD §12).
Any request to add work outside this envelope requires an amendment to this constitution
and a PRD revision before Spec Kit specs for it may be created.
**Rationale:** The single-developer timeline (PRD §14, §15) only permits the Must slice
to reach KPI quality. Visible-but-dead features mislead evaluators during the demo.

### IX. Incremental, Verified Development
Work MUST proceed as small, independently verifiable slices, each ending at a demoable
state and tied to a Spec Kit `tasks.md` entry. "Done" MUST mean: code written, tests
added and passing, `flutter analyze` clean, the change exercised against the real screen
flow (or a documented reason it cannot be), and traceable to an FR/NFR/US ID. Claims
that a feature works MUST be backed by evidence (test output, screen capture, or KPI
measurement) — not by inspection of the code alone. A merge that regresses any previously
green MVP flow MUST be reverted before new work begins.
**Rationale:** The PRD's KPIs are only meaningful if each increment preserves them;
untested "it compiles" claims are the single biggest risk for a solo project on a
fixed deadline.

## Platform, Data & Service Constraints

- **Target platform.** Android only for the MVP, minimum API level matching PRD §12
  (Android 10+, concrete baseline device recorded in the plan). iOS, Web, desktop
  Flutter are disallowed targets in MVP builds.
- **Language & framework.** Flutter (Dart) as mandated by the course brief and
  PRD §12. SDK versions pinned in `pubspec.yaml`.
- **Network boundary.** The Flutter app talks ONLY to the project-owned HTTPS proxy
  server. Direct calls from the client to any third-party OCR/LLM/analytics/fraud-feed
  endpoint are forbidden.
- **API surface (per PRD §11).** `POST /v1/ocr`, `POST /v1/analyze`, plus
  `POST /v1/chat` (post-MVP). Each request carries a `requestId` for idempotency and
  cancellation. Server-side request timeout 30 s; no silent client retries.
- **AI output schema.** Server MUST validate and return only
  `{ riskLevel, findings[], summary, actions, limitations, modelVersion, policyVersion }`.
  Any other shape is a failure, not a report.
- **Storage.** Encrypted SQLite (or equivalent), app-private, excluded from backup,
  30-day retention, no source content persisted.
- **Secrets.** Provider API keys live only in the server's secrets manager. Dev keys
  MUST NOT be committed; `.env` and equivalents MUST be gitignored. No hard-coded
  endpoints that bypass the proxy.
- **Rate limiting.** Server enforces ≤ 10 analyses per 10 minutes per install token
  and a daily global ceiling per the project budget (NFR-15). The install token is
  non-identifying and is not used for cross-device tracking.
- **Logging.** Logs MUST contain only `requestId`, duration, and error code — never
  content, full URLs, or secrets (NFR-07).
- **Third-party packages.** Added only when they map to a concrete FR/NFR, pinned to
  an explicit version, reviewed for licence compatibility, and preferred over custom
  code only when they reduce surface area.

## Development Workflow & Quality Gates

- **Spec-driven flow.** All feature work follows:
  `/speckit-constitution` (this doc) → `/speckit-specify` → `/speckit-clarify`
  (when ambiguous) → `/speckit-plan` → `/speckit-tasks` → `/speckit-analyze`
  → `/speckit-implement`. Skipping steps requires an explicit note in the task log.
- **One spec per MVP slice.** Each spec maps to a coherent set of FR/US IDs
  (e.g. 001-text-paste-analysis = US-01, FR-02/04/06/07/08/09). The spec header
  MUST list the IDs it covers.
- **Branching.** Substantial Spec Kit features (anything that produces its own
  `spec.md` + `plan.md` + `tasks.md`, or any change that touches more than one layer
  of the app, adds a dependency, or alters a user-visible flow) MUST land on a
  feature branch named `NNN-short-slug` matching the spec directory. Minor changes
  — typo fixes, doc tweaks, config-only edits, isolated bug fixes under ~20 lines,
  dependency version bumps — MAY land directly on the working branch. "When in
  doubt, branch" is the tie-breaker. Every merge, branched or not, is self-reviewed
  against this constitution.
- **Pre-merge gates (all MUST pass, for every change):**
  1. `flutter analyze` → zero errors, zero warnings.
  2. `flutter test` → all green, including any tests the change added or should
     have added per Principle VII.
  3. Privacy review: no new network call, permission, or persisted field has been
     added without an explicit consent/retention entry (in the spec for branched
     work; in the commit message or a doc note for direct minor changes).
  4. No clickable link rendered from untrusted content anywhere in the diff.
- **Spec Kit traceability gate (feature-branch work only):** every new or changed
  file maps to a task in `tasks.md`. Minor changes landing outside a feature branch
  are exempt from this specific gate because they have no Spec Kit artefacts to
  trace to; they remain subject to all four gates above.
- **MVP release gates (per PRD §6, §15 stage ה):**
  - KPI-1 ≥ 4/5 users understand risk + next action within 60 s.
  - KPI-2 ≥ 45/50 phishing samples flagged medium or high.
  - KPI-3 ≤ 5/50 legitimate samples flagged medium or high.
  - KPI-4 ≥ 90/100 samples produce a determinate level.
  - KPI-5 p95 analysis time ≤ 15 s.
  - KPI-6 zero sends without consent across 10 refusal scenarios + irreversible
    deletion across 10 deletion scenarios.
  - All `Must` FRs implemented; no open defect that permits data transmission
    without consent or renders a clickable link from untrusted content.
- **Tooling discipline.** Formatting via `dart format`; lints enforced from
  `analysis_options.yaml` with `flutter_lints` as a floor. Generated code (if any)
  MUST be checked in only when the generator is also pinned.

## Governance

This constitution supersedes any contradictory ad-hoc practice, external habit, or
convenience shortcut encountered during development. If the PRD and this constitution
disagree, the PRD governs for product requirements and this constitution governs for
how the product is built; a true conflict triggers an amendment of whichever document
is wrong.

**Amendment procedure.** Any change requires: (a) a written rationale citing the PRD
section or external constraint motivating the change; (b) an updated Sync Impact
Report at the top of this file; (c) a version bump per the policy below; (d) an
update to any spec, plan, or task artefact invalidated by the change.

**Versioning policy.**
- **MAJOR** — a principle is removed, inverted, or materially redefined; a governance
  rule is relaxed in a way that permits previously-forbidden work.
- **MINOR** — a new principle or section is added, or an existing principle is
  expanded with new obligations.
- **PATCH** — wording clarifications, typo fixes, reformatting, non-semantic edits.

**Compliance reviews.** Every `/speckit-plan` MUST include a "Constitution Check"
section that lists which principles the plan touches and how it complies. Every
`/speckit-analyze` MUST flag any task that would violate a principle. The MVP release
gate above is itself a compliance checkpoint.

**Scope of authority.** This constitution governs the Flutter client and the project's
proxy server for the MVP. Course-administration, grading, and infrastructure outside
the code repository are not in scope.

**Version**: 2.1.0 | **Ratified**: 2026-11-19 | **Last Amended**: 2026-11-23
