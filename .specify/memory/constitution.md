# PhishGuard AI Constitution

<!--
Sync Impact Report — v2.7.0 → v2.8.0 (MINOR)
Date: 2026-12-23
Status: proposed by Fares Elias with PRD Amendment 009, for the project owner's
review in the pull requests for features 013 to 015.
Principles changed:
 - VIII (MVP Scope Discipline): adds FR-31 (scam quiz), FR-32 (help and emergency
   contacts) and FR-33 (scam types guide) as `Should` features inside the MVP
   envelope. All three are on-device only; FR-32 opens the dialler and stores one
   trusted contact on the phone.
No principle is removed, inverted or weakened. MINOR.
Artefacts: docs/PRD_AMENDMENT_009_learn_and_help.md; specs/013-scam-quiz,
specs/014-help-contacts, specs/015-scam-guide.
-->

<!--
Sync Impact Report — v2.6.0 → v2.7.0 (MINOR)
Date: 2026-12-08
Status: follows from the project owner's instruction of 2026-12-08, which
authorises PRD Amendment 007 (FR-30) for local development, on-device checks
and synthetic testing only. Any integration that contacts an organisation, any
transmission of a reference number, and release are NOT authorised (gates
G-009-R and G-009-V).

Motivation: PRD Amendment 007
(docs/PRD_AMENDMENT_007_official_reference_verification.md) adds FR-30, on-device
extraction of reference numbers quoted in a message (Israel Post item numbers,
Israel Police traffic fine numbers), documented-format checks, and a handoff to
the organisation's official site from the app's own list. It is Strategic
Feature 6 (docs/FUTURE_RESEARCH.md, FR-1).

Principles changed:
 - VIII (MVP Scope Discipline): FR-30 is a `Should` that MAY be developed and
   tested and MAY be compiled into development builds behind a development flag
   that release builds ignore; it MUST NOT be exposed in any release build until
   G-009-R is recorded. Not an MVP release gate.
