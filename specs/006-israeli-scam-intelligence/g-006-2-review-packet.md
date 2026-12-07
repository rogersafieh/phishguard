# G-006-2 review packet: the Feature 006 engine (synthetic only), final, round 15

> **2026-12-07: G-006-2 is recorded**, with each condition re-verified: see [g-006-2-record.md](g-006-2-record.md). The text below is the packet as reviewed.

**Status, 2026-11-26.** For the owner's engine review. **G-006-2 is pending.** The engine
is **uncommitted** on branch `006-israeli-scam-intelligence` (from `8d8c713`) and
**hidden**: no screen, route or asset reaches it. **Synthetic fixtures only**; no genuine
rule exists. FR-24 and FR-25 are untouched. **Genuine rule admission, corpus evaluation
and production release are separate from this checkpoint** (G-006-3 to G-006-5) and are not
approved by it. The engine checkpoint does **not** wait for any source: the unavailable
sources block rule admission only.

## 1. What this packet asks the owner to approve

The **engine** as it stands, on synthetic tests: normaliser, extractors, matcher, clause
scoping, pack loader, the incomplete outcome and the clock design. Nothing about any
campaign, rule or source.

## 2. Decisions of round 15, as applied

| Decision | Applied |
|---|---|
| `ScamCheckIncomplete` and the identifier trade-off approved | Recorded (spec, round 15) |
| 1,024-character clamp and other limits stay provisional | Unchanged, marked provisional |
| **Correct the 180-day statement** on rollback; document without network or persistence | **Done** (§3.1): engine comment, plan §5a, spec, packet, and the test that asserted the wrong claim now asserts the right one |
| Full Unicode normalisation (T651) and physical-device timing (T652) stay release requirements | Unchanged, still open |
| Proposal 1 approved for research and synthetic testing, **not** admission or distribution | Recorded; nothing admitted or bundled |
| **No message-wide negation as a universal veto**; scope negatives to the relevant clause | **Done** (§3.2), new FR-26-19 |
| Test delivery, warnings, quoted examples, contradictory instructions, Hebrew and Arabic variants, disclose versus enter in an app | **Done** (§3.2, 51 tests in `proposals_test.dart`) |
| A documented pattern is not proof of fraud | Wording preserved in every proposal and in FR-26-04 |
| Investigate the four new publications; reconcile the register; evaluate proposal 1; check the loan pattern | **Done** (§4); source register §1b; proposal 3 |
| Commercial distribution pending; permission request **submitted 26 Nov 2026** (automated acknowledgment only, not approval) | [bank-of-israel-permission-request-draft.md](bank-of-israel-permission-request-draft.md) |

## 3. Engine corrections

### 3.1 The clock-rollback statement, corrected

Round 14 said the harm of a rollback in a fresh process is **bounded by 180 days**. **That
was wrong.** What is true:

- A rule is **valid by its own dates** for at most 180 days after its review. That is a limit
  on the rule's declared validity.
- It is **not** a limit on what a rolled-back clock can do. If the device clock is set to a
  date after every bound (the pack build date, any trusted floor, the process high-water
  mark) and before a rule's review-due date, a fresh process judges the expired rule **live**.
  **Repeating the rollback in each new process keeps it live indefinitely in real time.**
- What ends it: **a newer app build** (a later pack build date, and any later trusted floor the
  app supplies). The date used is part of every result, so the interface can show "judged as of".
- It cannot be removed **offline and without stored state**: a network time check or a stored
  last-seen time are the only remedies, and both would need an amendment.
- Documented in the engine's library comment, plan §5a (threat table), spec edge cases and the
  test, which now runs **three fresh processes** with the same rolled-back clock (rule live each
  time) and then a **newer build** (rule no longer applied).

### 3.2 Negative conditions are scoped to a clause

| Before (round 14) | Now |
|---|---|
| `{"kind":"lexicon","name":"do_not_share","expect":false}`: any warning anywhere vetoed the rule | `{"kind":"clause","lexicon":"request_code","blockedBy":[...]}`: the request must occur in a **clause** containing none of its blockers |
| One added warning sentence defeated the rule | A warning in **another sentence does not veto** the request (and a test says so) |
| A warning about requests and a request were not told apart | Blockers are **negation cues**, **reported speech** and **in-application cues**, all **same clause only** |
| Quoted examples counted | A request **inside quotation marks is ignored** |

