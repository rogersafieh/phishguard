---
description: "Tasks for Feature 009: official reference verification (FR-30, development only) and the NFR-14 display fix"
---

# Tasks: Official reference verification (foundation)

**Input**: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md),
[data-model.md](data-model.md), [contracts/ui-contract.md](contracts/ui-contract.md),
[quickstart.md](quickstart.md); PRD Amendment 007; constitution v2.7.0.

**Tests**: requested by the owner (unit, widget, emulator). Task IDs use T9xx.

**Gates**:
- **G-009-R** (release of FR-30's on-device part) is **not reachable** in this feature.
  It needs:
  - the owner to open each official destination by hand and record it;
  - a manual re-check of documented formats;
  - a wording review in both languages;
  - a TalkBack pass on a device;
  - the owner's recorded approval (Amendment 007 §D).
  Until then FR-30 exists only in development builds with the development flag.
- **G-009-V** (any verification integration, per organisation) is **not reachable**. It
  needs all five preconditions for that organisation (Amendment 007 §E). No adapter
  contacts any organisation.
- G9 (FR-25), G-006-5 (FR-26) and G-008-R (FR-28) are untouched.
- No push, merge, deployment or paid service.

## Phase 1: Display fix, setup and governance

- [X] T900 NFR-14: `isolateForDisplay` in `lib/core/utils/bidi.dart`, applied to the read-only FR-28 views only; tests in `test/unit/bidi_display_test.dart` (marks, round trip, balance, untrusted controls, laid-out glyph order) and `test/widget/community/report_flow_test.dart` (report unchanged) (FR-30-22)
- [X] T901 Governance: PRD Amendment 007, constitution v2.7.0 (VIII, the FR-30 constraint, FR-28 item 12 "no anonymity claim"), `docs/FUTURE_RESEARCH.md` FR-1 status
- [X] T902 Spec Kit artefacts in `specs/009-official-references/`

## Phase 2: Foundational domain (blocks every story)

- [ ] T903 [P] `lib/domain/references/reference.dart`: `OrganisationId`, `ReferenceKind`, `ExtractionCue`, `ReferenceCandidate` (FR-30-04)
- [ ] T904 [P] `lib/domain/references/formats.dart`: `FormatStandard`, `FormatResult` (matches, mismatch, no documented format), the S10 check digit and validator (FR-30-05 to -08; R2)
- [ ] T905 `lib/domain/references/extraction.dart`: the S10-shape extractor (spaced uppercase, contiguous any case) and the context extractor (cue phrase, value pattern, organisation gate, phone exclusion) (FR-30-01 to -03; R5)
- [ ] T906 [P] `lib/domain/references/destinations.dart`: `OfficialDestination`, `IdentificationRecord` (FR-30-15; R4)
- [ ] T907 [P] `lib/domain/references/verification.dart`: outcomes, `RecordProvenance`, `RecordStatus`, `ReferenceRecord`, `ReferenceVerifier`, `NoIntegrationVerifier` (FR-30-09, -12; R7)
- [ ] T908 `lib/domain/references/registry.dart`: `OrganisationProfile`, the Israel Post and Israel Police profiles, `findReferences` (dedupe, sort) (FR-30-11)
- [ ] T909 [P] Unit tests in `test/unit/references/`:
  - `s10_test.dart`: the documented examples, every single-digit change, the 10 and 11 cases;
  - `extraction_test.dart`: shapes, spacing, case, context gates, phones, amounts and dates excluded, dedupe, Hebrew prefixes, English;
  - `registry_test.dart`: destination invariants, `reverifyBy` not passed, kinds covered;
  - `verification_test.dart`: `NoIntegrationVerifier`.

## Phase 3: User Story 1, see the numbers (P1)

- [ ] T910 [US1] `lib/features/references/references_dev_flag.dart` (`kOfficialReferencesDev`, `officialReferencesEnabledProvider`) and `references_providers.dart` (registry, verifiers map defaulting to `NoIntegrationVerifier`, launcher) (FR-30-20)
- [ ] T911 [US1] `references_strings.dart` and `reference_state_row.dart`: a word plus an icon for each state, with merged semantics (FR-30-09, -10)
- [ ] T912 [US1] `find_references_screen.dart` (S08a, `/references`) and the shared findings list (FR-30-01, -10)
- [ ] T913 [US1] `references_evidence_card.dart` and its wiring into `evidence_summary_screen.dart` behind `!kReleaseMode && enabled`; the released sections, overview and recommendations are unchanged (FR-30-21)
- [ ] T914 [P] [US1] Strings (he, en) in `lib/l10n/app_he.arb`, `lib/l10n/app_en.arb`

## Phase 4: User Story 2, check it on the official site (P1)

- [ ] T915 [US2] `reference_detail_screen.dart` (S08b, `/references/detail`): the five states, both rules, the official address and its identification, the message's hosts (inert) with the same-domain or different-address note, copy, and the handoff confirmation (FR-30-15 to -18)
- [ ] T916 [US2] `official_site_launcher.dart`: a channel that passes the id only; a failure shows the address to type (FR-30-16)
- [ ] T917 [US2] `MainActivity.kt`: the `phishguard/official_site` channel, the id→URL map, refusal of unknown ids and non-debuggable builds, `ACTION_VIEW` with `CATEGORY_BROWSABLE` (FR-30-16; R6)

## Phase 5: User Story 3, development verification (P2)

- [ ] T918 [US3] `dev/references/mock_verifiers.dart` (synthetic verifiers: record, no record, outage) and `dev/references/main.dart` (development entry) (FR-30-14)
- [ ] T919 [US3] The check action in S08b: only when `offersCheck`, one tap one check, the synthetic banner, the outcome row (FR-30-13)

## Phase 6: User Story 4, home entry (P2), and wiring

- [ ] T920 [US4] Routes in `lib/app.dart` behind `officialReferences && !kReleaseMode`; the home development section `references-dev-entry` (FR-30-20)

## Phase 7: Tests, invariants, device

- [ ] T921 [P] Widget tests in `test/widget/references/`:
  - find, detail, states and rules;
  - a synthetic record never worded as verified, and an authorised record from a test verifier worded as state 5;
  - the handoff: confirm, cancel, failure, and the address equal to the listed one;
  - copy, and the summary card in both languages;
  - absence without the flag;
  - accessibility guidelines and 200 % text.
- [ ] T922 [P] Static invariants in `test/unit/references/invariants_test.dart`:
  - no network, storage, telemetry, logging or Flutter in the domain;
  - the channel only in the launcher, and the clipboard only in the detail screen;
  - gating;
  - `authorisedIntegration` confined, and absent from `dev/`;
  - `lib/` never imports `dev/`;
  - the Kotlin map equals the registry;
  - no anonymity claim in the ARB files.
- [ ] T923 Emulator journey `integration_test/reference_check_flow_test.dart`, Hebrew and English: home → find → detail → copy → handoff (recorded) → synthetic check (record, no record, outage) → evidence summary card. A final test opens the real handoff once and asserts the platform result; unknown ids are refused (SC-05)
- [ ] T924 Screenshots in `%LOCALAPPDATA%\phishguard-screenshots\009-official-references\` with README and SHA256SUMS, including a re-shot of the FR-28 confirm step after the display fix
- [ ] T925 Regression: `flutter analyze`, the full `flutter test`, and the earlier device journeys
- [ ] T926 Release-build check: an APK built with the define has none of FR-30's routes, keys or destinations in `libapp.so` (SC-06)

## Phase 8: Close

- [ ] T927 Mark tasks; record results in `quickstart.md`
- [ ] T928 Feature 010 integration checklist: `docs/FEATURE_010_BETA_CHECKLIST.md`

## Dependencies

T903–T908 block everything after them. T910–T914 block T915–T919. T917 blocks T923's
real handoff. T921–T926 follow implementation.

## Out of scope (needs G-009-R, G-009-V or its own amendment)

- Any request to Israel Post, Israel Police or any other organisation.
- A deeper official path that has not been confirmed (for example, a tracking page).
- Formats without a documented source.
- Persisting findings, history of checked numbers, or sharing them.
- Municipal fines, other couriers and other organisations (the registry allows them later).
