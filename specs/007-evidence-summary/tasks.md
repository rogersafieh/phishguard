---
description: "Tasks for Feature 007: evidence-based summary of checks (FR-27)"
---

# Tasks: Evidence-based summary of checks

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/ui-contract.md](contracts/ui-contract.md),
[quickstart.md](quickstart.md); PRD Amendment 005; constitution v2.5.0.

**Tests**: requested by the owner (unit, widget, emulator). Task IDs use T7xx.

**Gates**: none of its own. FR-27 is a `Should` in the MVP envelope (v2.5.0). FR-25 (G9)
and FR-26 (G-006-5) stay hidden. No push, merge or deployment.

## Phase 1: Setup

- [X] T700 Governance: write PRD Amendment 005 in `docs/PRD_AMENDMENT_005_evidence_summary.md` and add FR-27 to Principle VIII in `.specify/memory/constitution.md` (v2.5.0, Sync Impact Report)
- [X] T701 Add the feature's strings (he template, en) to `lib/l10n/app_he.arb` and `lib/l10n/app_en.arb`:
  - title; the five statuses; the four evidence classes;
  - scope lines; provenance labels; unavailable reasons;
  - the run, retry and blocked offers; the link confirmation;
  - recommendations and their bases; footer; actions; the synthetic label

## Phase 2: Foundational

- [X] T702 Create the view-model types in `lib/features/evidence/evidence_model.dart`:
  - `CheckKind`, `CheckStatus`, `EvidenceClass`, `RunOffer`, `EvidenceItem`,
    `EvidenceGroup`, `Provenance`, `CheckSection`, `Recommendation`, `EvidenceSummary`;
  - per data-model.md: `CheckSection.aiLevel` only for the AI section;
    `CheckSection.statusReason` required when unavailable or not applicable;
    `CheckSection.provenance` required when done; `Provenance.synthetic`;
    `EvidenceItem.value` inert; `Recommendation.basis` non-empty;
  - `EvidenceSummary` has no verdict field.
- [X] T703 `UrlCheckAttempt` keeps the sent text in memory (`data-model.md`, `UrlCheckAttempt.text`), in `lib/domain/urlcheck/url_check_service.dart`

## Phase 3: User Story 1, everything in one place (P1, MVP)

**Goal**: open the summary from an AI report or the link findings; see one section per
check, each with status, classified evidence, provenance and limitations, and no
combined verdict.

**Independent test**: a widget test pumps the summary for a completed AI report, and
for completed link findings, and checks the contract's invariants 1 to 4 and 6.

- [X] T704 [P] [US1] Unit tests for the adapters in `test/unit/evidence/evidence_adapters_test.dart`:
  - AI done: level only on the AI section, reasons as AI assessments, limitations,
    provenance;
  - link done: domain as a verified observation, indicators as suspicious indicators,
    observations and gaps classified per research R4, `noEvidenceFound` as a limitation,
    an unrecognised code kept;
  - not performed, running, not applicable (no address);
  - Hebrew and English.
- [X] T705 [US1] Implement the adapters `aiSection(...)` and `linkSection(...)` in `lib/features/evidence/evidence_adapters.dart` (research R4, R5, R6)
- [X] T706 [US1] Implement `EvidenceSectionCard` in `lib/features/evidence/evidence_section_card.dart`:
  - status word plus icon; scope line; the AI level with `RiskLevelBadge` (AI only);
  - grouped items with class word plus icon; inert bidi-isolated values;
  - limitations; provenance; note; synthetic label when `Provenance.synthetic`.
- [X] T707 [US1] Implement `EvidenceSummaryScreen` (`/evidence`) in `lib/features/evidence/evidence_summary_screen.dart`:
  - widget-local session (research R1); overview status rows; one card per section;
  - footer ("what none of the checks did"); "I already responded"
    (`showPostExposureSheet`); "Back to home", which resets both services and the input.
- [X] T708 [US1] Routes in `lib/app.dart`. Entry buttons "See all the evidence" in `lib/features/report/report_screen.dart` (done and failure states) and in `lib/features/linkcheck/link_result_screen.dart` (findings state)
- [X] T709 [P] [US1] Widget tests in `test/widget/evidence/evidence_summary_screen_test.dart`: contract invariants 1 to 4 and 6 in both languages; both entry points; no URL tappable; 200% text without overflow

## Phase 4: User Story 2, run a missing check with its own consent (P1)

