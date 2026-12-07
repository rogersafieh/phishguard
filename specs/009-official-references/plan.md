# Implementation Plan: Official reference verification (foundation)

**Branch**: `009-official-references` | **Date**: 2026-12-08 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/009-official-references/spec.md`; PRD
Amendment 007 (FR-30); constitution v2.7.0.

## Summary

Two slices on one branch.

1. **NFR-14 presentation fix** (done first, commit 91be7b5). `isolateForDisplay` wraps
   each link, with the placeholders attached to it, in a left-to-right isolate, and each
   placeholder in a first-strong isolate. It is used only in read-only, non-selectable
   views (the FR-28 confirm step and moderation tool). Stored, editable and selectable
   text is unchanged.
2. **FR-30, official reference verification (development only).**
   - **Domain:** a pure Dart domain in `lib/domain/references/`, with no Flutter, network,
     storage or AI. It holds:
     - extractors: the S10 shape, plus postal and fine context phrases gated on
       naming the organisation;
     - documented-format validators: UPU S10 only;
     - official destinations, each with its identification record;
     - verification outcomes, with record provenance;
     - the organisation registry;
     - `NoIntegrationVerifier`, the only verifier in the application.
   - **Feature:** a Flutter feature in `lib/features/references/`, reachable only when
     `kOfficialReferencesDev` is true. That flag is `!kReleaseMode &&
     bool.fromEnvironment('OFFICIAL_REFERENCES_DEV')`.
     - **Screens:** S08a (find), S08b (detail: the five states, official address, the
       message's link hosts, copy, handoff, and a check when a development verifier is
       installed), and a development section card in S03b.
   - **Handoff:** a method channel `phishguard/official_site` whose Android side knows
     the destinations by id and refuses anything else. It is also refused in
     non-debuggable builds.
   - **Mocks:** synthetic verifiers in `dev/references/`, outside `lib/`, with a
     development entry point.

No server change, no new package, nothing persisted.

## Technical Context

**Language/Version**: Dart 3 / Flutter 3.47 (stable, as pinned); Kotlin for the Android
host (existing `MainActivity`)
**Primary Dependencies**: existing only (flutter_riverpod 3, go_router 18,
flutter_localizations). No `url_launcher`: the handoff is a small platform channel (R6)
**Storage**: none
**Testing**: flutter_test (unit, widget, static invariants, a Kotlin-vs-Dart destination
consistency test); integration_test on the Android emulator (`emulator-5556`)
**Target Platform**: Android; Hebrew RTL primary, English LTR
**Project Type**: mobile app (Flutter client; server unchanged)
**Performance Goals**: extraction and format checks on 5,000 characters under 20 ms on
the emulator (synchronous, in the build of the screen)
**Constraints**:
- no network, persistence, logging or AI in reference code;
- no format without a documented source;
- the release build cannot enable FR-30, and the platform side refuses the handoff in
  non-debuggable builds;
- the message's links stay inert;
- NFR-08, NFR-09 and NFR-14.

**Scale/Scope**: about 6 domain files, 3 feature screens or cards, about 75 strings per
language, 2 organisations, and 3 synthetic verifier scenarios per organisation

## Constitution Check

| Principle | How the plan complies |
|---|---|
| I Traceability | FR-30 (Amendment 007), US-10, S08a, S08b, S03b. Every task cites FR-30-xx |
| II Consent / user action | Extraction runs on text the user placed in the app. Copy, handoff and check each need an explicit tap; the handoff has a confirmation naming the destination. Nothing is transmitted |
| III Security | The message's hosts are inert, bidi-isolated text. The handoff takes a destination **id**, and the Android side resolves the id against its own list, so no message-derived address can be opened, even by mistake. Nothing is appended to the address |
| IV No false certainty | Five separate states, each a word plus an icon. Both rules on every surface. A synthetic record is never worded as verified. No level, score or verdict; the FR-27 released sections and recommendations are unchanged |
| V Hebrew-first, accessibility | ARB strings (he template, en). Values isolated (FSI…PDI). Tap targets, labels and contrast are checked by tests, plus 200 % text |
| VI Data minimisation | Nothing stored. Findings live in the screen's build and route `extra`. The number is copied only on request |
| VII Layers | A pure domain, statically policed (no Flutter, network, storage, telemetry). The channel is confined to one feature file, and the clipboard to the detail screen |
| VIII Scope | FR-30 is development-only behind `kOfficialReferencesDev` (forced off in release), until G-009-R. Mocks live in `dev/`. FR-25, FR-26 and FR-28 are untouched (G9, G-006-5, G-008-R) |
| IX Verified | Unit, widget and static tests; emulator journeys in both languages with screenshots; a release-build string check; full regression |
| Network-verification clause | No adapter contacts an organisation. `NoIntegrationVerifier` is the only one in `lib/`. A real adapter is G-009-V with all five preconditions per organisation |

**Gate result: PASS** (no violation). Re-checked after Phase 1 design: PASS. The
channel is new platform code, but it only opens a fixed, listed address on the user's
confirmation, and it sends nothing.

## Design decisions (details in [research.md](research.md))

1. **S10 is the only documented format** (R2). It checks the structure and the check
   digit (weights 8 6 4 2 3 5 9 7, mod 11, 10→0, 11→5). The country code is not checked
   against a list.
2. **No format for police fines or Israel Post domestic numbers** (R3). They are found
   only by context, and their result is "no documented format".
3. **Context gating** (R5). A fine number is listed only next to a fine or report word
   **and** when the text names the police or traffic. A non-S10 postal number is listed
   only next to a tracking phrase **and** when the text names Israel Post. Phone-shaped
   values are excluded.
4. **Destinations: home or service page only, identified, not opened** (R4). These are
   `https://www.israelpost.co.il/` and `https://www.gov.il/he/service/police_fine_payment`.
   Both sites refuse automated reading (HTTP 403), so each record says "not opened by the
   project" and G-009-R requires the owner to open it by hand.
