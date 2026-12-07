# Tasks: Israeli Scam Intelligence (FR-26), milestone 006

**Status, 2026-11-26.** **G-006-1 is recorded**: phase 0 is done and phase 1 (engine,
**synthetic only**) is authorised locally. Every other task and gate stays
**pending**. Round 17 (2026-11-26): the owner **authorized the local commits** of the phase 1 work (no push, merge or deployment). G-006-2 itself stays **pending** until the owner records it. **2026-12-07: G-006-2 recorded** ([record](g-006-2-record.md)); G-006-3 to G-006-6 stay pending and FR-26 stays hidden.
**Round 18 (2026-12-07):** the owner **closed the outreach and research cycle** (external responses: source register §4a; none grants commercial reuse) and moved the project to implementation. Externally blocked tasks are **deferred**, not blocking; Feature 007 (evidence-based security reports) is next.
Task IDs use the T6xx range so they never collide with Feature 005's T5xx.

**Inputs:** [spec.md](spec.md), [plan.md](plan.md),
[constitution-proposal.md](constitution-proposal.md),
[source-register.md](source-register.md),
[ownership-evidence-proposal.md](ownership-evidence-proposal.md),
[g-006-1-record.md](g-006-1-record.md),
[PRD Amendment 004](../../docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md).

## Gates

| Gate | Decision | Status |
|---|---|---|
| **G-006-1** | Governance: PRD Amendment 004 and constitution v2.4.0 approved (subject to the round 13 corrections, applied); D-006-1 to D-006-5 answered; Principle VIII Reading 1; **permits local engine implementation and synthetic testing**. Does not complete T442, approve any domain or channel-scope record, or approve any genuine rule | **Recorded 2026-11-26** ([record](g-006-1-record.md)) |
| **G-006-2** | Engine review (after the engine exists): normaliser, extractors, matcher, pack loader, on synthetic tests. Review packet: [g-006-2-review-packet.md](g-006-2-review-packet.md) | **Recorded 2026-12-07** on the owner's instruction, conditions verified ([record](g-006-2-record.md)); approves the engine only |
| **G-006-3** | Each admitted rule reviewed by the owner against its retrieved source | **Pending** |
| **G-006-4** | Three datasets separated; thresholds frozen before the final held-out run | **Pending** |
| **G-006-5** | Release decision (the capability is hidden until then) | **Pending** |
| **G-006-6** | Ownership evidence ledger: owner-approved domains and channel-scope records. **Optional; not part of release one** (D-006-5) | **Pending** |

## Phase 0: governance (no code)

- [X] T600 Owner approval of PRD Amendment 004 and constitution v2.4.0 subject to corrections; v2.4.0 applied with its Sync Impact Report (**G-006-1**)
- [X] T601 D-006-1 to D-006-5 answered (spec, "Owner decisions")
- [ ] T602 (T442 stays pending, Reading 1) Add FR-26, its user stories and its result view to the PRD record when T442 consolidates; the amendment file governs until then

## Phase 1: engine, synthetic only (G-006-1 recorded; review at G-006-2)

- [X] T610 [P] Normaliser per plan §3 in `lib/domain/scam_intel/normalise.dart`, with code-point unit tests and a golden file (FR-26-14)
- [X] T611 [P] Bounded extractors (links, phones, amounts, language mix) in `lib/domain/scam_intel/features.dart`, unit-tested for Hebrew, Arabic, English and mixed text
- [X] T612 Link hosts through the **existing** Feature 005 extraction (`lib/domain/intel/`), unmodified (FR-26-11)
- [X] T613 Pack schema, validation and loader with SHA-256 check in `lib/domain/scam_intel/pack.dart` and `lib/data/scam_intel/pack_loader.dart`; failing, empty, unsupported or synthetic-in-production packs are unavailable (FR-26-15, SC-26-7)
- [X] T614 Matcher with tier semantics, scope (`exact_host` default), E.164 phone canonicalisation, expiry with the clock rule, coverage limitations (FR-26-03, -06, -09, -12)
- [ ] T615 **Not in release one:** claim-versus-link condition (D-006-5; G-006-6). A test asserts no such rule kind exists (SC-26-6)
- [ ] T616 Wording module and a forbidden-word test with the two allow-listed template families, in both interface languages (FR-26-04): **Phase 3**
- [X] T617 No-network, no-persistence and no-content-in-results tests around the whole check (SC-26-1, FR-26-02)
- [X] T618 Synthetic fixtures for tests only, under `test/`, never bundled (**G-006-2 packet**)
- [X] T619a Round 14 targeted review: explicit **incomplete** outcome for every bound that skips content; clock floors, in-process high-water mark and the documented rollback limits (plan §5a); integrity-not-authenticity documentation; identifier canonicalisation kept apart from natural-language normalisation; negated lexicon conditions; regression tests for each (G-006-2 packet)
- [X] T619 Hidden-capability test: nothing outside the engine's own directories and tests imports it (FR-26-18)