Sections added: "Official reference verification (FR-30)" constraint (nine
items). The FR-28 constraint gains item 12 (no anonymity claim), at the owner's
instruction of 2026-12-08; it tightens and does not relax.
The network-verification clause applies unchanged: a verification adapter that
contacts an organisation is such a capability and needs all five preconditions
for that organisation (G-009-V). No principle is removed, inverted or weakened;
FR-25, FR-26, FR-28 and their gates are untouched. MINOR.
Artefacts: PRD Amendment 007; specs/009-official-references/*.
-->

<!--
Sync Impact Report — v2.5.0 → v2.6.0 (MINOR)
Date: 2026-12-07
Status: follows from the project owner's instruction of 2026-12-07, which
authorises PRD Amendment 006 (FR-28, FR-29) for local development and
synthetic testing only. Real community data collection, external submission,
hosted storage and production deployment are NOT authorised (gate G-008-R).

Motivation: PRD Amendment 006 (docs/PRD_AMENDMENT_006_community_reports.md)
adds FR-28, a voluntary, sanitised, consented community scam report with a
local development-only moderation workflow; and FR-29, the choice of interface
language between the two interface languages Principle V already names.

Principles changed:
 - II (Privacy First): a community report is named as an explicit user action
   with its own consent per report; automatic or background reporting is
   forbidden.
 - VIII (MVP Scope Discipline): FR-29 is a `Should` inside the MVP envelope
   (it MAY ship). FR-28 is a `Should` that MAY be developed and tested, and
   MAY be compiled into development builds behind a development flag that
   release builds ignore; it MUST NOT be shipped or exposed in any release
   build or user surface until G-008-R is recorded. Not an MVP release gate.
Sections added: "Community scam reports (FR-28)" constraint (eleven items).
Storage constraint: the FR-29 language code is the only new persisted value.
No principle is removed, inverted or weakened; FR-25, FR-26 and their gates are
untouched. MINOR.
Artefacts: PRD Amendment 006; specs/008-community-reports/*.
-->

<!--
Sync Impact Report — v2.4.0 → v2.5.0 (MINOR)
Date: 2026-12-07
Status: follows from the project owner's authorisation of PRD Amendment 005
(FR-27) on 2026-12-07. Principle VIII requires the envelope to name an FR
before Spec Kit specs for it are created.

Motivation: PRD Amendment 005 (docs/PRD_AMENDMENT_005_evidence_summary.md)
adds FR-27, one summary of the checks run on a text. Each check keeps its own
section, provenance and limitations, and there is no combined verdict.

Principles changed:
 - VIII (MVP Scope Discipline): FR-27 is a `Should` inside the MVP envelope.
   It MAY be implemented and shipped, presents only released checks, never
   combines sources into one score, level or verdict, and does not block an
   MVP release.
No principle is removed or inverted. Principle IV ("no level is also an
answer") applies unchanged, so the summary is not titled a report. MINOR.
Artefacts: PRD Amendment 005; specs/007-evidence-summary/*.
-->

<!--
Sync Impact Report — v2.3.2 → v2.4.0 (MINOR)
Date: 2026-11-26
Status: approved by the project owner on 2026-11-26 (round 13), subject to the
corrections listed in specs/006-israeli-scam-intelligence/g-006-1-record.md,
which are applied in this text.

Motivation: PRD Amendment 004 (docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md)
adds FR-26, an on-device, deterministic check of pasted text against bundled,
cited rules about published Israeli scam campaigns.

Principles changed:
 - V (Hebrew-First Design) — detection-language coverage (the languages of message
   content a capability can examine) is distinguished from the interface
   languages; Arabic content MAY be examined without adding Arabic to the
   interface, with a stated coverage limit.
 - VIII (MVP Scope Discipline) — FR-26 is a `Should`: it MAY be developed,
   evaluated and tested, but MUST NOT be shipped or exposed in any user surface
   until its release gate (G-006-5) is recorded. Not an MVP release gate.
Sections added: "Scam-pattern intelligence (FR-26)" constraint with nine items
(device only; two tiers with a reserved third; no score; cited and expiring rules;
unavailable is not no-match; no persistence; no user data; ownership evidence;
synthetic and dataset integrity).
No principle is removed or inverted and FR-24 and FR-25 are untouched, so MINOR.
Artefacts updated: PRD Amendment 004, specs/006-israeli-scam-intelligence/*.
Gate G-006-1 recorded the same day; it permits local engine implementation and
synthetic testing only. T442 (the consolidated PRD) remains pending.
-->

<!--
Sync Impact Report — v2.3.1 → v2.3.2 (PATCH)
Date: 2026-11-25
Status: clarification instructed by the project owner on 2026-11-25 (round 12,
"Choose Reading 1").

Change: Principle VIII now states what counts as the "PRD revision" it requires:
an explicitly owner-approved PRD Amendment file (docs/PRD_AMENDMENT_NNN_*.md).
This records the practice already followed for FR-23, FR-24 and FR-25. The
consolidation of the PRD (T442) is NOT a precondition for a Spec Kit
specification; it remains pending and remains required before academic
submission. No obligation is added or removed and the envelope is unchanged, so
this is PATCH. The ruling does not approve PRD Amendment 004 or the proposed
v2.4.0 (specs/006-israeli-scam-intelligence/).
Artefacts updated: specs/005-threat-intelligence/tasks.md (round 12), the milestone
006 drafts (headers), approval-checkpoint.md.
-->

<!--
Sync Impact Report — v2.3.0 → v2.3.1 (PATCH)
Date: 2026-11-25
Status: clarification instructed by the project owner on 2026-11-25 (round 9).

Change: threat-intelligence clause 5 (Vocabulary) now states what applies when
a source publishes no category (CERT Polska's warning list publishes none): the
category is null and is never invented, inferred or defaulted, and any wording
the project adds travels as a separate, source-identifying display description.
Where a category is published it is still preserved verbatim. No obligation is
added or removed, so this is PATCH.
Rationale: real-feed evaluation (specs/005-threat-intelligence/local-staging.md
§7) showed the clause was silent on the null case.
Artefacts updated: spec FR text, contract, plan (already nullable, round 8).
-->

<!--
Sync Impact Report — v2.2.0 → v2.3.0 (MINOR)
Date: 2026-11-24
Status: the DECISION to amend to v2.3.0 (MINOR) was approved by the project
owner on 2026-11-24. The TEXT was approved at G1 on 2026-11-25, with the
owner's two corrections to clause 2a applied: "only the hostname" refers to
user-submitted content, not request metadata or network-level processing;
and a documented client/server vector difference must fail closed, without
relaxing server validation (specs/005-threat-intelligence/tasks.md, round 7).

Motivation: PRD Amendment 003 (docs/PRD_AMENDMENT_003_threat_intelligence.md)
adds FR-25, a separately consented check of a link against threat-intelligence
lists synchronised to the project's own server. It is the first capability to
be specified under the v2.2.0 clause that defers — rather than forbids —
network-based URL verification, and the owner resolved (2026-11-24) that
server-side feed synchronisation falls under that clause's five preconditions.

Principles changed:
 - VIII (MVP Scope Discipline) — FR-25 is a `Should`. It MAY be developed but
   MUST NOT be shipped or exposed in any surface, including as an inactive
   button, until its production-enablement gate (G9) is recorded. It is not an
   MVP release gate. The existing post-MVP exclusion list is unchanged.

Constraints changed:
 - API surface gains POST /v1/intel/check-url (FR-25).
 - A new "Threat-intelligence sources (FR-25)" constraint makes the five
   preconditions apply PER NAMED SOURCE, and fixes the integrity, isolation,
   vocabulary, granularity, source-state and user-data rules for this path.
   Owner decisions of 2026-11-24 added to it: hostname-only transmission with
   server re-validation and shared vectors (D10); distinct malformed,
   unsupported, no-match and match outcomes; quarantine of high-impact
   listings with human review and no whitelisting (G2, approved in
   principle); and the bar on provisional registry records as ownership
   evidence.
 - Rate limiting gains FR-25's own bucket.
 - Logging gains a narrow allowance for feed-synchronisation operational
   records, which contain no user data, and extends the user-data prohibition
   explicitly to analytics, caches and database records.

Unchanged and asserted: the FR-24 offline structural path, its absolute
no-network restriction, its endpoint and its consent. No principle is removed,
inverted or weakened, so this is MINOR.

Added artefacts: docs/PRD_AMENDMENT_003_threat_intelligence.md,
specs/005-threat-intelligence/*.
-->

<!--
Sync Impact Report — v2.1.0 → v2.2.0 (MINOR)
Date: 2026-11-24
Motivation: PRD Amendment 002 (docs/PRD_AMENDMENT_002_ai_free_url_check.md) adds
FR-24, the AI-free URL structural check, exposing the deterministic URL evidence
engine (Feature 3 / M1+M2a) through its own endpoint and its own user flow so the
product can analyse something useful when no Anthropic key is configured.

Principles changed:
 - IV (Trustworthy Analysis) — EXPANDED. The four-category rule is scoped to
   outputs that make a risk assessment, and a new clause permits — and in one
   case requires — emitting NO level where a check did not examine what a level
   would claim. This tightens the no-false-certainty rule rather than relaxing
   it: it closes the loophole by which a structural-only check could report
   `low` and be read as "nothing significant found".
 - VIII (MVP Scope Discipline) — envelope extended with FR-24; the post-MVP
   exclusion list is unchanged.
 - Platform/Data/Service Constraints — API surface gains POST /v1/check-url;
   the rate-limiting clause gains the separate AI-cost-free bucket, which is
   still bounded because it consumes hosting quota; a new clause forbids
   third-party URL submission and any network access to a checked URL **on the
   FR-24 offline structural path**, paired with a clause that defers rather
   than forbids a future, separately specified network-based verification
   capability behind five preconditions (own spec, security + privacy review,
   commercial/licensing assessment, consent design, recorded owner approval).
   That pairing authorises nothing now: it keeps the absolute restriction on
   the path that exists while refusing to legislate against work not yet
   specified.

Wording scoped at the owner's direction (2026-11-24): the original clause read
"No network access to a checked URL, ever", which would have permanently
prohibited capabilities the project may legitimately specify later. The
restriction is unchanged in force for the FR-24 path; only its reach over
unwritten future features was narrowed.

Templates/artefacts requiring no change: plan, tasks and spec templates;
specs/001-text-paste-analysis/*; specs/002-shared-text-intake/*.
Added artefacts: docs/PRD_AMENDMENT_002_ai_free_url_check.md,
specs/004-link-check-flow/{spec,plan,tasks}.md.

Deferred: nothing. No principle was removed, inverted, or weakened, so this is
MINOR rather than MAJOR.
-->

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
OCR upload and analysis upload are two separate consent gates (FR-04). A community
scam report (FR-28) is likewise an explicit user action with its own consent: one
report, one confirmation, after the user has seen the sanitised report. Reporting MUST
NEVER be automatic, triggered by a check, or collected in the background. Settings MUST let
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
Where an output *does* make a risk assessment, risk MUST be expressed using exactly the
four categories `low`, `medium`, `high`, `unknown`, shown to the user in Hebrew with both
a word and an icon — never colour alone
(NFR-08). The UI, API, logs, chat (post-MVP), and shared summaries MUST NOT display a
numeric probability, confidence percentage, or any wording that guarantees content is safe
("100% safe", "95% phishing", "confirmed legitimate"). Every report MUST include at least
one reason and one recommended action (FR-08), the limits of the evaluation (FR-09), and
an independent-verification suggestion even at `low` (PRD §2 "Result Definition"). Service
failures MUST be shown as failures, never silently downgraded to `low` (FR-12, flow §9).

**No level is also an answer.** An analysis that did not examine what a level would
claim MUST NOT emit one. Specifically, a deterministic structural check of a URL
(FR-24) MUST NOT report `low` merely because it found no structural indicator: `low`
means "no significant signs were detected in the input" (PRD §11), and a check that
read neither the message nor any reputation source has not established that. Such an
output MUST instead present its evidence, classified, alongside an explicit statement
of what it did not examine, and MUST NOT be labelled a report (`דוח`) in any surface.
Introducing a mapping from evidence to a risk level requires a calibrated, tested rule
set and a PRD amendment; until both exist, there is no mapping.

Conversely, the absence of findings MUST NEVER be rendered as an empty result or a
reassurance. Every evidence-bearing output MUST state explicitly that nothing found is
not the same as nothing present.
**Rationale:** The proposal's illustrative "95% phishing" was explicitly rejected by the
PRD because the model is not calibrated. Over-confident output causes exactly the harm the
product exists to prevent — and a cheap check that borrows the vocabulary of an
expensive one is over-confident output wearing a different hat.

### V. Hebrew-First Design & Accessibility
The Android UI MUST be built Hebrew-first, right-to-left, with correct bidi handling for
mixed Hebrew/English/URL text so character order in hostnames is never visually reordered
(NFR-14). All user-facing strings MUST be externalised for localisation (Hebrew primary,
English secondary for the analysis of English messages). Accessibility MUST meet NFR-08
and NFR-09: contrast ≥ 4.5:1 for body text, tap targets ≥ 48×48 logical px, 200 % font
scaling without hiding controls, every interactive element labelled for TalkBack,
risk level conveyed by word + icon, not colour alone. Input analysis MUST accept Hebrew,
English, and mixed text; other languages MUST surface a clear limitation notice.
**Detection-language coverage** (the languages of message content a capability can
examine) is distinct from the **interface languages** (Hebrew primary, English
secondary). A capability MAY examine Arabic content where its evidence covers Arabic,
without adding Arabic to the interface; it MUST then state, in the interface languages,
which content languages it examined and that its Arabic coverage is limited to what its
sources document.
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
(inbound shared-text intake, per PRD Amendment 001), FR-24 (AI-free URL
structural check, per PRD Amendment 002), and NFR-01 through
NFR-15. The AI consultation chat (S05, FR-19), QR camera scanning (FR-18), history
free-text search (FR-20), statistics (FR-21), and fraud-alert feed (FR-22) are
post-MVP ("Should" / "Could" in PRD §7) and MUST NOT be implemented, shipped, or exposed
as inactive buttons in the MVP. iOS and Web are out of scope for the MVP (PRD §12).
FR-25 (threat-intelligence link check, per PRD Amendment 003) is a `Should`: it MAY
be developed, evaluated and tested, but MUST NOT be shipped or exposed in any user
surface — including as an inactive button or a "coming soon" label — until its
production-enablement gate (G9 in specs/005-threat-intelligence/tasks.md) is
recorded by the project owner. It is not an MVP release gate, and its absence MUST
NOT block an MVP release.
FR-26 (on-device Israeli scam-pattern check, per PRD Amendment 004) is a `Should`: it
MAY be developed, evaluated and tested, but MUST NOT be shipped or exposed in any user
surface — including as an inactive button or a "coming soon" label — until its release
gate (G-006-5 in specs/006-israeli-scam-intelligence/tasks.md) is recorded by the
project owner. It is not an MVP release gate.
FR-27 (evidence summary of checks, per PRD Amendment 005) is a `Should` inside the
MVP envelope: it MAY be implemented and shipped. It presents only checks that are
themselves released (today FR-02 and FR-24), each in its own section with its
provenance and limitations, and MUST NOT combine them into a single score, level or
verdict. Its absence MUST NOT block an MVP release.
FR-29 (interface language choice, per PRD Amendment 006) is a `Should` inside the MVP
envelope: it MAY be implemented and shipped. Hebrew remains the default.
FR-31 (scam quiz), FR-32 (help and emergency contacts) and FR-33 (scam types guide),
per PRD Amendment 009, are `Should` features inside the MVP envelope: they MAY be
implemented and shipped once that amendment is approved. None of them sends anything
off the phone; FR-32 opens the system dialler and never places a call.
FR-28 (community scam reports, per PRD Amendment 006) is a `Should`: it MAY be
developed, evaluated and tested, and its flow MAY be compiled into development builds
behind a development flag that a release build ignores. It MUST NOT be shipped or
exposed in any release build or user surface, including as an inactive button or a
"coming soon" label, until its release gate (G-008-R in
specs/008-community-reports/tasks.md) is recorded by the project owner. It is not an
MVP release gate.
FR-30 (official reference verification, per PRD Amendment 007) is a `Should`: it MAY be
developed, evaluated and tested, and MAY be compiled into development builds behind a
development flag that a release build ignores. It MUST NOT be shipped or exposed in any
release build or user surface, including as an inactive button or a "coming soon"
label, until its release gate (G-009-R in specs/009-official-references/tasks.md) is
recorded by the project owner. It is not an MVP release gate.
Any request to add work outside this envelope requires an amendment to this constitution
and a PRD revision before Spec Kit specs for it may be created. An explicitly
owner-approved PRD Amendment file (docs/PRD_AMENDMENT_NNN_*.md) constitutes a PRD
revision for the purposes of this principle; the consolidation of the PRD (T442)
remains separately required before academic submission and does not gate Spec Kit
specs.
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
- **API surface (per PRD §11, as amended).** `POST /v1/ocr`, `POST /v1/analyze`,
  `POST /v1/check-url` (FR-24, Amendment 002), `POST /v1/intel/check-url` (FR-25,
  Amendment 003), plus
  `POST /v1/chat` (post-MVP). Each request carries a `requestId` for idempotency and
  cancellation. Server-side request timeout 30 s; no silent client retries.
- **The FR-24 offline structural analysis path MUST make no network access to a
  checked URL.** On that path — `POST /v1/check-url` and the `src/url/` engine it
  calls — the code MUST NOT fetch, resolve, probe or follow the address it is
  given: no HTTP request, no DNS query, no redirect expansion, no certificate
  retrieval. It MUST NOT forward the URL to any third-party scanning, reputation
  or threat-intelligence service. The URL reaches the project's own Worker and
  stops there; a limitation is reported instead of a lookup (PRD §11, FR-24).
  This restriction is absolute **for this path** and is not weakened by the
  clause below.
- **Future network-based URL verification is deferred, not forbidden.** This
  constitution does not permanently rule out a separately specified
  threat-intelligence, reputation or advanced URL-verification capability. Such a
  capability MUST NOT be built on, bolted onto, or smuggled into the FR-24 path;
  it requires its own specification and, before any implementation, ALL of:
  1. a PRD amendment and Spec Kit specification of its own;
  2. a security review and a privacy review, covering what leaves the device,
     what a third party would learn, and what is retained;
  3. a commercial and licensing assessment of the data source, including terms
     of use, redistribution rights and cost;
  4. an appropriate consent design — a user whose URL would be sent to an
     outside party MUST be told which party, and MUST confirm;
  5. explicit project-owner approval, recorded.

  **This clause authorises no network-based functionality now.** Until all five
  are satisfied for a named capability, the preceding restriction governs every
  URL path in the product.
- **Threat-intelligence sources (FR-25).** The first capability specified under
  the preceding clause. Server-side feed synchronisation IS network-based
  verification for this purpose, so:
  1. **Per named source.** The five preconditions apply to EACH source
     separately. A source MAY be downloaded — even for evaluation only — or
     synchronised only after its own licence entry, security and privacy
     coverage, and a recorded owner approval for that use. Approving one source
     approves no other.
  2. **No user data in synchronisation.** A sync job MUST transmit nothing
     derived from any user. The checked hostname MUST NOT be sent to a feed
     operator or any other outside party, including through a passive lookup
     (RDAP, DNS, certificate transparency).
  2a. **Hostname-only transmission.** The client MUST extract and normalise the
     complete hostname on the device — every subdomain preserved, IDNA applied,
     never reduced to the registrable domain — and MUST transmit only that
     hostname. The path, query, fragment, userinfo, port, any other part of the
     link, and the message MUST NOT be transmitted on this path. "Only the
     hostname" governs what is taken from the content the user submits. It
     does not describe the request metadata every call carries (the install
     token, the client version and a request identifier) or network-level
     processing (the device's IP address, and transport and TLS handling by
     the infrastructure provider). That metadata MUST be limited to what the
     request needs and MUST carry nothing else derived from the submitted
     content; network-level processing is governed by the privacy review,
     not by this clause. The consent
     MUST show the exact hostname to be sent. The server MUST re-validate the
     hostname and reject any value not in canonical form. Client and server
     MUST pass the same shared test vectors; a case where they differ MUST be
     recorded explicitly in those vectors and MUST fail closed (an explicit
     rejection, never a no-match), and the server's validation MUST NOT be
     relaxed to remove a difference. No document may claim that a
     hostname cannot contain personal or sensitive information. Any capability
     that would transmit more than the hostname, including exact-URL
     intelligence, requires its own assessment under the five preconditions.
  3. **Isolation and integrity.** Each source MUST live in its own store. A new
     generation MUST become visible only through a single atomic activation
     after validation; a failed, interrupted or concurrent synchronisation MUST
     NEVER alter the active generation or expose staged data. Generation
     identifiers MUST NEVER be reused.
  4. **Licence register.** A source MUST NOT be enabled without an entry naming
     its terms URL, the governing quotation, the verification date, the
     owner's approval and a review-due date. A source whose review is overdue
     MUST be treated as unavailable.
  5. **Vocabulary.** A finding MUST be recorded as a source-attributed
     `threat_intelligence_match`. Where the source publishes a category, it MUST
     be preserved verbatim; where it publishes none, the category MUST be null,
     and a category MUST NEVER be invented, inferred or defaulted. Any wording
     the project adds to describe a listing MUST be carried in a separate
     display description that identifies the source and is never presented as
     the source's own category. It MUST NOT be labelled verified, confirmed, malicious or safe,
     and MUST NOT be combined with FR-24 indicators into a score or level.
  6. **Granularity.** A listing MUST match only within the scope its source
     defines. A listed subdomain MUST NEVER be promoted into an accusation
     against its parent domain or a sibling, and a public suffix MUST NEVER be
     accepted as an indicator.
  7. **Source states and outcomes.** Unavailable, stale, incomplete, pending
     review and checked MUST be reported as distinct conditions; any of stale,
     incomplete and pending review MAY co-occur and MUST then all be shown.
     Malformed input, an unsupported hostname, no match and a match MUST be
     distinct results, and an unsupported hostname MUST NEVER be rendered as
     no match. Absence from every source MUST NEVER be rendered as safe
     (Principle IV).
  8. **Hash-prefix disclosure**, if any future capability uses it, MUST NOT be
     described as anonymous or irreversible: candidate enumeration and
     correlation remain possible.
  9. **Quarantine without whitelisting.** A new listing that falls within a
     documented high-impact set of official domains MAY be withheld from
     matching pending human review, under documented matching rules. While it
     is withheld, a lookup it would affect MUST report that information is
     pending review, and MUST NEVER report no match. Release and rejection
     MUST be recorded human decisions; a rejection MUST record its reason.
     No domain MAY be exempted from listings because it is official, and
     evidence that a legitimate site has been compromised MUST NOT be
     suppressed.
  10. **Ownership evidence.** Records the project has not verified — including
     every provisional brand-registry entry — MUST NOT be used or presented as
     evidence of who owns a domain, and MUST NOT populate the high-impact set.
  This constraint changes nothing on the FR-24 path. FR-25 is a separate
  endpoint, a separate consent and separate code; it MAY call the `src/url/`
  engine's pure functions, and the engine MUST NOT call it.
- **Scam-pattern intelligence (FR-26).**
  1. **On the device only.** The check MUST run locally on text the user placed in
     the input field, on an explicit action, and MUST transmit nothing and use no
     AI service. The rule set ships in the app bundle; changing it is an app
     release. A downloadable rule set requires its own amendment.
  2. **Tiers kept apart.** Findings MUST be recorded as `campaign_evidence` or
     `documented_pattern`, and each MUST be worded only as strongly as its
     evidence: `campaign_evidence` establishes correspondence with a documented
     campaign artefact, not that the message is fraudulent. A further tier,
     `similarity_observation`, is reserved: it MUST NOT be emitted or shown until
     a later owner decision. FR-26 MUST NOT assert, in its own voice, that a
     message, link or artefact is verified, confirmed, malicious, fraudulent or
     safe. Accurate negations ("does not mean the message is safe") and attributed
     descriptions of a source ("the source describes it as fraudulent") are
     permitted.
  3. **No score, no level, no combination.** FR-26 MUST NOT emit a risk level and
     MUST NOT be combined with FR-24, FR-25 or the AI analysis into a score, level
     or merged result.
  4. **Cited, dated, expiring rules.** A tier A or B rule MUST cite a retrieved
     primary source with its publication date, a recorded licence or reuse basis,
     and a review-due date no more than 180 days after its review. A rule past its
     review date MUST NOT be applied. A rule MUST NOT be written from a source
     that could not be retrieved, and campaign details, channel scope or ownership
     MUST NOT be inferred beyond what the source states. Generic urgency, a
     payment request or the presence of a link is never documented campaign
     evidence on its own.
  5. **Absence is not safety, and unavailable is not "no match".** The empty
     result MUST say that no documented pattern was found and that this does not
     mean the message is safe, and MAY be produced only by a valid rule pack with
     at least one applicable rule. An empty, invalid, unsupported or wholly
     expired pack, or an unreliable clock, MUST produce an explicit unavailable
     state; content the check cannot examine MUST produce an explicit coverage
     limitation. An empty pack MUST NOT satisfy any effectiveness or release
     criterion.
  6. **No persistence of message content.** FR-26 MUST NOT store the message, a
     matched excerpt or a finding; any later saving of findings requires masking
     under Principle VI.
  7. **No user or community data** in rules or evaluation without a separate
     privacy assessment and owner approval.
  8. **Ownership evidence.** A finding that a link's host does not belong to the
     body a message claims to be from MUST be produced only from domain-ownership
     and message-channel-scope evidence that the project owner has approved for
     that body, with organisation-owned domains kept distinct from authorised
     third-party message hosts. Provisional or unreviewed registry entries are not
     evidence, and FR-26 MUST NOT keep a second registry of domains.
  9. **Synthetic and evaluation integrity.** Synthetic rules MUST NEVER be
     bundled as genuine campaign intelligence. Development, rule-admission and
     final held-out evaluation datasets MUST be kept separate, and the final set
     MUST NOT be used to tune rules.
- **Community scam reports (FR-28).**
  1. **Voluntary.** A report starts only from the user's explicit choice to report a
     text they placed in the app. No automatic, background or check-triggered
     reporting; declining changes nothing else.
  2. **Removal on the device first.** A deterministic on-device detector, with no AI
     and no network, removes personal details before any preview. IDs, payment cards,
     bank accounts and IBANs, one-time codes, greeting names, vehicle plates and a
     link's query, fragment and user information are always removed. Phone numbers,
     e-mail addresses and a link's path are removed by default, and the user MAY keep
     one only by stating it belongs to the sender. No document may claim the detector
     finds everything.
  3. **Review, edit, then one consent.** The user sees and may edit the exact report.
     The final text is scanned again, and an unresolved item blocks submission. The
     confirmation names the destination and is never pre-ticked, cached or reused.
  4. **No transmission and no persistence in this phase.** The only destination is an
     in-memory development queue, present only in development builds with the
     development flag set, and cleared when the process ends. No code path may send a
     report off the device, and no report may be written to storage. Adding a network
     destination or storage requires G-008-R.
  5. **Minimal record.** A report MUST NOT contain the original text, a removed value,
     the install token, a device identifier, location, contacts or an exact time. Every
     item records its origin (user statement, approved text, on-device extraction,
     reviewer, published source), method and version.
  6. **Tiers.** Every report is an `unverifiedCommunityReport`. `reviewedEvidence`
     requires a recorded reviewer decision with reasons and a clean residual check.
     `verifiedIntelligence` additionally requires a cited authoritative published source
     and a second, different reviewer. Counts of reports, reporters or duplicates MUST
     NEVER raise a tier. Tiers are shown by word and icon, never colour alone.
  7. **Campaign counts are not scores.** Duplicates from one reporter count once. A
     campaign's size is the number of distinct reporters per tier and MUST NOT be
     turned into a score, level or verdict.
  8. **Abuse.** Submissions are rate-limited per reporter, need content left after
     sanitisation, and a report naming a high-impact domain is held for human review.
     No domain is exempted because it is official.
  9. **Not evidence elsewhere.** Community reports MUST NOT appear in, or be combined
     with, the FR-02, FR-24, FR-25, FR-26 or FR-27 results, and MUST NOT feed FR-26
     rules (FR-26 clause 7).
  10. **Synthetic only.** Development and tests use synthetic reports only, labelled
     synthetic everywhere they appear, with reserved domains and fabricated numbers.
  11. **Pseudonymous reporter.** Abuse controls MAY use a random reporter pseudonym that
     is not the install token, is never derived from it, and lives only in memory in
     this phase.
  12. **No anonymity claim.** No surface, document or string may describe the removal
     of personal details as making a report anonymous or as guaranteeing anonymity.
     Removal is best effort, and the surfaces say so.

- **Official reference verification (FR-30).**
  1. **On the device.** Reference numbers are found and format-checked on the device,
     deterministically, with no AI and no network, in text the user placed in the app.
  2. **Documented formats only.** A format check exists only where a published standard
     or official source documents it, and it names that source. No format, length,
     prefix or checksum may be invented; without a source the result is "no documented
     format".
  3. **Five states, kept apart.** Found in the message; the format result; not checked
     with the organisation (the default); verification unavailable with a reason; a
     record returned by an authorised integration. A synthetic record MUST be labelled
     synthetic and MUST NEVER be presented as a verified record.
  4. **Both rules.** Every surface that shows a reference states that a valid or
     verified number does not make a message genuine, and that an invalid or missing
     one does not by itself prove fraud. No reference result is a level, score or
     verdict, or combined with other evidence into one.
  5. **No contact with an organisation.** The application holds no adapter that
     contacts an organisation; its only adapter reports "no authorised integration".
     No API call, scraping, authentication bypass or enumeration. A real adapter is a
     network-based verification capability under the clause above and needs, per
     organisation, all five preconditions (G-009-V).
  6. **Official destinations.** A destination comes only from the app's own list, with
     a record of its identification (independent sources, date), and MUST NEVER be
     derived from a message. Opening one follows a confirmation naming it, opens
     exactly the listed address with nothing appended, and the platform side refuses
     any address not on its own list. Links from a message stay inert (Principle III).
  7. **User-initiated.** Each check, copy and handoff needs the user's explicit action,
     for one number at a time. No automatic or batch check.
  8. **Nothing leaves, nothing stays.** No reference number, message text or result is
     transmitted, persisted or logged.
  9. **Synthetic only.** Development mocks live outside the application code and use only
     synthetic numbers and records.
- **`/v1/check-url` MUST operate with no AI provider configured.** It MUST NOT
  require `ANTHROPIC_API_KEY`, MUST NOT call a provider, and MUST NOT reserve or
  settle AI-provider cost budget. A deployment missing every AI secret MUST still
  serve it. "AI-free" means no AI-provider cost; the endpoint still consumes
  hosting request quota, CPU time and Durable Object operations.
- **AI output schema.** Server MUST validate and return only
  `{ riskLevel, findings[], summary, actions, limitations, modelVersion, policyVersion }`.
  Any other shape is a failure, not a report.
- **Storage.** Encrypted SQLite (or equivalent), app-private, excluded from backup,
  30-day retention, no source content persisted. The FR-29 interface-language code
  (`he` or `en`) MAY be kept in the app's private preferences; it is the only
  persisted setting FR-29 adds and carries no content.
- **Secrets.** Provider API keys live only in the server's secrets manager. Dev keys
  MUST NOT be committed; `.env` and equivalents MUST be gitignored. No hard-coded
  endpoints that bypass the proxy.
- **Rate limiting.** Server enforces ≤ 10 analyses per 10 minutes per install token
  and a daily global ceiling per the project budget (NFR-15). The AI-free URL check
  is metered in a **separate bucket** — ≤ 30 per 10 minutes per install token, ≤ 180
  per hour per IP — which MUST NOT consume the analysis allowance and MUST NOT be
  recorded against the AI provider's daily cost ceiling, because it incurs no
  AI-provider cost (NFR-15 as amended). It DOES consume hosting request quota, CPU
  time and Durable Object operations, so it MUST still be bounded: an endpoint with
  no AI cost is not an endpoint with no cost, and it remains an abuse surface. The
  FR-25 threat-intelligence check is metered in its own separate bucket, which MUST
  NOT consume either the analysis or the FR-24 allowance and MUST likewise be
  bounded. The
  install token is
  non-identifying and is not used for cross-device tracking.
- **Logging.** Request logs MUST contain only `requestId`, duration, and error code —
  never content, full URLs, or secrets (NFR-07). Feed-synchronisation jobs MAY
  additionally record operational facts about the SOURCE — source id, generation id,
  content hash, entry and change counts, durations and error codes — and nothing
  derived from any user. User URLs, user-submitted hostnames, private tokens and
  message contents MUST NOT
  appear in any log, analytics event, persistent lookup cache or database record;
  a lookup path MUST be read-only with respect to persistent storage.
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

**Version**: 2.8.0 (2.3.0 text approved at G1, 2026-11-25; 2.3.1 and 2.3.2 clarifications instructed 2026-11-25; 2.4.0 approved 2026-11-26; 2.5.0 follows Amendment 005, authorised 2026-12-07; 2.6.0 follows Amendment 006, authorised 2026-12-07 for local development only; 2.7.0 follows Amendment 007, authorised 2026-12-08 for local development only; 2.8.0 follows Amendment 009, proposed 2026-12-23 for the owner's review) | **Ratified**: 2026-11-19 | **Last Amended**: 2026-12-23
