# Implementation Plan: Israeli Scam Intelligence (FR-26)

**Milestone:** 006 · **Strategic feature:** 3 · **Date:** 2026-11-25 · **Revised:** 2026-11-26
**Spec:** [spec.md](spec.md) · **Status:** effective for **local engine
implementation and synthetic testing** (G-006-1). Shipping or exposing FR-26 needs
G-006-5.

## 1. Summary

A deterministic Dart engine on the device reads the text in the input field,
normalises it, extracts features, and evaluates a **bundled, versioned, cited rule
pack**. Findings come in two tiers (A and B); tier C is reserved. Every pack state
other than "valid with at least one applicable rule" is an explicit unavailable
state or coverage limitation, never an ordinary no-match. No server, no network,
no AI, no storage, no telemetry. The engine is **hidden**: no public surface
reaches it before G-006-5.

## 2. Technical context

| Item | Decision | Why |
|---|---|---|
| Language and layer | Dart. `lib/domain/scam_intel/` (pure engine), `lib/data/scam_intel/` (pack loading and integrity). **No presentation code** in this phase | Constitution VII layering; FR-26-18 |
| Rule pack | JSON, schema-validated; SHA-256 of the raw bytes checked at load against a constant compiled into the app (the loader takes the expected hash as an argument). **This establishes INTEGRITY only** (the bytes are exactly the pack this build shipped with). **It does not authenticate a publisher**: a checksum is not a signature. Authenticity rests on the pack shipping inside the signed app build; a downloaded or side-loaded pack would need a real signature scheme and its own amendment | No network precondition, simplest integrity |
| Server | **None** | Nothing leaves the device |
| Dependencies | **No new package.** `crypto` 3.0.8 (already pinned and resolved) moves from `dev_dependencies` to `dependencies` for the pack's SHA-256: **approved by the owner, round 14; no custom SHA-256 is to be written**. Unicode handling: see §3 (a documented subset is accepted for synthetic development only) | Determinism, testability |
| Reuse | `lib/domain/intel/hostname/extract.dart` (`extractLinks`) and the `WhatwgHostParser` interface, **unmodified** | FR-26-11; no new URL parsing |
| Tests | Dart unit tests with synthetic fixtures only (under `test/unit/scam_intel/`, never bundled) | Constitution VII |
| Performance | 300 ms target for 2,000 characters, **measured on the reference device** (desktop timings are not that measurement) | Constitution IX |

### Engine bounds (approved by the owner, round 14, as provisional limits; all constants, all tested)

