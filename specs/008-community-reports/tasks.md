---
description: "Tasks for Feature 008: community scam reports (FR-28, development only) and interface language (FR-29)"
---

# Tasks: Community scam reports (foundation) and interface language

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/ui-contract.md](contracts/ui-contract.md),
[quickstart.md](quickstart.md); PRD Amendment 006; constitution v2.6.0.

**Tests**: requested by the owner (unit, widget, emulator). Task IDs use T8xx.

**Gates**:
- **G-008-R** (release of FR-28) is **not reachable** in this feature. It needs a
  privacy review (DPIA), a security review, a legal review, a moderation plan, a hosting
  decision, and the owner's recorded approval for real collection, external submission,
  hosted storage and production deployment (Amendment 006 §D). Until then FR-28 exists
  only in development builds with the development flag.
- FR-25 (G9) and FR-26 (G-006-5) are untouched.
- No push, merge, deployment or paid service.

## Phase 1: Setup and governance

- [X] T800 Governance: PRD Amendment 006 (`docs/PRD_AMENDMENT_006_community_reports.md`) and constitution v2.6.0 (Principles II and VIII, the "Community scam reports (FR-28)" constraint, the storage clause, the Sync Impact Report)
- [X] T801 Spec Kit artefacts in `specs/008-community-reports/`

## Phase 2: User Story 1, interface language (FR-29, P1)

**Goal**: Hebrew by default; switch to English and back; layout follows; survives restarts.

- [X] T802 [US1] `AppLanguage`, `LanguagePreferenceStore` and `AppLanguageController` in `lib/features/settings/app_language.dart` (FR-29-01, -04)
- [X] T803 [US1] `LanguageButton` and the `RadioGroup` sheet in `lib/features/settings/language_picker.dart`: bilingual tooltip, endonyms tagged by locale, selection exposed, announcement in the new language (FR-29-02)
- [X] T804 [US1] Wire the locale and direction into `lib/app.dart`, read the store before `runApp` in `lib/main.dart`, and add the button to `lib/features/home/home_screen.dart` (FR-29-03)
- [X] T805 [US1] `contentDirection()` in `lib/core/ui/content_direction.dart`, used by the input, consent and view-text fields (FR-29-05, NFR-14)
- [X] T806 [P] [US1] Strings (he, en) in `lib/l10n/app_he.arb`, `lib/l10n/app_en.arb`
- [X] T807 [P] [US1] Tests:
  - unit: `test/unit/settings/app_language_test.dart`, `test/unit/content_direction_test.dart`;
  - widget: `test/widget/settings/language_switch_test.dart`, covering RTL and LTR,
    restart, stored keys, guidelines in both languages, radio semantics, endonym
    locales, 200% text, and message direction.
- [X] T808 [US1] Emulator test `integration_test/language_switch_flow_test.dart` (real preferences, restart, screenshots)

## Phase 3: Foundational domain for FR-28

- [X] T810 [P] `lib/domain/community/sensitive_info.dart`: categories; the detector with check-digit, Luhn and mod-97 validators; context windows; overlap priority; per-item keepability (FR-28-03, -04; research R1, R3)
- [X] T811 [P] `lib/domain/community/sanitiser.dart`: localised placeholders by callback; the keep set; removal counts; `residualIssues` (FR-28-05, -06; R2, R3)
- [X] T812 [P] Indicators: hosts from the approved text, and kept phones and e-mails, with provenance (FR-28-08, -09). Built as `extractIndicators` in `report.dart`, not a separate `indicators.dart`
- [X] T813 `lib/domain/community/report.dart`: `CommunityReport`, `Provenance`, `ReportItem`, `ConsentRecord`, hour truncation, `toJson` (FR-28-08, -09)
- [X] T814 [P] `lib/domain/community/similarity.dart`: normalisation, SHA-256 fingerprint, word-bigram Jaccard (FR-28-12; R4)
- [X] T815 `lib/domain/community/moderation.dart`: statuses, decisions, reasons, citations, transition validation, derived tier (FR-28-10, -11; R6)
- [X] T816 `lib/domain/community/campaigns.dart`: duplicates and union-find campaigns with distinct reporters per tier (FR-28-12, -13; R5)
- [X] T817 `lib/domain/community/abuse.dart`: rate limits, content checks, high-impact hold, burst flag (FR-28-14)
- [X] T818 `lib/domain/community/dev_queue.dart`: in-memory queue (submit, withdraw, decide, campaigns), with no I/O (FR-28-15, -17)
- [X] T819 [P] Unit tests in `test/unit/community/`:
  - each detector category, positive and negative; validators; overlap;
  - keepability; the sanitiser and residual scan;
  - indicators; report JSON (no removed value, no forbidden field, hour precision);
  - similarity thresholds on the synthetic pairs; campaigns and counts;
  - abuse limits; the moderation transitions (same reviewer refused, citation
    required, counts never change tiers);
  - the queue; the synthetic set (SC-01).
