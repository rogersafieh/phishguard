# G-006-2 record: engine review of the Feature 006 engine (synthetic only)

**Recorded 2026-12-07, on the owner's instruction** ("verify and record the outstanding
G-006-2 engineering review conditions; do not clear unrelated production or genuine-rule
admission gates"). Each condition below was re-verified on the committed engine of branch
`006-israeli-scam-intelligence` before this record was written.

## 1. What G-006-2 is, and is not

**Is:** the engineering review of the engine as built and tested on **synthetic** rules
only. The engine covers the normaliser, the extractors, the matcher with clause scoping,
the pack loader and its validation, the incomplete and unavailable outcomes, and the clock
design. It is approved as the base that later rule admission would use.

**Is not:** admission of any rule (G-006-3); dataset separation or thresholds (G-006-4);
release or exposure of FR-26 in any user surface (G-006-5); any ownership record
(G-006-6). It is also not a reuse permission for any source, and not the physical-device
measurement (T652), which stays a **release** requirement. FR-26 stays **hidden**.

## 2. Conditions and their verification (2026-12-07)

| Condition (packet §1, §5 and §7) | Verified by | Result |
|---|---|---|
| Normaliser is standards-compliant (T651 was a release blocker in the packet) | UAX #15 NFD/NFC/NFKD/NFKC plus full case folding from generated UCD 15.0.0 tables (commit `dafd98c`). Conformance over more than 8,000 generated vectors. Idempotence and NFKC closure over every scalar value. `generate_unicode_tables.py --check` | **Met**: 59 + 13 tests pass; tables current |
| Extractors: the link host comes from the app's own WHATWG parser, not only the test stand-in (packet limitation 3) | `integration_test/scam_intel_harness_device_test.dart` on the Android emulator: ada loaded; tier A matched through the native parser | **Met**: 5 of 5 pass on the emulator. Phone and feature extractors: 25 tests |
| Matcher, including clause scoping and quotation masking (§3.2) | `engine_test` 72, `clause_test` 31, `proposals_test` 51. Mutation checks recorded in the packet §6. The 2026-12-07 fix stops an absent structural feature from being reported as matched (commit `3cb80f9`, with a test that failed before it) | **Met** |
| Pack loader and strict validation; an unavailable or incomplete outcome, never an ordinary "no match" | `pack_test` 56 | **Met** |
| Clock design and the corrected rollback statement (§3.1) | Engine library comment, plan §5a, and the three-process test in `engine_test` | **Met** (rollback limit documented, not removed) |
| Hidden capability: no screen, route or asset in the app reaches the engine; no `dart:io`, no logging | `invariants_test` 15 | **Met** |
| Static analysis | `flutter analyze` on the whole project | **Met**: no issues |
| Bounded work and timing | Bounded-work tests in the packet §6. Emulator figure (labelled, not the reference device): median 2.63 ms, p95 4.27 ms for 2,000 characters against 300 ms | **Met for the engine**. The physical device (T652) stays open as a release requirement |

Totals: 323 engine tests in 9 files, all passing (`clause` 31, `engine` 72, `features` 25,
`invariants` 15, `normalise` 59, `pack` 56, `proposals` 51, `timing_probe` 1,
`unicode_normalisation` 13).

## 3. Carried forward, not conditions of this gate

- T652: physical reference-device timing (release, G-006-5).
- T654: native-speaker review of proposed phrases (admission, G-006-3).
- T656 and T658: byte-exact archives and a reuse basis for sources (admission).
- T616: wording module for a user surface (release).
- Display text for lexicons and campaigns in a real pack. The development harness now
  shows names, never ids. A genuine pack will need display text in its schema before
  any user surface uses it (with T631).
- Packet limitation 8, the provisional 1,024-character token limit, and limitation 9,
  heuristic clause segmentation: accepted as documented limits that favour fewer false
  positives.