Input bound 20,000 UTF-16 code units (a longer message is truncated and a coverage
limitation says so; the app's own field limit is lower); at most 64 link candidates
and 64 phone candidates examined; pack bounds of 500 rules, 20 conditions per
rule, 200 characters per phrase, 2,000 entries per lexicon and 2 MB per pack. A
pack beyond a bound is invalid. All scans are linear and use no backtracking
patterns. **Exceeding an extraction or processing bound is never a silent
no-match:** input beyond 20,000 code units, more than 64 link candidates, more
than 64 phone-number runs and any token clamped to 1,024 characters each make
the analysis **incomplete** (§5).

## 3. Normalisation (one pipeline, for rules and input)

Applied to a **copy** for matching; the displayed text is never altered (NFR-14).

**Standard normalisation (T651, done 2026-12-07).** The round 14 subset is replaced by
**standard Unicode NFKC and full case folding**, implemented over tables **generated from
the Unicode Character Database** (version recorded in the generated file; currently
15.0.0, via CPython's `unicodedata`) by `tool/scam_intel/generate_unicode_tables.py`.
No mapping is handwritten; `--check` proves the committed tables are the generator's
output, and conformance is tested against CPython's independent normaliser. The Unicode
data is under the Unicode License V3 (`lib/domain/scam_intel/LICENSE-UNICODE.txt`; to
be carried into the app's licence notices if the capability ever ships). Steps 2 to 7
below are this project's own **listed rules**, applied around NFKC; they are not
normalisation mappings.

**Two pipelines, kept apart (owner, round 14).** The folding below is for
**natural language** (phrases, lexicons, amounts, language detection) only.
**Identifiers are not natural language**: hostnames come from the ORIGINAL text and
go to the Feature 005 link extraction and the standards-based host parser
unmodified; phone numbers get only digit-system, space and dash folding. An
invisible or bidirectional character **inside** an identifier is kept and breaks it,
so natural-language folding can never turn two distinct hostnames or numbers into a
false exact match (a conservative choice: an identifier interrupted by an invisible
character does not match). Cross-script confusables are never part of exact matching;
any lookalike **observation** would be a separate, non-matching signal (FR-24's
domain).

1. **Compatibility folding: standard NFKC** (generated tables), applied after step 2
   so an invisible character can neither block composition nor split a word. Unicode
   whitespace (including U+1680, U+0085, U+2028, U+2029, which NFKC keeps) is folded
   to a space before it. The spacing tashkeel forms (U+FE70 to U+FE7F) are removed
   with the tashkeel (step 5) before NFKC, which would otherwise turn each into a
   space and a mark.
2. **Remove format and invisible characters:** bidi controls (U+061C, U+200E,
   U+200F, U+202A to U+202E, U+2066 to U+2069), zero-width and joiners
   (U+200B to U+200D, U+2060, U+FEFF), soft hyphen (U+00AD), combining grapheme
   joiner (U+034F), variation selectors (U+FE00 to U+FE0F), tag characters
   (U+E0000 to U+E007F), interlinear annotation (U+FFF9 to U+FFFB).
3. **Punctuation:** Hebrew geresh and gershayim (U+05F3, U+05F4) and curly or
   angled quotes to `'` and `"`; maqaf and Unicode dashes to `-`; Arabic comma,
   semicolon and question mark (U+060C, U+061B, U+061F) and separators
   (U+066A to U+066C) to their ASCII forms.
4. **Hebrew:** remove points and cantillation (U+0591 to U+05BD, U+05BF, U+05C1,
   U+05C2, U+05C4, U+05C5, U+05C7); **keep final letters** distinct (rules list both
   forms where needed).
5. **Arabic:** remove tashkeel (U+064B to U+065F, U+0670) and tatweel (U+0640); fold
   alef variants (U+0622, U+0623, U+0625 to U+0627) and alef maksura (U+0649 to
   U+064A). Ta marbuta is **not** folded (it changes meaning).
6. **Digits:** Arabic-Indic (U+0660 to U+0669) and Extended Arabic-Indic
   (U+06F0 to U+06F9) to ASCII digits.
7. **Full Unicode case folding** (generated from the UCD), then NFKC again so the
   result is closed under normalisation; a U+0307 that composes with nothing (from a
   dotted capital I) is removed. **Collapse** whitespace runs to one space.
8. **No cross-script confusable folding.** Lookalike detection is FR-24's job
   (FR-26-11). A homoglyph inside a phrase therefore defeats a phrase rule; this is
   a documented limitation, not a silent one.

Every step has unit tests with explicit code points, and a golden-file test pins
the whole pipeline.

## 4. Features, lexicons and rules

The engine is **generic**. It contains no knowledge about any campaign, body or
scam type: all Israel-specific knowledge arrives in the **pack**, with provenance.

| Source of a condition | What it is | Counts as documented evidence? |
|---|---|---|
| `artefact` (hostname, phone, exact phrase) | Exact, normalised match of a published artefact | Yes, with the rule's sources (tier A) |
| `lexicon` | A **sourced** list of phrases per language, named in the pack, matched at word boundaries. A lexicon condition may be **negated** (`"expect": false`): it then holds when the lexicon is ABSENT, so a legitimate "do not share this code" warning can keep a code-request rule from matching. A negation is never evidence by itself | Yes (positive form), with the lexicon's sources |
| `clause` (round 15) | A **sourced** request lexicon that must occur in a **clause** containing none of its named **blockers** (negation, reported speech, in-application cue); a blocker in another clause has no effect; a request inside a quotation is ignored. A clause ends at a line break, `!`, `?`, `;`, a full stop followed by a space, or a contrast word (*but*, *however*, Hebrew and Arabic equivalents); a comma or colon does not end it. It uses a line-preserving form of the same normalisation, so a phrase must lie within one line. Message-wide negation (`expect: false`) stays available but is **not** the mechanism for "is this a request" | Yes, with the lexicon's sources |
| `structural` (link present, link count, phone present, amount present, script mix) | Computed by the engine, language-neutral | **No.** Never sufficient alone, and never reported as a finding by itself |

**Rule shape** (JSON, schema-validated at build and at load):

```
{ id, tier: "A"|"B", campaign?, languages: [...],
  when: { all: [ {kind, ...} ... ] },        // artefact | lexicon | clause | structural
  scope?: "exact_host"|"domain_and_subdomains",   // tier A hostnames
  distinguishing?: "...",                          // tier B, required
  sources: [sourceId ...], reviewedOn, reviewDue, reviewedBy }
```

Validation rejects: tier C; a rule with no source; a tier B rule without a
distinguishing feature; a rule whose conditions are all structural; a tier A rule
without an artefact condition; a `reviewDue` more than 180 days after `reviewedOn`;
a source dated after the pack's build date; an unknown source, lexicon or field; a
pack beyond a bound; a synthetic pack loaded in production mode.

**No claim-versus-link condition exists in the first release** (D-006-5). The
ownership design (a shared evidence ledger that references FR-24's registry ids and
never copies domains) is in [ownership-evidence-proposal.md](ownership-evidence-proposal.md)
and is built only under its own gate (G-006-6).

## 5. Pack states, clock and results

| Pack state | Result |
|---|---|
| Valid, at least one applicable rule | `Completed` (findings, or "no documented pattern found"), plus any coverage limitations |
| Empty (no rules) | `Unavailable(emptyPack)` |
| Bad hash, malformed, over a bound, invalid rule | `Unavailable(invalidPack)` with a typed reason |
| Unsupported schema version | `Unavailable(unsupportedSchema)` |
| Synthetic pack in production mode | `Unavailable(syntheticPackInProduction)` |
| Every rule expired | `Unavailable(allRulesExpired)` |
| Some rules expired | `Completed` with limitation `rulesNotApplied(count)` |
| Content skipped or unexaminable: input beyond the bound, more than 64 link candidates or phone runs, an over-long token clamped, or links present with no host parser | **`Incomplete`**: real findings are still reported, but the outcome has **no "no documented pattern" form** |
| Clock unreadable | `Unavailable(clockUnavailable)` |
| Clock behind the build date | evaluation time is the build date; limitation `clockBehindPackBuild` |

Coverage limitations that skip nothing (`arabicCoverageLimited`,
`languageNotCovered`, `noExaminableText`, `rulesNotApplied`, the clock notices) leave
the outcome `Completed`.

### 5a. Time: what an offline, non-persistent engine can and cannot know

**It cannot know the true time.** The rules are judged against the **latest** of: the
device clock; the pack's build date; any **trusted floors** the app supplies (for
example the app's own install or update time, which the operating system keeps and we
do not store); and the latest time this engine instance has already judged (in
memory only, never persisted, never derived from a message). The result carries the
date used, whether the device clock was accepted, and the earliest rule expiry, so the
display layer can show "judged as of ..." beside the pack date.

| Threat | What the design does | What it cannot do |
|---|---|---|
| Clock set **back before the pack build date** or a trusted floor | Floored at the latest bound; limitation shown | n/a |
| Clock rolled back **during a session** | The engine never goes backwards within the process | n/a |
| Clock rolled back **in a fresh process** to a date after every bound and before a rule's review-due date | Nothing offline can detect this | Prevent an expired rule looking live. **Repeating the rollback in each new process keeps it live indefinitely in real time**: the 180-day cap limits a rule's validity by its own dates, not how long a rolled-back clock can keep it active. Only a newer app build ends it (a later pack build date and later trusted floors). Corrected in round 15; an earlier draft wrongly called this harm "bounded by 180 days" |
| Clock set **forward** | Rules expire sooner: fail safe (more "unavailable") | n/a |
| Long gaps between app releases | Rules expire by their own dates; the pack's build date and rule count shrink visibly | Know that a newer pack exists |

Adding a network time check, or a stored "last seen" time, would remove most of this
residual risk and is **out of scope** (no network, no storage; both would need an
amendment). The app layer should pass the OS install or update time as a trusted
floor when phase 3 wires the engine.

## 6. Evaluation (independent of rule authoring)

Method: Feature 005's ([g7-proposal.md](../005-threat-intelligence/g7-proposal.md)),
with its corrections: one-sided exact bounds **only for independent observations**;
design-effect figures labelled **approximate**; campaign-level units for recall.

| Dataset | Contents | Use |
|---|---|---|
| **Development** | Texts published by sources, used to write rules | Authoring only; never evaluates the rule it produced |
| **Rule admission** | Legitimate messages and other messages used to test a rule before admission | Admission gate (G-006-3); may inform edits |
| **Final held-out** | Legitimate messages and held-out campaigns **never used for authoring or tuning** | Used **once** (G-006-4), then reported |
| **Synthetic** | Rule-logic tests only | Never presented as effectiveness |

The three real datasets are disjoint, with the separation recorded by hash list. For
legitimate messages the **unit of independence** is the template or the organisation
cluster, not the message; the exact bound is claimed only at the level that
independence supports (598 independent units for 0.5% with zero findings), and an
adjusted figure is labelled approximate. **Recognition** (SC-26-3a) and
**generalisation** (SC-26-3b) are measured and reported separately. An evaluation
run over an empty, invalid or synthetic pack is recorded as **not evaluated**. The
same corpus bottleneck as Feature 005 is expected; the claim will be limited to what
is measured.

## 7. Constitution check (against v2.4.0)

| Principle | How FR-26 complies |
|---|---|
| I Traceability | FR-26 via PRD Amendment 004; tasks cite FR-26-xx |
| II Privacy and consent | Explicit action; nothing transmitted; no background reading |
| III Security | No keys; untrusted input handled as bounded data; links inert |
| IV No false certainty | No score or level; absence is not safety; unavailable and incomplete are not no-match; attributed wording only |
| V Hebrew-first | UI Hebrew and English; detection languages stated separately (v2.4.0) |
| VI Data minimisation | Nothing persisted, no history |
| VII Quality | Pure domain layer; unit tests; synthetic fixtures never bundled |
| VIII Scope | `Should`; developed and tested under G-006-1; **hidden** and not shipped before G-006-5 |
| IX Verified increments | Each phase ends with tests and an owner gate |
| FR-24, FR-25 unchanged | FR-26 reuses the link-candidate extraction, modifies neither |

## 8. Phases and gates

| Phase | Content | Gate |
|---|---|---|
| 0 | Approve PRD Amendment 004, constitution v2.4.0, spec and plan; permits local engine implementation and synthetic testing | **G-006-1** (recorded 2026-11-26) |
| 1 | Normaliser, extractors, pack schema and loader, matcher; synthetic tests only; **not committed until review** | **G-006-2** (engine review; pending) |
| 2 | Source retrieval and admission of at most 8 campaigns' rules | **G-006-3** (each rule reviewed by the owner) |
| 3 | Result view in S02, wording, accessibility | Existing client gates |
| 4 | Datasets, thresholds frozen, final held-out evaluation once | **G-006-4** |
| 5 | Release decision | **G-006-5** |
| 6 | Ownership evidence ledger (optional for release one) | **G-006-6** |

## 9. Risks

| Risk | Mitigation |
|---|---|
| A genuine notice matched | FR-26-08 distinguishing feature; admission set; SC-26-2 |
| Over-statement of tier A | Fixed wording; wording test over every string |
| Rules go stale | 180-day cap and expiry; pack date shown; coverage shrinks visibly, never silently |
| An empty or broken pack read as "all clear" | Unavailable states; SC-26-7 |
| Evasion by rewording | Rules target the documented demand, not incidental wording; recall reported, not promised |
| Inaccessible official pages | No rule without a retrieved source; manual retrieval by the owner (approved) |
| Arabic sparsity | Coverage stated; language-neutral artefacts first |
| Normalisation misses a character | Standard NFKC and case folding from generated UCD tables (T651), conformance-tested; golden test of the project's own steps; explicit non-goals (step 8) |
| A rolled-back clock revives an expired rule | Floors, in-process high-water mark, 180-day cap; **residual risk documented (§5a)** |
| A checksum read as proof of origin | Documented as integrity only; authenticity rests on the signed app build |
| Solo maintenance | At most 8 campaigns first; expiry makes neglect visible |