Engine pieces (all tested): clause segmentation (line break, `!`, `?`, `;`, full stop followed
by a space, contrast words in three languages; **not** comma or colon); quotation masking (opening
quote not after a letter, closing not before one; unbalanced or over 300 characters masks nothing; a
Hebrew abbreviation mark never opens one); a **line-preserving form** of the same normaliser used
only by the clause path (the default form is unchanged and tested); strict pack validation (unknown
or self-blocking or duplicate or more than 8 blockers refused; a clause condition counts as a sourced
positive condition; a rule with only a negated lexicon is still refused).

**Honest limits (each a test).** A warning **in the same sentence** as the request blocks it (a
scam written that way is missed); a scam that says the request "in the app" is missed; a request
phrase must lie within one line; Hebrew prefix letters make a different word (lexicons list the
variants). All favour fewer false positives over recall, which is not promised.

**The message-wide negation stays in the engine** (`expect: false`) for completeness, is still
never evidence alone, and is **not** used by any proposal.

## 4. Sources (full detail in [source-register.md](source-register.md) §1b)

- **All four publications loaded as real articles**, with printed dates: joint Israel Police and
  Bank of Israel notice, **1 May 2023** (last updated 4 May 2023; Hebrew and **Arabic**), and Bank
  of Israel notice, **6 March 2024** (last updated 10 March 2024; **Arabic, Hebrew, English**).
- **My direct downloads returned a bot-challenge page for all four URLs.** The files were not the
  publications, were set aside, and **no attempt was made to get around the challenge**. I read the
  pages through the fetch helper (summaries and quotations of at most 125 characters).
- **Archive and hashes: not met as the procedure requires.** **No byte-exact copy and no SHA-256 of any
  source exists.** Saved instead (outside the repository): an **extraction-notes file** with the
  quotations, SHA-256 `ad9b76ce…cd5` of **the notes, not of a source**. The owner's browser can save
  true copies (register §4, rows 9 and 10; task T656).
- **Independence:** language versions are not independent publishers. S-A, S-B and the 19 November 2024
  warning page are **one publisher family** (the Israel Police co-issues S-A only, and its own copy was
  not retrieved). The statements are stable over eighteen months.
- **Verification-code proposal:** supported more strongly: S-A states the impostor requests the personal
  verification code sent to the account holder's phone (quoted in Hebrew and Arabic); the three Bank
  publications say banks do not ask for verification means such as an SMS containing a personal code.
- **Loan pattern:** S-B describes a **transfer requested to ensure the customer can meet loan repayments**,
  with a fake letter "on behalf of" the Bank. Narrowly supportable as a described pretext; **weaker** than
  proposal 1 (one publisher, one sentence, one date; the source does not say a genuine bank never does
  this). Drafted as **proposal 3, research only**.
- Israel Police and Israel Post gov.il pages: still **403**; nothing read; no proposal from them.

## 5. Proposed rules ([proposed-tier-b-rules.md](proposed-tier-b-rules.md))

| Proposal | Status |
|---|---|
| **1. Request for a verification code** | Approved by the owner for research and synthetic testing. Rewritten on clause scoping; the sources' own terms added to the lexicons. **Not admitted** |
| **3. Transfer "to verify ability to repay a loan"** | New; weaker; research only. **Not admitted** |
| 2. Highway 6 | Not proposed (no distinguishing feature in text; undated) |

**Blockers common to all:** byte-exact archives with hashes (T656); reuse basis for distribution
(permission request **submitted 26 Nov 2026**, automated acknowledgment only, **not approval**; T657 done, T658 awaiting a substantive reply); owner review (G-006-3); native Hebrew and Arabic
review (T654); admission tests on a **real** rule-admission set, which does not exist, so synthetic
counterexamples prove logic, not a false-positive rate; standards-compliant normalisation (T651).

## 6. Results

| Check | Result |
|---|---|
| `flutter analyze` (whole project) | **No issues found** |
| `flutter test` (whole project) | **751 passed** (681 at the start of round 15, plus 70) |
| Feature 006 tests (`test/unit/scam_intel/`) | **298** in 8 files: `normalise` 49, `features` 25, `pack` 55, `engine` 71, `invariants` 15, `proposals` 51, `clause` 31, timing probe 1 |
| Mutation checks, round 15 | Blockers read from the whole message instead of the clause: **7** tests fail; quotation masking disabled: **3**; line breaks collapsed again: **1**. Each restored and the suite re-run green. (An earlier attempt at masking removal did not compile and proved nothing; it was redone properly.) Round 13 and 14 mutations stand |
| Bounded work | A message of about 19,000 characters made of 900 blocked clauses, 1,600 unblocked clauses, or 6,500 tiny clauses each finishes within the 3-second test bound |
| Server tests | Not run: no server file changed |
| Source hygiene | All non-ASCII characters outside comments are `\u` escapes (re-escaped by a script after each write); no bidirectional or invisible character lives in source; no personal detail in any committed-to-be file |

