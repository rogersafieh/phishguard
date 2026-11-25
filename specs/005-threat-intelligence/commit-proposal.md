# Feature 005: proposed local commits (NOT committed)

**Status, 2026-11-25 (round 10).** For the owner's approval of the final
checkpoint. **Nothing has been committed, staged or pushed.** The branch
`005-threat-intelligence` is unchanged at
`353399c feat(004): AI-independent URL-check flow (FR-24)`.

## 1. Regression on the working tree (end of round 10)

| Check | Result |
|---|---|
| Server Node suite | **935 tests: 932 pass, 0 fail, 3 to-do** (the 3 are pre-existing FR-24 `todo` tests in `test/url/corpus.test.ts`) |
| Typecheck (`src/`) | exit 0 |
| workerd suite | **122 of 122** |
| `flutter analyze` / `flutter test` | **No issues / 453 pass** (no Dart changed in round 10; re-verified at commit state 3, §3) |
| Emulator integration tests | Not run (no Dart changed) |
| Ad-hoc typecheck of tests and staging | No error in any file changed in round 10; 21 errors in other test and staging files, present before this round (the project typecheck covers `src/` only) |
| FR-24 | **Unmodified**: no FR-24 source, data or test file is in the diff |

## 2. Diff review

| Question | Finding |
|---|---|
| Secrets | Pattern scan of every changed and new file outside `third_party/`: **none** |
| Downloaded indicators | All **127,448** distinct CERT Polska entries downloaded and the **11** curated corpus hostnames, checked against every changed and new file: **0 matches** |
| Evaluation data | No database, snapshot or observation log in the repository; all under `%LOCALAPPDATA%\phishguard-eval`; `.gitignore` blocks them as well |
| `server/.dev.vars` | Untracked, gitignored, untouched |
| Generated platform files | `linux/`, `macos/`, `windows/` plugin registrants show as modified with **no content difference** (line endings only). **Do not stage them** |
| Generated Dart (`*.freezed.dart`, `*.g.dart`) | Gitignored by project convention; a fresh checkout needs `dart run build_runner build` (as at HEAD) |
| Large files | `third_party/ada/ada.cpp` (978 KB), the vendored parser (Apache-2.0 / MIT, licence files shipped, SHA-256 pinned) |
| Unrelated changes | None |
| New: `.gitattributes` | See §3: fixes a fresh-checkout failure |

## 3. Buildability at every commit (verified, not inspected)

Each commit state was **built and tested** in a temporary detached worktree at
HEAD, populated with exactly that commit's files (removed afterwards; nothing
committed or staged).

**The round 9 proposal was not buildable.** Its commit 2 (server core) carried
`test/intel/observations.test.ts`, `staging_isolation.test.ts`,
`staging_local.test.ts` and `test-workers/intel.spec.ts`, which import
`server/staging/`, a commit-4 directory. They now move to commit 4.

**A latent defect found by the check, and fixed:** with `core.autocrlf=true`
and no `.gitattributes`, a fresh Windows checkout of **HEAD itself** writes CRLF
into SHA-256-pinned vendored data, and **3 existing FR-24 digest tests fail**
(confusables, brand registry, PSL). The same would hit Feature 005's vendored ada
sources and contract vectors. A new `.gitattributes` marks those paths `-text`.
It changes no file content and no FR-24 file.

| State | Contents | Server: typecheck / Node / workerd | Flutter: analyze / test |
|---|---|---|---|
| HEAD + 1 | governance and specifications | OK / **695: 692 pass, 0 fail, 3 to-do** (0 fail only with `.gitattributes`; without it, 3 fail) / not run (no server change) | not run (no Dart change from HEAD) |
| + 2 | server core | OK / **894: 891 pass, 0 fail, 3 to-do** / **111 of 111** | not run (no Dart change from HEAD) |
| + 3 | client | as state 2 (no server change) | **No issues / 453 pass** (after `build_runner`) |
| + 4 | staging harness and workerd intel spec | OK / **935: 932 pass, 0 fail, 3 to-do** / **122 of 122** | as state 3 |

State 4 equals the working tree, apart from the line-ending noise above.

## 4. The commits

1. **`docs(005): governance and specifications for threat intelligence`**
   `.gitattributes`, `.gitignore`, `.specify/memory/constitution.md` (v2.3.1),
   `docs/PRD_AMENDMENT_003_threat_intelligence.md`, `docs/FUTURE_RESEARCH.md`,
   `specs/005-threat-intelligence/`.
   **Not committed (round 11, owner):** `docs/PRD_AMENDMENT_004_israeli_scam_intelligence.md`
   and `specs/006-israeli-scam-intelligence/` stay as untracked drafts in the working
   tree, so nothing in the history can be read as effective governance. Some 005
   documents link to them; those links resolve only in the working tree.
