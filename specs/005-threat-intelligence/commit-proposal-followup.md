# Feature 005 follow-up: proposed fifth local commit (NOT committed)

**Status, 2026-11-25 (rounds 11 and 12).** Approved by the owner in round 12 on condition of clean-worktree verification, which succeeded (below). A **separate** proposal for the targeted
follow-up the owner asked for (cumulative-change limit and mass-addition
confirmation). **Commit 5 is made locally; nothing is pushed.** The four checkpoint commits
are already in the local history (not pushed):

| # | Hash | Subject |
|---|---|---|
| 1 | `f4bbad7` | docs(005): governance and specifications for threat intelligence |
| 2 | `9d7d6a2` | feat(005): server-side threat-intelligence core, local and synthetic-tested |
| 3 | `5b010df` | feat(005): client hostname extraction over vendored ada |
| 4 | `429b9fb` | feat(005): local evaluation harness, isolated staging and workerd intel tests |

This proposal is **commit 5**, on top of `429b9fb`.

## 1. What it changes

| Area | Change |
|---|---|
| Cumulative limit | `decideGeneration` gains a 24 h rolling-window check (gross changes applied, against the list at the window start); `windowUsage` reads it from the `generations` table; the first load and generations that closed a confirmed suspicion are excluded (plan §4.7.3 A) |
| Ceiling | The automatic ceiling now counts what the window had already applied, so several smaller steps cannot add up to an automatic confirmation |
| Mass addition | Identical-content confirmation is **removed** (`countConfirmation`, `confirmationsRequired`, `confirmation_counted`, `generations.confirmations`). A withheld mass addition opens a suspicion of direction `addition`, decided by persistence of the suspected additions plus JSON corroboration (`sync/addition.ts`), with an operator above the ceiling; high-impact entries are still quarantined after confirmation (plan §4.7.3 B) |
| Store | `delisting_suspicions` gains `direction`, `trigger_kind`, `prior_changed`, `window_baseline` (still named for delisting; it now holds both directions). `SCHEMA_VERSION` stays 1: no hosted database exists, and the evaluation runner deletes and recreates its database each run |
| Alerts | `delisting_suspicion` gains `direction`, `trigger` and the event `superseded` |
| Isolation | Unchanged by design and now tested: a suspicion, hold or degraded state belongs to one source's store (plan §4.7.3 C) |
| Config | `ActivationGates` loses `confirmationsRequired` and gains `cumulative` and `delisting.maxAutoConfirmAdditionRatio`; all provisional (`PROVISIONAL_CUMULATIVE_LIMITS`) |
| Docs | plan §4.7.3; security review F10 and F11; local-staging §15; tasks round 11 |

## 2. Files

**Modified:** `server/src/intel/alerts.ts`, `sources/types.ts`, `store/schema.ts`,
`sync/delisting.ts`, `sync/gates.ts`, `sync/generation.ts`, `sync/run.ts`,
`sync/suspicion.ts`; `server/staging/eval/run_eval.ts`, `staging/local_worker.ts`;
`server/test-workers/intel.spec.ts`; `server/test/intel/integrity.test.ts`,
`support/fixtures.ts`, `sync.test.ts`; `specs/005-threat-intelligence/plan.md`,
`security-review.md`, `local-staging.md`, `tasks.md`, plus this file.

**New:** `server/src/intel/sync/addition.ts`,
`server/test/intel/mass_change_confirmation.test.ts`.

**Not in this commit:** `specs/006-israeli-scam-intelligence/` and
`docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md` (drafts, not effective), the
four generated platform files (line endings only), any data file.

## 3. Results (working tree)

| Check | Result |
|---|---|
| Typecheck (`src/`) | exit 0 |
| Server Node suite | **971 tests: 968 pass, 0 fail, 3 to-do** (pre-existing FR-24 `todo`s). Up from 935 at commit 4: 36 new tests |
| workerd suite | **122 of 122** |
| Flutter | **Not run: no Dart file has changed** since commit 3 (`git status` shows none); commit 3's run stands (analyze clean, 453 pass) |
| Mutation checks | Disabling the cumulative removal check fails **3** tests; dropping the prior-changes term from the ceiling fails **1**; skipping the addition corroboration fails **3**. Each was restored and the file re-run green |
| Real-data sanity (counts only) | Over 105 windows of the real snapshots (10.9 h observed, not extrapolated), the worst gross removed share was 0.26% and the worst added share 0.33%, against the provisional 10% |
| FR-24 | **Unmodified**: no file under `server/src/url/` is in the diff |
| Secrets / indicators | **Scanned**: 127,569 distinct CERT Polska entries and 11 curated corpus hostnames against all 34 changed and new files: **0 matches**; secret-pattern scan: none |

**Verified in a clean temporary worktree (round 12).** The exact staged diff (2,207
patch lines, 18 modified and 3 new files) was applied to a detached worktree at
`429b9fb`, with `node_modules` linked, and run there: typecheck exit 0; Node suite
**971 tests, 968 pass, 0 fail, 3 to-do**; workerd **122 of 122**. No Dart file is in
the diff, so Flutter was not re-run (commit 3's result stands). The worktree was
removed afterwards. Excluded and untouched: Feature 006 drafts, PRD Amendment 004,
the proposed constitution PATCH v2.3.2 (uncommitted, for the owner's approval) and
the four line-ending-only platform files.

## 4. Draft commit message

```
fix(005): confirm mass additions by persistence and corroboration; cap cumulative change

Targeted follow-up to the mass-delisting rule. Local and synthetic-tested; all
thresholds provisional; G9 stays blocked.

- A withheld mass addition is no longer confirmed by receiving an identical
  complete file K times. On a live list that never happens, and a frozen source
  serving one file would have confirmed it. It now opens a suspicion decided by
  persistence of the suspected additions over K counted observations plus JSON
  corroboration (active, newly inserted, JSON complete and fresh), with an
  operator above the automatic ceiling. High-impact entries are still
  quarantined after confirmation.
- A 24 h rolling-window limit bounds the changes APPLIED, so several smaller
  steps cannot bypass the per-feed gates or the automatic ceiling.
- A mass removal supersedes an open addition suspicion.
- A suspicion stays inside its own source.

Evidence: server 971 tests (968 pass, 0 fail, 3 pre-existing to-do), workerd
122/122, typecheck clean, 36 new tests mutation-checked. FR-24 unmodified.

Not done, and not claimed: no real mass change has occurred, so the rule is not
verified on real data; hosted behaviour is unmeasured; thresholds are not
frozen (7 days of observation required). Not production-ready; not validated
against Israeli phishing campaigns.
```

## 5. Decisions for the owner

1. Approve commit 5 as proposed, amend it, or hold it.
2. Confirm that ordinary additions arriving while an addition suspicion is open
   may be delayed by at least K x 30 minutes (plan §4.7.3 B states the trade-off).
3. Confirm the provisional window values (24 h, 10% and 10%).