## Release blockers added in round 14

- [X] T651 **Standards-compliant Unicode normalisation** (done 2026-12-07): NFD, NFC, NFKD, NFKC and full case folding over tables **generated** from the Unicode Character Database 15.0.0 (via CPython's `unicodedata`) by `tool/scam_intel/generate_unicode_tables.py` (`--check` proves the committed tables are its output; Unicode License V3 notice in `lib/domain/scam_intel/LICENSE-UNICODE.txt`). Conformance tested against CPython's independent normaliser for every code point a form changes and 2,001 seeded sequences; the pipeline is tested idempotent and NFKC-closed over every scalar value. The handwritten compatibility subset is removed; plan §3 steps 2 to 7 stay as listed project rules. A newer Unicode version needs only a newer Python and a regeneration
- [ ] T652 Measure SC-26-5 on a **physical reference device** (the emulator and development-machine figures in the G-006-2 packet are labelled and are not that measurement). **Blocked: no physical device available to the session**. Emulator figure after T651 (labelled; not the reference device): Pixel_8 AVD, API 37, x86_64, debug build, 200 runs of 2,000 characters: median 2.63 ms, p95 4.27 ms, max 7.51 ms (target 300 ms)
- [ ] T653 Payment-destination artefacts: **deferred** until their formats are specified (owner, round 14)
- [X] T655 Round 15 engine corrections: **clause-scoped negative conditions** (FR-26-19) with quotation masking and a line-preserving normalisation form; the clock-rollback limit corrected (repeated rollback can keep an expired rule active indefinitely in real time; plan §5a); regression tests for each (`clause_test.dart`, `proposals_test.dart`, `normalise_test.dart`, `engine_test.dart`)
- [ ] T656 **Byte-exact archive copies with SHA-256** of the Bank of Israel publications S-A and S-B (source register §4, rows 9 and 10): automated download is blocked by a bot challenge; the owner saves them from a browser. Until then only an extraction-notes file (outside the repository) exists
- [X] T657 Bank of Israel permission request ([bank-of-israel-permission-request-draft.md](bank-of-israel-permission-request-draft.md)): **submitted by the owner on 26 November 2026; an automated acknowledgment (receipt, forwarded for processing) was received.** The acknowledgment is **not approval**
- [ ] T658 **Await the Bank's substantive response** (owner follow-up sent 2026-12-07; still pending). Commercial distribution stays **pending** until a written permission or an accepted legal reading exists. No further correspondence without the owner's authorization. **Not blocking**: development continues
- [X] T659 Outreach and data-partnership research and plan ([outreach-partnership-plan.md](outreach-partnership-plan.md)) with Hebrew drafts ([outreach-drafts-he.md](outreach-drafts-he.md)); **nothing sent, no address invented, no private data collected, no API assumed**. Documentation only; blocks no implementation
- [ ] T666 **Deferred (owner closed the outreach cycle, 2026-12-07).** **Owner-gated.** Authorize, per organization and wave (plan §8), each outreach message; verify each recipient address on the **official site** first; owner supplies identity; legal review of the commercial-reuse and sample-sharing wording
- [ ] T667 Save and hash the primary pages the helper could not read. **Done 2026-11-26 (owner priority): BTL 2 March 2026 and 28 July 2025, Bank Leumi 9596 and 46751** (source register §4a, hashes recorded, copies outside the repository). **Open, deferred (research cycle closed 2026-12-07):** INCD service page, Israel Post, Israel Police, Tax Authority, IEC, DHL
- [ ] T668 **Deferred (2026-12-07).** Locate and record the official address and terms of the INCD "SCAN MY SMS" checking tool (only the name is known)
- [ ] T669 **Deferred until a reuse basis and real samples exist (2026-12-07).** Evaluation-set design: sample provenance, redaction statement, storage outside the repository, separation from rule-authoring examples; no collection from the public ([outreach-partnership-plan.md](outreach-partnership-plan.md) §7)
- [ ] T670 **Deferred (2026-12-07).** Israel Police Telegram: **unconfirmed**. Treat as a source candidate only if an official police page states the handle; no joining or scraping without the owner's approval; the WhatsApp channel is likewise unverified from a police page
- [ ] T671 Outreach log in the source register §4a (ongoing). **Recorded 2026-11-26:** Bank of Israel submitted and automatically acknowledged; INCD and Highway 6 e-mails sent by the owner; all others pending. **Recorded 2026-12-07:** INCD replied (29 Nov) that no dedicated databases or APIs exist; Highway 6 declined data sharing (1 Dec); Bank of Israel follow-up sent (7 Dec), still pending; **no commercial reuse permission from anyone; cycle closed**. A send or acknowledgment is never permission, partnership, delivery confirmation or API authorization
- [X] T672 Development-only bilingual UI harness over **synthetic** rules in `dev/scam_intel_harness/` (outside `lib/`, never in the app build; started only with `flutter run -t dev/scam_intel_harness/main.dart`); tests in `test/dev/scam_intel_harness_test.dart` (every outcome in Hebrew RTL and English LTR, inert citation, 200% scaling, FR-26-04 wording over every harness string, isolation). **Not** T616 or T630 to T633, which stay gated by G-006-3 and G-006-5. **Round 18:** on Android the harness uses the app's own WHATWG host parser (ada over FFI) and every report names the parser used (the desktop stand-in is never passed off as the app's); launched and verified on the Android emulator, with `integration_test/scam_intel_harness_device_test.dart` (5 scenarios through the native parser). Usability fixes from the device run: the result scrolls into view after a check; a structural feature is worded ("contains a link"), never shown as its code; the check button's label is centred and padded; sample buttons wrap at 200% text (chips cut their labels off on a phone; a phone-width test now checks it)
- [ ] T654 Native-speaker review of every Hebrew and Arabic phrase of any proposed rule ([proposed-tier-b-rules.md](proposed-tier-b-rules.md)); the Arabic wording is author-written and unverified