2. **`feat(005): server-side threat-intelligence core, local and synthetic-tested`**
   `server/src/intel/`, `server/src/types/`, `server/scripts/build_hostname_vectors.mjs`,
   `server/package.json`, `server/package-lock.json`, `server/test/intel/`
   **except** the three staging tests.
3. **`feat(005): client hostname extraction over vendored ada`**
   `third_party/`, `android/app/build.gradle.kts`, `android/app/src/main/cpp/`,
   `lib/data/intel/`, `lib/domain/intel/`, `lib/main.dart`, `pubspec.yaml`,
   `pubspec.lock`, `tool/`, `test/unit/intel/`, `integration_test/intel/`,
   `integration_test/intel_hostname_vectors_test.dart`.
4. **`feat(005): local evaluation harness, isolated staging and workerd intel tests`**
   `server/staging/`, `server/test/intel/observations.test.ts`,
   `server/test/intel/staging_isolation.test.ts`, `server/test/intel/staging_local.test.ts`,
   `server/test-workers/intel.spec.ts`, `server/vitest.config.ts`.

Each ends with the harness's attribution line. A single squashed commit is
equally buildable (it is state 4).

## 5. Draft message for commit 2

```
feat(005): server-side threat-intelligence core, local and synthetic-tested

Implemented and tested locally
- FR-25 hostname-only lookup over per-source stores: shared hostname vectors,
  atomic generation activation, never-reused generation ids, quarantine of
  high-impact listings with human review, and the source states
  (unavailable, stale, incomplete, pending review, checked) reported apart.
- Sync gates. A suspected mass delisting keeps the last trusted generation
  active and is confirmed only by PERSISTENCE of the suspected removals over
  K counted observations plus JSON CORROBORATION (explicit DeleteDate or
  absence from a complete, fresh, contemporaneous JSON); identical repeats
  never count; above 10% of the list it needs a recorded operator acceptance.
  All thresholds provisional.
- Nullable sourceCategory with a separate displayDescription.
- Evaluation statistics: one-sided exact bounds for independent observations;
  design-effect figures named and documented as approximations.

Evidence: server 894 tests at this commit (891 pass, 0 fail, 3 to-do),
workerd 111/111. FR-24 unmodified.

Not done, and not claimed
- No hosted resource, production activation or deployment. G2b, G3b, the
  rest of G5, G7, G8 and G9 pending; G9 blocked until the delisting rule is
  verified on real data in staging.
- No coverage claim: 6 hostname-level phishing items and 3 campaigns exist,
  against 30 campaigns and 200 items needed.
- Mass-change thresholds not frozen (7 days of observation required).
- A withheld mass ADDITION still confirms by identical content (open item).
- Hosted Cloudflare behaviour unmeasured; every figure is local.
```

## 6. Completed versus unresolved

| Completed and tested locally | Evaluation limitation | Unresolved gate or release requirement |
|---|---|---|
| FR-25 server core (validation, store, activation, gates, quarantine, lookup, states) | Measured on synthetic data and local real-feed snapshots only | **G8** per source, **G9** production (blocked on real-data verification of the delisting rule) |
| Persistence-plus-corroboration delisting rule, 27 fault tests, real-snapshot check | No real mass delisting has occurred; shared-origin faults below 10% undetectable | Staging verification; thresholds after ≥ 7 days |
| Client hostname extraction over vendored ada | Physical-device run not done | T541; T545, T546 (licence and Unicode notices) |
| Local staging: isolation, D1 guard, scheduled sync, review CLI, observation | Hosted performance and cost unmeasured | **G2b, G3b**, the rest of **G5**; T550, T551, T554 |
| Statistics module and G7 method | **No campaign-level or item-level results**: corpus 6 items, 3 campaigns | **G7** (proposal only) |
| Corpus, listing-time, partnership and feasibility documents | Public data insufficient; no partner contacted | T522 open |
| Endpoint and client flow (M4) | Not started | T570 to T574 after G5 and G8 |
| Milestone 006 specification set | Drafts only, **not committed** | G-006-1 (Principle VIII) |

**Effectiveness claims permitted today:** ingestion integrity, granularity, list
behaviour under faults and freshness reporting, **as measured locally**. **Not
permitted:** any claim about coverage of Israeli phishing or real-world
detection rates. T442, T443 and T590 remain pending; Official Reference
Verification (Strategic Feature 6) remains future.
