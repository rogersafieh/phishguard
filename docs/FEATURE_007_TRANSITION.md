# Feature 007 transition: Evidence-Based Security Reports

**Status, 2026-12-07.** Superseded. Feature 007 was authorised (PRD Amendment 005, FR-27)
and built on branch `007-evidence-summary`; see `specs/007-evidence-summary/`. The screen
is titled "What the checks found", not a report (Constitution IV). This note is kept as
the preparation record.

Owner's intent: unify the detection evidence PhishGuard already produces into one useful
report for the user.

## 1. Evidence the app can already produce

| Source | Requirement (feature) | What it returns (type) | Verdict? | Where it runs | State |
|---|---|---|---|---|---|
| AI message analysis | FR-02 (001) | `RiskReport` (`lib/domain/analysis/risk_report.dart`): `riskLevel` low/medium/high/unknown, reasons, recommended actions, limitations, inert URL findings, model and policy versions | **Yes**, categorical, never "safe" (Principle IV) | Project server, then the AI provider; explicit consent per send (FR-04) | Implemented and tested on device with a stubbed API. **Not deployed**; no real provider key used |
| Structural link check | FR-24 (003, 004) | `UrlCheckResult` (`lib/domain/urlcheck/url_check_result.dart`): per-URL findings typed by `UrlEvidenceKind` (observation, suspicious indicator, attribution, limitation, unknown; `verifiedMalicious` reserved) | **No risk level by design** (Amendment 002) | Project server, no AI; consent per send | Implemented (004: 44 of 46 tasks). **Not deployed** |
| Threat-intelligence match | FR-25 (005) | Hostname extraction on the device (ada, `lib/domain/intel/hostname/`); the list match runs on the server | List match, with its source | Project server; consent | Partial (22 of 47). Real feeds are authorised for **local staging only**; G2b, G3b and G7 to G9 not reachable; **no production enablement** |
| Documented scam patterns | FR-26 (006) | `ScamCheckOutcome` (`lib/domain/scam_intel/types.dart`): tier A and B findings with text-only citations, limitations, pack date | **No risk level** (FR-26-04) | **On the device**, no network | Engine done and reviewed on synthetic rules; standard Unicode normalisation (T651). **Hidden** (FR-26-18); **no admitted rule**; commercial reuse of sources not granted |

## 2. What that means for a unified report

1. **Each source keeps its own voice.** Only FR-02 produces a level. FR-24 and FR-26 are
   forbidden one by their amendments, so a combined score or "overall verdict" would
   contradict Principle IV and Amendments 002 and 004. The safe shape is one report made of
   **independent evidence sections**. Each section shows its method, its source, its
   limitations and the time of the check. Deterministic evidence never raises, lowers or
   restates the AI level.
2. **A source that did not run is shown as "not checked", with the reason**: no consent, not
   deployed, gated, offline, or hidden. Silence is not a clean result (the rule FR-24 and
   FR-26 already follow).
3. **Consent stays per transmission.** One user action may not bundle consent for several
   server sends (FR-04). The on-device FR-26 section needs no consent, but it stays absent
   until G-006-5.
4. **Reuse, don't rebuild.** Use the existing renderers: the report screen and
   `risk_level_badge`, the link-check `evidence_strings`, and the FR-26 result-view patterns
   proven in the harness (tier by word and icon, plain-text citations, RTL, 200% text).

## 3. Buildable now, without any external party

- A domain model for one report: a sealed `EvidenceSection` (AI assessment, link
  structure, threat intelligence, documented patterns, not checked). Add adapters from
  `RiskReport`, `UrlCheckResult` and `ScamCheckOutcome`, with unit tests.
- The report screen composed from those sections, in Hebrew RTL and English, with widget
  tests and an on-device test using stubbed APIs (the same pattern as the 001 integration
  tests).
- The FR-26 section wired to the **synthetic** pack in tests only. It stays hidden in the
  app (FR-26-18), and synthetic findings never appear as real intelligence.

## 4. Decisions the owner must make before `/speckit-specify`

1. **Traceability:** every feature so far has had a PRD amendment. Feature 007 needs
   Amendment 005 with a new requirement (FR-27) stating what the report may and may not say.
2. **Recommendation: no combined verdict.** Confirm that the report never merges sources into
   one score or level.
3. **Trigger:** is the report built from checks the user has already run, or does it offer to
   run the missing ones, each behind its own consent?
4. **Persistence:** history and saved reports are out of scope today; keep it that way for
   Feature 007?

## 5. Blockers carried over (none blocks starting Feature 007)

- **Deployment:** nothing is deployed, and production server deployment is not authorised.
  On-device tests use stubbed APIs.
- **FR-25:** production gates are unreachable under local-first.
- **FR-26:** no admitted rule (reuse permission pending), and G-006-2 to G-006-5 are pending.
- **Device measurements:** physical-device timing (T652) has not been done; only emulator
  figures exist.