## Phase 2: sources and rules (after G-006-2)

- [ ] T620 Retrieve and archive the primary source for each priority lead in [source-register.md](source-register.md); record licence, independence and **message-channel scope**. **An inaccessible source produces no rule**
- [ ] T621 Owner supplies by hand any official page that refuses automated reading, from the exact URLs in the source register
- [ ] T622 Write at most 8 campaigns' rules, each to what its source states, each tier B with its distinguishing feature (FR-26-07, -08)
- [ ] T623 Run each rule against the **rule-admission** set; any finding blocks admission
- [ ] T624 Owner review of each rule; record `reviewedBy`, `reviewedOn`, `reviewDue` (**G-006-3**)

## Phase 3: user interface (after G-006-3; hidden until G-006-5)

- [ ] T630 S02 action "check for known Israeli scam patterns (on this device)"; explicit trigger only (FR-26-01)
- [ ] T631 Result view: tier sections, citation block as non-clickable text, detection-language statement, unavailable and limitation states, empty-result wording
- [ ] T632 RTL, TalkBack labels, 200% scaling, word-and-icon tiers, inert links (FR-26-16, -17)
- [ ] T633 Widget tests for each state; integration test S02 → check → result with a network-recording fake

## Phase 4: evaluation (after phase 3)

- [ ] T640 Assemble the **three disjoint datasets** (development, rule admission, final held-out) with a recorded hash-list separation; legitimate messages grouped by template and organisation (SC-26-2)
- [ ] T641 Freeze thresholds before the final run (**G-006-4**); never tune on the final set
- [ ] T642 Run once: false-positive bound at the level independence supports (exact only where independent; approximate labelled), recognition (SC-26-3a) and generalisation (SC-26-3b) separately, each with its method label; a run over an empty or synthetic pack is "not evaluated" (SC-26-7)
- [ ] T643 Measure SC-26-5 on the reference device

## Phase 5: release (after phase 4)

- [ ] T650 Release review: claims limited to what was measured; pack date and coverage shown (**G-006-5**)

## Phase 6: ownership evidence (optional for release one; **G-006-6**)

Option A of [ownership-evidence-proposal.md](ownership-evidence-proposal.md) (approved as a
direction, round 12). **No domain or channel-scope record is approved by drafting
any of these.**

- [ ] T660 Owner decisions O-2 to O-5 are answered (round 13); remaining: ledger schema review
- [ ] T661 Owner supplies by hand the official pages that refuse automated reading, with URL and date
- [ ] T662 Per body: draft E1 (ownership) and E2 (message-channel scope) records, with **organisation-owned domains kept distinct from authorised third-party message hosts**; all `drafted`, none approved
- [ ] T663 **Owner reviews and approves or rejects each domain and each scope record**, with name and date, for at most 180 days
- [ ] T664 The ledger file, its schema, the reference-integrity test and the zero-capability test updated to the approved set
- [ ] T665 Separate FR-24 registry change requests for candidate bodies (O-5), outside this milestone

## Not in this milestone

Tier C findings; saving findings to history; user-reported or community-derived data
(future, separate privacy and governance approval); a downloadable rule pack;
reference-number verification (Strategic Feature 6, future milestone 009); any
change to FR-24 or FR-25.
