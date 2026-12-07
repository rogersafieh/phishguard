# Implementation Plan: Evidence-based summary of checks

**Branch**: `007-evidence-summary` | **Date**: 2026-12-07 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/007-evidence-summary/spec.md`; PRD Amendment
005 (FR-27); constitution v2.5.0.

## Summary

Add the screen S03b, "What the checks found" (`/evidence`). It is opened from the AI
report (S03) and from the link-check findings, and builds a view model from results the
app already holds in memory:

- the AI analysis attempt (`AnalysisService`);
- the link-check attempt (`UrlCheckService`).

Pure adapters turn each into a **check section**: status, classified evidence,
provenance, limitations and scope. A pure **recommendation** function derives the next
steps, each with its basis. Missing checks run from the summary through their own
consent:

- **AI analysis:** the existing consent step, in a "return to the summary" mode.
- **Link check:** a new confirmation screen that sends only the web addresses found in
  the text.

No server change, no new package, nothing persisted.

## Technical Context

**Language/Version**: Dart 3 / Flutter (stable, as pinned by the project)
**Primary Dependencies**: flutter_riverpod 3, go_router 18, flutter_localizations / ARB
(existing); no new package
**Storage**: none (memory only; the summary's state lives in its screen's `State`)
**Testing**: flutter_test (unit, widget), integration_test on the Android emulator
(stubbed APIs; plus the existing live local Worker test)
**Target Platform**: Android (Hebrew RTL primary, English)
**Project Type**: mobile app (Flutter client; server unchanged)
**Performance Goals**: the summary builds synchronously from in-memory results (no I/O)
**Constraints**:
- no combined verdict;
- one consent per transmission;
- inert URLs, wrapped in bidi isolates;
- NFR-08 and NFR-09;
- FR-25 and FR-26 absent from the app.

**Scale/Scope**: two released checks; one new screen, one new confirmation screen, about
60 strings per language

## Constitution Check

| Principle | How the plan complies |
|---|---|
| I Traceability | FR-27 (Amendment 005), S03b, US-01. Every task cites FR-27-xx |
| II Consent | Each run has its own confirmation, with a fresh single-use `ConsentDecision`, and shows exactly what is sent. The link run sends the addresses only. Nothing is sent from `initState` or navigation |
| III Security | Hosts and URLs are plain `Text` in an FSI…PDI isolate, never tappable. AI output is already schema-validated upstream |
| IV No false certainty | The level appears only in the AI section, labelled as the AI's. There is no combined verdict, and the title is not "report" (`דוח`). "Not performed" and "unavailable" are never clean results |
| V Hebrew-first, accessibility | ARB strings (he template, en). Word plus icon for every status and class. 200% text test. Semantics labels |
| VI Data minimisation | No persistence. The summary state is widget-local and disposed when the screen leaves the stack |
| VII Layers | View-model adapters and recommendations are pure functions in `features/evidence/`. Services are unchanged apart from carrying the sent text in memory |
| VIII Scope | FR-27 is a `Should` in the envelope (v2.5.0). FR-25 and FR-26 are not referenced in `lib/` |
| IX Verified | Unit, widget and emulator tests; regression suite; screenshots |

**Gate result: PASS** (no violation, nothing to justify).

## Design decisions (details in [research.md](research.md))

1. **View model with localised text.** The adapters take `AppLocalizations` and return
   display-ready sections. This reuses `evidenceText`, the failure strings and the risk
   wording, and is unit-testable with `lookupAppLocalizations`.
2. **Session state in the screen, results matched by request id.** The summary keeps
   the subject text and the request ids of the attempts that belong to it. A result
   from another text can never be shown, and leaving the screen clears everything.
3. **Consent screens return a value.** `context.push<T>()` returns a `RunStarted`
   record (request id, what was sent), so no global session provider is needed.
4. **The link check runs on the addresses only**, extracted locally (`extractUrls`) and
   joined by newlines, up to the 2,048-character limit. Omitted addresses are counted
   and stated.
5. **The AI run reuses `ConsentStep`** in a `returnTo=evidence` mode: same preview, same
   editability, same guards. It pops back with the sent text, so the summary can say
   when the AI analysed an edited text.
6. **A reusable section widget** (`EvidenceSectionCard`) renders any `CheckSection`. The
   development harness uses it for a synthetic FR-26 section, labelled synthetic.

## Project Structure

### Documentation (this feature)

```text
specs/007-evidence-summary/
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
lib/features/evidence/
├── evidence_model.dart          # CheckKind, CheckStatus, EvidenceClass, EvidenceItem,
│                                # EvidenceGroup, Provenance, CheckSection, Recommendation
├── evidence_adapters.dart       # AI and link inputs -> CheckSection (pure)
├── recommendations.dart         # evidence -> Recommendation list (pure)
├── evidence_section_card.dart   # renders one CheckSection (reused by the harness)
├── evidence_summary_screen.dart # S03b, the /evidence route
└── link_run_consent_screen.dart # /evidence/link-consent
lib/features/input/consent_step.dart        # + returnTo=evidence mode
lib/features/report/report_screen.dart      # + "See all the evidence"
lib/features/linkcheck/link_result_screen.dart  # + "See all the evidence"
lib/domain/urlcheck/url_check_service.dart  # + attempt keeps the sent text (memory)
lib/app.dart                                # + routes
lib/l10n/app_he.arb, app_en.arb             # + strings
dev/scam_intel_harness/                     # + synthetic FR-26 section via the card
test/unit/evidence/, test/widget/evidence/, integration_test/evidence_summary_flow_test.dart
```

**Structure Decision**: a new feature folder, following the existing `features/<name>/`
layout. Domain and data layers are untouched except for one in-memory field on
`UrlCheckAttempt`.

## Complexity Tracking

None.