5. **Verifiers are per organisation, injected** (R7). The application's map holds only
   `NoIntegrationVerifier`, which offers no check. The development entry point overrides
   it with synthetic verifiers. The UI labels a result synthetic if the verifier **or**
   the record says synthetic.
6. **The handoff is a platform channel taking an id** (R6). The Android side holds the
   id→URL map. It refuses unknown ids and non-debuggable builds, and opens `ACTION_VIEW`
   with `CATEGORY_BROWSABLE`. A Dart test parses `MainActivity.kt` and asserts its map
   equals the registry.
7. **Evidence summary**: a separate development card after the released sections (R8).
   It does not change `EvidenceSummary.sections`, the overview or the recommendations.
8. **Display-only isolation for links and placeholders** (R1, done).

## Project Structure

### Documentation (this feature)

```text
specs/009-official-references/
├── spec.md
├── plan.md            # this file
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/ui-contract.md
├── checklists/requirements.md
└── tasks.md
```

### Source Code (repository root)

```text
lib/core/utils/bidi.dart                # isolateForDisplay (NFR-14, done)
lib/domain/references/                  # FR-30 pure domain
├── reference.dart                      # ids, kinds, cues, ReferenceCandidate
├── formats.dart                        # FormatResult, FormatStandard, S10 validator
├── extraction.dart                     # extractors (S10 shape, context phrases)
├── destinations.dart                   # OfficialDestination, IdentificationRecord
├── verification.dart                   # outcomes, provenance, verifier, NoIntegrationVerifier
└── registry.dart                       # OrganisationProfile, the registry, findReferences
lib/features/references/
├── references_dev_flag.dart            # kOfficialReferencesDev + provider
├── references_providers.dart           # registry, verifiers, launcher providers
├── references_strings.dart             # localised words for the domain's enums
├── reference_state_row.dart            # word + icon rows for the five states
├── official_site_launcher.dart         # the method channel (only file using it)
├── find_references_screen.dart         # S08a, /references
├── reference_detail_screen.dart        # S08b, /references/detail
└── references_evidence_card.dart       # S03b development section
android/app/src/main/kotlin/.../MainActivity.kt   # phishguard/official_site channel
dev/references/
├── mock_verifiers.dart                 # synthetic verifiers (labelled)
└── main.dart                           # development entry with the mocks
lib/app.dart, lib/features/home/home_screen.dart,
lib/features/evidence/evidence_summary_screen.dart    # wiring
lib/l10n/app_he.arb, app_en.arb
test/unit/references/, test/widget/references/
integration_test/reference_check_flow_test.dart
```

**Structure Decision**: the established `domain/<name>` and `features/<name>` split, with
development data in `dev/`, as for 006 and 008.

## Complexity Tracking

| Item | Why needed | Simpler alternative rejected because |
|---|---|---|
| A platform channel for the handoff | The Android side's own allowlist makes "never the message's URL" hold even if Dart code is wrong | `url_launcher` opens any string it is given, and is a new dependency (Constitution: packages only for a concrete need) |
