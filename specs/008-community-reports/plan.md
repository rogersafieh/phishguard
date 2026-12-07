# Implementation Plan: Community scam reports (foundation) and interface language

**Branch**: `008-community-reports` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/008-community-reports/spec.md`; PRD
Amendment 006 (FR-28, FR-29); constitution v2.6.0.

## Summary

Two slices on one branch.

1. **FR-29, interface language.** A Riverpod controller holds the language and stores
   only its code in `SharedPreferences`, which `main()` reads before the first frame.
   The app root takes its locale and direction from it. A bilingual app-bar button on
   S01 opens a radio-group sheet. Message fields take the direction of their content.
2. **FR-28, community reports (development only).**
   - A pure Dart domain in `lib/domain/community/`, with no Flutter, network or storage:
     a detector and sanitiser for personal details, a report record with provenance,
     fingerprints and similarity, duplicates and campaigns, abuse controls, a moderation
     state machine with three tiers, and an in-memory development queue.
   - A Flutter feature in `lib/features/community/`, reachable only when
     `kCommunityReportsDev` is true. That flag is `!kReleaseMode &&
     bool.fromEnvironment('COMMUNITY_REPORTS_DEV')`, so a release build cannot enable
     it.
   - The flow is one route with four steps: write, review, confirm, submitted. A second
     route is the moderation tool.

No server change, no new package, nothing persisted except the FR-29 language code.

## Technical Context

**Language/Version**: Dart 3 / Flutter 3.47 (stable, as pinned)
**Primary Dependencies**: existing only (flutter_riverpod 3, go_router 18,
shared_preferences, crypto, flutter_localizations); no new package
**Storage**: FR-29 language code in `SharedPreferences`. FR-28: none (memory only)
**Testing**: flutter_test (unit, widget, static invariants); integration_test on the
Android emulator (`emulator-5556`)
**Target Platform**: Android; Hebrew RTL primary, English LTR
**Project Type**: mobile app (Flutter client; server unchanged)
**Performance Goals**: detection and sanitisation of 2,000 characters under 50 ms on
the emulator. Grouping the development queue (under 100 reports) is synchronous.
**Constraints**:
- no network, persistence or AI in community code;
- the release build cannot enable FR-28;
- no tier change from counts;
- inert text everywhere, with no clickable links;
- NFR-08, NFR-09 and NFR-14.

**Scale/Scope**: about 10 domain files, 4 screens or dialogs, about 120 strings per
language, and 12 synthetic reports

## Constitution Check

| Principle | How the plan complies |
|---|---|
| I Traceability | FR-28, FR-29 (Amendment 006), US-09, S01, S07. Every task cites FR-28-xx or FR-29-xx |
| II Consent | A report starts only from the user's explicit choice. One unticked confirmation per report, naming the destination. Cancel returns with nothing queued. No automatic or check-triggered reporting |
| III Security | Report text, hosts and citations are plain `Text`; hosts are FSI…PDI-isolated; nothing is tappable. Report text is untrusted in the moderation tool too |
| IV No false certainty | Tiers are worded by their evidence. "Verified" is shown only with its citation and two reviewers. Counts never raise a tier, and there is no score. Community reports are absent from FR-02, FR-24 and FR-27 |
| V Hebrew-first, accessibility | ARB strings (he template, en). Bilingual language control. Word plus icon for every tier and status. Tests at 48 dp, 4.5:1 contrast and 200% text. Content-direction fields |
| VI Data minimisation | FR-29 stores one code. FR-28 stores nothing. The queue is in memory and dies with the process. Times are truncated to the hour. The reporter pseudonym is random and never the install token |
| VII Layers | A pure domain (`lib/domain/community`), presentation in `lib/features/community`. Static tests ban network, storage and Flutter imports in the domain |
| VIII Scope | FR-29 is in the MVP envelope. FR-28 is development-only behind `kCommunityReportsDev` (forced off in release). Static and widget tests prove it is absent without the flag. FR-25 and FR-26 are untouched |
| IX Verified | Unit, widget and static tests; emulator journeys in both languages with screenshots; full regression |

**Gate result: PASS** (no violation).

## Design decisions (details in [research.md](research.md))

1. **The detector is regex plus validators, not AI** (R1). It has check-digit validation
   for IDs, Luhn for cards and mod 97 for IBANs, and context windows for codes,
   accounts and plates. Overlaps resolve by priority.
2. **Placeholders are localised brackets** (R2), for example `[טלפון הוסר]` and
   `[phone removed]`. Normalisation for duplicates maps any bracket token to one symbol,
   so the language of the placeholders never affects grouping.
3. **Keepability is per category and per item** (R3). A link path with 5 or more digits
   or a token-like segment is never keepable.
4. **Similarity is Jaccard over word bigrams** of the normalised text (R4): digits
   become `#`, placeholders `§`, hosts lowercased, Hebrew points and punctuation
   removed. A score of 0.8 or more is a near duplicate; 0.5 or more joins a campaign.