### Performance (SC-26-5, 300 ms for 2,000 characters), by where it ran

| Where | Median | p95 | Max | Label |
|---|---|---|---|---|
| **Development machine** (Windows desktop, Dart JIT), **round 15, with a clause rule in the pack** | 2.3 to 2.4 ms | 3.9 to 4.1 ms | 6.3 to 8.1 ms | Not a device measurement. Two runs. Round 14 was 1.5 ms median, so the clause path costs roughly one extra millisecond |
| **Android emulator** (Pixel 8 image, debug JIT), **round 14, before the clause path** | 3.3 ms | 8.8 ms | 16.7 ms | **Not re-measured** this round (no emulator was started); an emulator, not a phone; stale for the clause path |
| **Physical reference device** | **not measured** | | | **T652 stays open** |

## 7. Limitations, stated

1. **Normalisation is a temporary documented subset** (T651, release blocker); no confusable folding.
2. **Rollback is not prevented** (§3.1): only a newer build ends a repeated rollback.
3. **Hostnames need the ada parser** (Android only); tests use a lowercasing stand-in, so the real
   parser's behaviour on invisible characters inside a host is assumed, not tested here.
4. **Phone extraction** reads Israeli forms and `+`-prefixed numbers; payment destinations are deferred (T653).
5. **Performance on a phone is unmeasured** (T652).
6. **No genuine campaign knowledge**; every positive is synthetic; counterexamples prove logic only.
7. **No UI wording module** (T616): the prohibited-word test cannot run over real strings yet.
8. A benign token over 1,024 characters makes a check **incomplete** (provisional limit).
9. **Clause segmentation is a heuristic** (no sentence parser): a scam can evade or a warning can be
   missed by punctuation choices; recorded in the tests and favours fewer false positives.
10. **Source reading was through a summarising helper**, not byte-exact archives (§4).

## 8. Files

Engine: `lib/domain/scam_intel/{normalise,features,pack,engine,types}.dart`,
`lib/data/scam_intel/pack_loader.dart`. Tests: `test/unit/scam_intel/` (including
`clause_test.dart`, `support/fixtures.dart`, `support/timing.dart`). Timing:
`integration_test/scam_intel_timing_test.dart`. Manifest: `pubspec.yaml`, `pubspec.lock`
(`crypto` runtime dependency, approved). Documents: spec, plan, tasks, source register,
proposals, the permission-request draft, this packet; PRD Amendment 004 and the constitution
v2.4.0 text.

## 9. Local commits (authorized by the owner in round 17, 2026-11-26; made locally, not pushed; hashes in `git log`)

Three separate commits on `006-israeli-scam-intelligence`, in this order. **Never staged:** the
four regenerated platform files (`linux/…`, `macos/…`, `windows/…`: line endings only).

| # | Message | Contents |
|---|---|---|
| 1 | `docs(governance): apply constitution v2.4.0 and PRD Amendment 004 (FR-26)` | `.specify/memory/constitution.md`, `docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md` |
| 2 | `docs(006): specification, plan, tasks, source register and proposed rules (nothing admitted)` | `specs/006-israeli-scam-intelligence/` (including the unsent permission-request draft) |
| 3 | `feat(scam-intel): hidden synthetic-only FR-26 engine with tests` | `lib/domain/scam_intel/`, `lib/data/scam_intel/`, `test/unit/scam_intel/`, `integration_test/scam_intel_timing_test.dart`, `pubspec.yaml`, `pubspec.lock` |

Each message would end with the attribution line the environment requires. Commit 3 would state
plainly in its body: hidden, synthetic only, no genuine rule, no UI. **Commit 1 applies the
constitution text that G-006-1 recorded; the owner may prefer to review it separately.**

## 10. For the review

1. Approve the engine as the G-006-2 checkpoint (§1), separate from every rule and source decision?
2. Accept the corrected clock statement (§3.1) and the clause scoping with its limits (§3.2)?
3. Approve the three proposed commits (§9), or name changes?
4. Decide on proposal 3 (research only, weaker) and on whether to send the Bank of Israel request.
5. Save the archive copies (register §4, rows 9 and 10) when convenient: they gate **admission**, not this checkpoint.