- [X] T820 [P] Static invariants in `test/unit/community/invariants_test.dart`:
  - no network, storage, AI, logging or Flutter import in the domain;
  - no network or storage import in the feature;
  - the flag is ANDed with `!kReleaseMode`;
  - no file outside the community folders imports them, except `app.dart` and
    `home_screen.dart` (FR-28-01, -17, -18).

## Phase 4: User Stories 2 and 3, report a scam (P1)

- [X] T821 [US2] `lib/features/community/community_dev_flag.dart` and `community_providers.dart`: the flag and its provider; the queue (seeded with synthetic reports); the reporter pseudonym; the clock (FR-28-01)
- [X] T822 [US2] `lib/features/community/trust_tier_badge.dart`: word plus icon for each tier, and held or rejected statuses (FR-28-10)
- [X] T823 [US2] [US3] `lib/features/community/report_scam_screen.dart` (`/community/report`), with four steps:
  - **write:** text with content direction, channel, claimed sender, received window;
  - **review:** editable sanitised text, removals, keep switches, residual block,
    reset, structured preview, "never included", the limitation;
  - **confirm:** destination, exact report, unticked box, cancel;
  - **submitted:** tier, duplicate note, withdraw, refusal reasons.

  (FR-28-02, -05, -06, -07, -15)
- [X] T824 [US2] Routes in `lib/app.dart` (`createAppRouter(communityReports:)`), and the development entry on `lib/features/home/home_screen.dart`, both behind the flag (FR-28-01)
- [X] T825 [P] [US2] Strings (he, en) for S07 and the moderation tool in the ARB files (FR-28-19)
- [X] T826 [P] [US2] [US3] Widget tests in `test/widget/community/report_flow_test.dart`:
  - the full flow in both languages;
  - refusal scenarios (SC-02);
  - the keep switches and frozen edits;
  - the residual block;
  - withdraw;
  - no removed value rendered after the write step;
  - guidelines and 200% text;
  - the entry hidden without the flag.

## Phase 5: User Story 4, moderation (P2)

- [X] T827 [US4] Synthetic reports: 12, all labelled, reserved domains, designed campaigns (FR-28-16). Built in `dev/community/synthetic_reports.dart`, outside `lib/`, with the entry point `dev/community/main.dart` (research R7 update)
- [X] T828 [US4] `lib/features/community/moderation_screen.dart` and `moderation_detail.dart`:
  - reviewer selector; campaigns with per-tier distinct-reporter counts and flags;
  - report detail with items and provenance, duplicates and history;
  - review, verify (citation form) and reject dialogs; the synthetic label
  (FR-28-10 to -13)
- [X] T829 [P] [US4] Widget tests in `test/widget/community/moderation_test.dart`: grouping and counts, review then verify by the other reviewer, same-reviewer refusal, reject, synthetic labels, tier word and icon, both languages, guidelines

## Phase 6: Polish and verification

- [X] T830 Emulator journey `integration_test/community_report_flow_test.dart` (flag on): Hebrew and English; write, review (keep a phone), edit, cancel, confirm, submit; moderation review and verify; withdraw; screenshots
- [X] T831 Regression: `flutter analyze`; `flutter test`; the existing emulator tests (005 hostname vectors, 006 harness, 007 evidence flow, paste-to-report, link check). Result: analyze clean; 1,056 tests; 40 device tests plus the 2 FR-28 journeys; release APK free of FR-28 code (quickstart)
- [X] T832 Local commits (never the four regenerated platform files); no push

## Dependencies

- Phase 2 is independent of Phases 3 to 5.
- T810 to T818 come before T821 onward. T813 needs T810 to T812. T816 needs T814 and
  T815. T818 needs all of them.
- T823 needs T821 and T822. T828 needs T827.
- Phase 6 comes last.

## Out of scope (needs G-008-R or its own amendment)

- Any network destination, server endpoint or hosted storage.
- Persisting reports.
- Real or imported community data.
- Showing community information in checks, the FR-22 alert feed, or FR-26 rules.
- Accounts for reviewers.