5. **Campaigns are union-find components** (R5) over shared host, kept phone or e-mail,
   and similarity of 0.5 or more. Counts are distinct reporters per tier.
6. **Tiers come only from recorded decisions** (R6). The moderation state machine
   validates every transition; tier is a derived getter that no count is an input to.
7. **The development gate is a compile-time constant ANDed with `!kReleaseMode`** (R7).
   Routes and the home entry exist only under it. Widget tests inject `enabled: true`
   through a provider and a router parameter.
8. **The FR-29 store is read before `runApp`** (R8), so there is no flash of the wrong
   language. The picker is a `RadioGroup` with endonyms tagged by locale, and the change
   is announced in the new language.

## Project Structure

### Documentation (this feature)

```text
specs/008-community-reports/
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
lib/features/settings/
├── app_language.dart          # FR-29 enum, store, controller
└── language_picker.dart       # FR-29 button and sheet
lib/core/ui/content_direction.dart   # message text direction (NFR-14)
lib/domain/community/          # FR-28 pure domain
├── sensitive_info.dart        # categories, detector, validators
├── sanitiser.dart             # placeholders, keep set, residual check
├── report.dart                # CommunityReport, provenance, items, toJson, indicators
├── similarity.dart            # normalisation, fingerprint, Jaccard
├── campaigns.dart             # duplicates, union-find grouping, counts per tier
├── abuse.dart                 # rate limits, content checks, high-impact hold
├── moderation.dart            # statuses, decisions, citations, tiers
└── dev_queue.dart             # in-memory queue tying it together
lib/features/community/
├── community_dev_flag.dart    # kCommunityReportsDev + provider
├── community_providers.dart   # queue (empty by default), reporter pseudonym, clock
├── community_strings.dart     # localised words for the domain's enums
├── report_scam_screen.dart    # S07a-d, /community/report
├── trust_tier_badge.dart      # word + icon
├── moderation_screen.dart     # development tool, /community/moderation
└── moderation_detail.dart     # one report: provenance, decisions
dev/community/                 # outside lib/: never in a build of the app
├── synthetic_reports.dart     # synthetic seed (labelled)
└── main.dart                  # development entry point with the seeded queue
lib/app.dart, lib/main.dart, lib/features/home/home_screen.dart  # wiring
lib/l10n/app_he.arb, app_en.arb
test/unit/community/, test/widget/community/, test/unit/settings/, test/widget/settings/
integration_test/language_switch_flow_test.dart, integration_test/community_report_flow_test.dart
```

**Structure Decision**: the established `domain/<name>` (pure, statically policed, like
`scam_intel`) and `features/<name>` split. The development gate keeps the feature out of
release builds without a separate entry point, so the language switch and the app's own
widgets apply to it.

## Complexity Tracking

None.