**Goal**: offer each missing released check. Each runs after its own confirmation, and
its section fills in.

**Independent test**: from the summary, run the link check (only the addresses are shown
and sent), and run the AI analysis through the consent step. Nothing is sent before
confirming.

- [X] T710 [US2] `LinkRunConsentScreen` (`/evidence/link-consent`) in `lib/features/evidence/link_run_consent_screen.dart`:
  - lists the extracted addresses inert;
  - states the destination, the token warning and any omitted count;
  - offline blocks;
  - on confirm, a fresh `ConsentDecision` with the newline-joined addresses
    (≤ 2,048), `UrlCheckService.start`, then pop with `LinkRunStarted`;
  - on cancel, pop `null`.
- [X] T711 [US2] `ConsentStep` `returnTo=evidence` mode in `lib/features/input/consent_step.dart`: on confirm, start the analysis and pop with `AiRunStarted` (request id, sent text) instead of pushing `/report`. The default mode is unchanged
- [X] T712 [US2] Summary offers in `evidence_summary_screen.dart`:
  - "Run" or "Try again" per section, disabled while offline or while another attempt
    is pending;
  - await the pushed screen's result and attach it to the session;
  - the "AI analysed the edited text" note.
- [X] T713 [P] [US2] Widget tests in `test/widget/evidence/evidence_run_test.dart`:
  - the link confirmation shows only the addresses and sends nothing before confirm;
    cancel sends nothing;
  - confirm sends exactly the joined addresses, and the section becomes done;
  - the AI run via the consent step returns to the summary and the section becomes
    done; an edited text shows the note;
  - offline disables; the default `ConsentStep` mode still pushes `/report`.

## Phase 5: User Story 3, evidence-based recommendations (P2)

**Goal**: practical next steps, each naming its basis; independent verification always
present.

- [X] T714 [P] [US3] Unit tests in `test/unit/evidence/recommendations_test.dart`:
  - each trigger in research R7, with its basis;
  - verification always first;
  - nothing found gives the note;
  - no output contains safety wording (en and he lists).
- [X] T715 [US3] Implement `recommendationsFor(...)` in `lib/features/evidence/recommendations.dart` and render it in the summary (keys `evidence-recommendation-<n>`)

## Phase 6: User Story 4, honest unavailable states (P2)

- [X] T716 [US4] Map every `AppError` per research R6 in `evidence_adapters.dart`: reason text, and whether a retry is offered
- [X] T717 [P] [US4] Unit and widget tests for each error in `test/unit/evidence/evidence_adapters_test.dart`: not configured gives unavailable with no retry and no level; network gives unavailable with a retry that needs a new consent

## Phase 7: User Story 5, synthetic evidence labelled (development only) (P3)

- [X] T718 [US5] The harness renders a synthetic FR-26 section through `EvidenceSectionCard`, with `Provenance.synthetic` set, in `dev/scam_intel_harness/evidence_adapter.dart` and `harness_app.dart`. The app's `lib/` does not reference it
- [X] T719 [P] [US5] Harness test in `test/dev/scam_intel_harness_test.dart`: the synthetic label is shown in both languages; the hidden-capability invariants still pass

## Phase 8: Polish and verification

- [X] T720 Emulator flow test in `integration_test/evidence_summary_flow_test.dart` with stubbed APIs:
  - message, AI report, summary;
  - run the link check with consent, then done;
  - recommendations;
  - English and Hebrew;
  - leave, and nothing remains.
- [X] T721 Emulator manual run with screenshots (Hebrew and English). Run the live local Worker test (`integration_test/link_check_live_worker_test.dart`, empty AI key, metrics off). Run the app against the local Worker: AI unavailable (not configured), link check real
- [X] T722 Regression: `flutter analyze`; `flutter test`; the existing integration tests on the emulator; server tests only if a server file changed (none planned)
- [X] T723 Local commits (never the four regenerated platform files); no push

## Dependencies

- Phase 1 and Phase 2 come before every story.
- US1 comes before US2 (the run offers live on the summary).
- US3 and US4 need US1 (rendering) and can run in parallel with US2.
- US5 needs T706.
- Phase 8 comes last.

## Parallel examples

- T704, T709, T714 and T717 are test files in different paths.
- T710 and T711 touch different files.

## Implementation strategy

The MVP is US1: a read-only summary of results that already exist. Then US2 (offers and
consent), US3 and US4, US5, and the device verification.
