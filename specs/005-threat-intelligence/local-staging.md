# Feature 005 — local-first staging (S-I = L)

**Status, 2026-11-25 (round 8):** the local environment is built, and the real
CERT Polska list has been evaluated locally under the recorded authorisation.
§2 and §3 are the earlier **synthetic** measurements; §7 to §11 are the
**real-feed** results, with Node SQLite, local D1 and hosted projections kept
apart.

**Nothing here is a hosted measurement.** No cloud resource exists. Every
number comes from Node and node:sqlite on the operator machine, or from local D1
(miniflare). None of it is evidence about hosted D1 or workerd. Where a figure is
a projection to Cloudflare's plans, it says so.

**Ingestion is not detection.** A source matched against its own entries proves
ingestion. Detection effectiveness is measured only against the independent
corpus (§5, [corpus-sources.md](corpus-sources.md)).

---

## 1. What exists

| Piece | Path | What it does |
|---|---|---|
| Local-only test Worker (S-E) | `server/staging/local_worker.ts`, `server/staging/env/wrangler.toml` | Synthetic sync and lookups on **localhost only**. Any other host gets a 404 with an empty body. No routes, no `workers.dev`, no account id. Local D1 |
| Evaluation runner | `server/staging/eval/run_eval.ts` | Feed shape, ingestion cost and correctness, re-key, GC, and fault injection. A real feed goes through the licence gate |
| Write metering | `server/staging/eval/metering_d1.ts` | Counts D1 rows written under Cloudflare's documented index rule |
| Gated downloader | `server/staging/eval/download_cert_pl.ts` | T552. Refuses without the licence gate **and** the recorded authorisation marker |
| Isolated storage | `server/staging/eval/storage.ts` | Uses `%LOCALAPPDATA%\phishguard-eval\<source>`. Any path inside a git work tree is refused, and the root `.gitignore` adds a second line of defence |
| Holdout guard | `holdoutAccess()` in `server/src/intel/eval/partition.ts` | The sealed holdout stays closed until thresholds are frozen and G7 is approved |

**Loopback binding (owner correction 4, 2026-11-25).** The Worker's HTTP host
check is a second line, not the boundary. `staging/env/wrangler.toml` pins
`ip = "127.0.0.1"` and `inspector_ip = "127.0.0.1"`; wrangler 4.165.0's own
defaults are `localhost` and `127.0.0.1`. Measured with `wrangler dev`
running:

- **Listening sockets:** every socket owned by the dev server and its workerd
  children was on `127.0.0.1`: the server on 8788, the inspector on 9239, and
  five internal miniflare ports. None was on `0.0.0.0` or `[::]`.
- **From the LAN side:** connections to the machine's LAN address on 8788 and
  9239 were refused (curl exit 7). Loopback on 8788 answered 200.

A test pins both lines and rejects any wildcard address.

Tests:

- `server/test/intel/staging_local.test.ts`;
- the partition guard (1);
- two local-Worker cases in `server/test-workers/intel.spec.ts`;
- a `wrangler dev` smoke run: sync, a lookup, a 400 for `xn--zz.com`, and a
  404 for a non-local host.

**Run:**

```
cd server
npx wrangler dev -c staging/env/wrangler.toml --env-file staging/env/staging.env --local   # the local test Worker
node --experimental-strip-types staging/eval/run_eval.ts --synthetic 10000
```

---

## 2. Synthetic measurements (local, 2026-11-25)

- **Feeds:** reserved `example.*` names, a quarter of them one label deeper.
- **Run settings:** 1% churn, 300 sampled lookups × 3 cases.
- **Machine:** Node v24.16.0 on Windows 11.
- **Reports:** under `%LOCALAPPDATA%\phishguard-eval\synthetic-eval\`.

| N entries | Feed size | Initial-sync rows written | Per entry | DB size after | Incremental sync, 1% churn: writes / rows read (lower bound) | Re-key writes | GC after re-key: writes | Node RSS peak |
|---|---|---|---|---|---|---|---|---|
| 10,000 | 186 KB | 80,027 | **8.0** | 5.0 MB | 1,009 / 10,004 | 80,048 | 60,604 | 163 MB |
| 50,000 | 976 KB | 400,107 | **8.0** | 24.9 MB | 5,010 / 50,004 | 400,208 | 303,004 | 333 MB |
| 150,000 | 3.0 MB | 1,200,307 | **8.0** | 75.1 MB | 15,014 / 150,004 | 1,200,608 | 909,004 | 595 MB |

**Write costs:**

- An unchanged re-sync writes **3 rows**.
- One indicator insert writes **6 rows** (the row plus five indexes). Local D1
  reports the same 6 in `meta.rows_written` (`intel.spec.ts`). That's local
  agreement only.
- Each replaced entry costs about **10 rows**: 2 for the removal and 8 for the
  addition.

**JavaScript-side cost per entry,** which is what counts toward Worker CPU;
SQLite work runs inside D1:

- parse and validate, including tr46: 13–20 µs;
- HMAC: 31–41 µs;
- total: **about 52–54 µs**.

**Lookups:** 0.4–1.1 ms wall time each, locally.

**Correctness and faults, at every size:**

- Every sampled entry matches itself and its subdomains.
- No parent is accused.
- A removed entry stops matching.
- A truncated download with a `Content-Length` fails with `length_mismatch`.
  Invalid UTF-8 fails with `not_utf8`. 20% malformed lines fail with
  `parse_error_rate`. In all three cases the active generation is untouched.
- A process killed mid-staging leaves the active generation untouched, and the
  next sync recovers.
- A file cut off with no `Content-Length` activates as `incomplete:
  mass_delisting_unconfirmed`, never as complete. Recovery takes **3 fetches**.

**This is ingestion correctness only,** on synthetic data. It isn't detection
effectiveness (§5).

---

## 3. Free plan: what the local numbers say

The Free limits you set are 10 ms CPU for a scheduled Worker, 100,000 D1 rows
written a day, and 500 MB per database. These are **projections** from the
local numbers, and none of them is a hosted verification. The real entry
count and churn come from T552.

| Question | Local evidence | Conclusion, to be confirmed by hosted measurement only if a hosted step is ever approved |
|---|---|---|
| Can a Free-plan **cron** run a sync? | Every sync parses and validates all N entries (13–20 µs each) and HMACs every addition (31–41 µs). 10 ms covers about **190** new entries, or about **500–770** entries just to parse | **No**, for any realistic list. Only an unchanged-content heartbeat (one hash and 3 writes) is plausibly small enough. The sync must run elsewhere: the operator machine, or Workers Paid |
| **Initial ingestion** within 100,000 writes a day? | About 8.0 rows per entry | Fits in one day only if **N ≤ about 12,500**. The design stages a generation in one run, so a larger list needs either a resumable multi-day staging (a design change, not proposed now) or a paid plan |
| **Incremental sync** within 100,000 writes a day? | About 10 rows per replaced entry, plus 3 per sync | Writes ≈ 10 × (entries changed a day) + 3 × (syncs a day). At 48 syncs a day, that fits while the list changes by fewer than about **9,900 entries a day**. The real churn comes from T552 |
| Reads within 5M a day? | A changed sync reads at least N rows (lower bound); a heartbeat reads about 2 | At 48 changed syncs a day, at most about **104,000 entries**. Heartbeats are negligible |
| **Key rotation** | About 8 rows per entry for the re-key, then about 6 per entry when GC deletes the old rows | One day's quota covers about **7,000 entries** for a complete rotation. GC is bounded per run (`gcRowsPerRun`), so its writes can be spread over days |
| 500 MB per database | About 500 bytes per entry; about 900 during a rotation | Fits for any plausible N: roughly 500,000+ entries |
| Memory | Node RSS peaked at 163, 333 and 595 MB. This includes Node's baseline and SQLite's in-process cache | **Not comparable** with the 128 MB isolate. Only a workerd measurement could settle in-Worker memory, and none is planned under local-first |

**Determination, locally:** the Free plan's D1 could carry the **incremental**
workload for a list of up to about 100,000 entries with moderate churn. It
could carry **initial ingestion** only for about 12,500 entries or fewer. The
Free plan **cannot run the sync as a hosted cron**. Under local-first, all of
this stays a projection until the real N and churn are measured (T552). No
hosted claim is made.

---

## 4. Real-feed evaluation (T552): the procedure (executed 2026-11-25; results in §7 to §11)

**All of these must be recorded first:**

1. G1, G2a, G3a and final G4, which makes G6 effective.
2. The register updated: `g4: 'final'`, `g6Evaluation: 'effective'`, and
   `reviewDueOn` = the approval date + 90 days.
3. The marker line `REAL-FEED EVALUATION AUTHORISED BY OWNER ON YYYY-MM-DD` in
   tasks.md, written only when you give that authorisation.

**Then, from `server/`:**

1. Re-read https://cert.pl/en/warning-list/ that day. Stop if the terms have
   changed.
2. Download the list:
   `node --experimental-strip-types staging/eval/download_cert_pl.ts txt`.
   That's one request, with no redirect followed and a size cap. It records
   the size, the `Content-Length`, the SHA-256, `Last-Modified` and the ETag.
3. **30 minutes or more later**, download the JSON version, to look for
   timestamps (A8): `... download_cert_pl.ts json`.
4. Run the evaluation:
   `node --experimental-strip-types staging/eval/run_eval.ts --feed <txt>`.
   - **Feed shape:** the entry count, bytes, duplicates, rejected entries by
     reason, label depth and line lengths.
   - **Ingestion:** time, CPU, memory, database size and rows written.
   - **Lookups:** listed entries, their subdomains, and parents never
     accused.
   - **Faults on the real data:** truncation, invalid UTF-8, malformed
     entries, a killed sync, and a cut-off file.
   - **Re-key and GC.**
   - **JSON inspection:** field names, types and timestamp ranges. Values are
     never printed.
5. **Expiry:** a second `txt` download at least a day later. Then
   `run_eval.ts --feed <first> --next-feed <second>` measures what was added and
   removed. Where the JSON carries dates, check that removed entries are about
   6 months old, matching the stated retention.
6. **Set the resource limits from these measurements** (T553):
   - `maxBytes` ≈ 4 × the measured download;
   - `maxEntries` ≈ 3 × the measured N;
   - `maxLineLength` = the observed maximum, at most 300;
   - the entry floor and R, A, K and ε from the observed churn;
   - `gcRowsPerRun` from the daily write budget.

   You review these values. They aren't frozen until G7.

**Throughout:**

- **No listed domain is visited, resolved or opened.** The tools never do it.
  Nobody opens entries from the file by hand.
- Reports contain counts only.
- Copies stay in `%LOCALAPPDATA%\phishguard-eval\cert-pl-warning-list\`, outside
  the repository. They're deleted at the end of the evaluation unless
  production use is approved.

---

## 5. Ingestion is not detection

Looking a source up against its own entries proves that **ingestion is
correct**: what the list says is what the store answers. It says **nothing**
about how many Israeli phishing sites the list catches, or how many
legitimate sites it wrongly lists.

That needs the **independent corpus** (T522, with labels from channels the
source doesn't feed: corpus-protocol §3), measured on the development split,
and then **once** on the sealed holdout after the thresholds are frozen (G7,
G8). `holdoutAccess()` keeps the holdout closed until then.

---

## 6. What local-first cannot establish

- Hosted D1 behaviour: A1–A5, A11, rows read and written, and latency.
- Hosted workerd behaviour: `URL`, CPU and memory.
- Cloudflare's logging and analytics surfaces (P1–P3).
- Any Free-plan claim beyond the projection in §3.

These need a hosted step (T550, T551, T554), which isn't authorised. G2b and
G3b can't be completed without one, or without an alternative you approve.

---

## 6. Credential isolation (found and fixed 2026-11-25)

**The defect.** Two runs printed *"Using secrets defined in .dev.vars"*, so the
application's `server/.dev.vars` was loaded into the local proxy even though the
code passed `envFiles: []`. Cause, read in wrangler 4.165.0 (`getVarsForDev`):
`.dev.vars` is resolved **next to the config file**, and the lookup is skipped
only when `envFiles` is **non-empty**: an empty list is treated as unset. Nothing
was transmitted (remote bindings were off and the values stayed in the local
process), but the isolation I had claimed did not exist, and a test that
asserted `envFiles: []` gave false assurance.

**The fix, three independent layers** (`staging/eval/isolation.ts`):

1. **A dedicated directory.** The staging config now lives in `staging/env/`
   with no `.dev.vars`. A test asserts that the directory holds exactly
   `wrangler.toml` and `staging.env`.
2. **An explicit, empty env file** (`staging/env/staging.env`), which switches the
   `.dev.vars` lookup off.
3. **A restricted environment.** Evaluation entry points drop every variable not
   on an allow-list (paths, temp, profile folders): no `CLOUDFLARE_*`,
   `WRANGLER_*`, tokens or keys. The store also restricts `process.env` while the
   proxy starts, and restores it.

Plus a **runtime check**: after the proxy opens, its bindings must be exactly the
declared ones, or the store closes and refuses.

**The canary test** (`test/intel/staging_isolation.test.ts`, synthetic canaries
only): the **control** shows the old setting really did load a `.dev.vars` beside
the config; with the new setting, a canary in a `.dev.vars` **beside the config**
and canaries in the **process environment** (with wrangler's own
process-environment switch turned on) never reach the proxy. No real secret is
read, printed or copied by any test.

---

## 7. Real feed: initial measurements (single snapshots)

**Source:** CERT Polska Warning List, `domains.txt`. These are **initial**
measurements of one download, not longitudinal ones (§8).

| | |
|---|---|
| Download 1, 2026-11-25 10:01 UTC | 2,661,358 bytes, gzip, no `Content-Length`. `Last-Modified` 10:00:07 |
| Entries | **127,149**; 0 duplicates, comments or invalid UTF-8; 0 rejected by our hostname validation |
| Shape | label depth 0: 94,809; 1: 32,157; 2: 136; 3 or more: 47. 250 TLDs (com 31,669, shop 15,576, sbs 9,937, cyou 6,260, net 5,796). 1 `.il` entry; 271 IDN entries |
| Redundancy | 20,252 entries sit under another listed entry; 105,127 distinct registrable domains (largest group 440) |
| Quarantine zones | **0** entries in `gov.il`, `idf.il` or `muni.il` |
| Longest line | 117 characters |
| `domains.json` (10:32 UTC) | 22,635,316 bytes; 127,209 records with `DomainAddress`, `InsertDate`, `DeleteDate`, `RegisterPositionId`; every timestamp has an explicit UTC offset |
| Text versus JSON | The text list is the **active** entries: 45 records carry a `DeleteDate`, and none of them is in the text. The oldest active entry is 184 days old, consistent with the stated six months. Per-entry listing time exists **only in the JSON** (plan A8 settled) |
| Category | **The source publishes none.** `sourceCategory` is therefore `null`, and the display description is ours (§11) |

### 7.1 Ingestion and matching: Node SQLite vs local D1

| Quantity | **Node SQLite** (writes *estimated* from the documented index rule; reads a *lower bound*) | **Local D1** (D1's own `meta` counters, *measured locally*) |
|---|---|---|
| Initial ingestion, rows written | 1,017,454 (8.0 per entry) | **1,017,694** (the scheduled run's first cycle) |
| Initial ingestion, rows read | not meaningful | 381,815 |
| Database size | 66.0 MB | 66,093,056 bytes |
| Initial ingestion time | 70 s Node CPU (RSS 454 MB) | 1,269,839 ms wall (SQL runs in workerd: Node CPU is not the cost) |
| Heartbeat (unchanged list) | 3 writes, 156 ms | n/a |
| Changed sync (+28 / −28 real) | simulated 1% churn: 12,724 writes, 127,153 rows read, 7.0 s CPU. A small sync (+1 or −1): about 5.5 s CPU, about 127 k rows read | **289 rows written** (about 10.3 per replaced entry), 127,461 rows read, 7.3 s wall |
| One lookup | 1.14 ms, 0 rows written | 13.5 rows read measured on synthetic data (2,000 entries) |
| Re-key | 1,017,717 writes; 120.6 MB during rotation | not run on real data |
| GC after re-key | 770,549 writes (estimated) | about 1 write per deleted row (synthetic), against an estimate of 1.8 |
| JS cost per entry | parse and validate 13.4 µs; HMAC 28.2 µs; SHA-256 of the file 2.33 ms | |

A first full **local D1** evaluation on real data **crashed** (§9): its
lookups, faults and rotation were measured on Node SQLite only, plus synthetic
local D1.

### 7.2 Behaviour on the real list (Node SQLite; 500 sampled entries × 4 lookups)

- Every sampled entry matched itself and a subdomain of itself, with the right
  source and generation. **0** parent or sibling accusations. 82 sibling matches,
  all because a parent was itself listed.
- Removed entries stopped matching. Lookups wrote **0** rows.
- HTTP 503 and a dropped connection left the active list untouched; the source
  read stale, then fresh after one good sync.
- Quarantine, tested with three invented `gov.il` probe names: a held entry
  read *pending review*, never no-match; an unauthorised reviewer and a missing
  rejection reason were refused; release and reject took effect from the next
  generation; two audit rows; escalation after 72 h never decided.
- Re-key: 200 of 200 lookups matched during it; removing a key too early made the
  source *unavailable*, not no-match.
- Truncated (with a declared length), invalid-UTF-8 and malformed-entry
  downloads, and a killed sync, left the active list untouched. **A cut-off list
  with no declared length did not: see §10.**

---

## 8. Real feed: longitudinal observations (reported apart)

Started 2026-11-25 with `staging/eval/observe_feed.ts` through the gated
downloader (30 minutes between **any** two downloads). Every record is counts
only. **Nothing here is a daily rate.**

First four snapshots, 10:01 to 14:26 UTC (**4.4 hours, 3 intervals**):

| | Min | Median | Max |
|---|---|---|---|
| Interval spacing | 51 min | 61 min | 152 min |
| Entries added in an interval | 28 | 34 | 74 |
| Entries removed in an interval | 28 | 44 | 126 |
| Added, as a share of the list | 0.02% | 0.03% | 0.06% |
| Removed, as a share of the list | 0.02% | 0.03% | 0.10% |
| List size | 127,087 | 127,179 | 127,179 |

The content changed in **every** interval. The source regenerated the text
about every 30 minutes. For 39 entries first seen after the JSON was taken, our
first sight came **32 to 45 minutes** after the source's `InsertDate`. That is
our latency, bounded below by download spacing and the source's regeneration
interval; it is **not** the source's detection latency.

**Not concluded:** a daily churn rate, a weekly pattern, the mass-change
thresholds. The tool proposes thresholds only after **7 days**
(`analyse_observations.ts`). The observer continues; the final figures are in
tasks.md.

**Update, 2026-11-25, 17:57 UTC (round 9): 9 snapshots over 7.9 hours, 8
intervals.** Still **no daily rate**; the 7-day minimum is far off.

| | Min | Median | Max |
|---|---|---|---|
| Interval spacing | 30 min | 51 min | 152 min |
| Entries added in an interval | 0 | 30 | 74 |
| Entries removed in an interval | 15 | 28 | 126 |
| Added, as a share of the list | under 0.01% | 0.02% | 0.06% |
| Removed, as a share of the list | 0.01% | 0.02% | 0.10% |
| List size | 127,057 | 127,081 | 127,179 |

**All 8 intervals changed, and all 9 TXT snapshots have different content
hashes.** That matters for the confirmation rule: a mass delisting that waits
for *identical* content to repeat K times would never be confirmed against this
source ([plan.md](plan.md) §4.7.1).

---

## 9. The local D1 crash (ECONNABORTED)

**Evidence.** `TypeError: fetch failed`, cause `write ECONNABORTED`, thrown while
undici wrote a request body, inside `MeteredD1.batch` during `stageChanges`. It
happened once, during a 127 k-entry run that overlapped a second miniflare
instance. The same code then completed two scheduled cycles.

**Diagnostic** (`staging/eval/d1_diagnostic.ts`, synthetic rows, one scratch local
D1, run with the real sync's batch shape of 500 statements and five indexes):

| Test | Result |
|---|---|
| A. 30 back-to-back 500-statement batches | **0 failures** |
| B. Idle gaps of 0.9 s, 1.1 s and 6 s | **0 failures** (miniflare closes idle sockets after 1 s, before workerd's 5 s) |
| C. Batches of 500 and 2,000 statements | **0 failures** |
| D. **Two instances at once**, 20 batches each | **4 failures in 40 batches**, all `ECONNRESET` |
| E. One instance with all 12 cores saturated, 20 batches | **0 failures** |

**Conclusion.** The trigger is **two simultaneous local D1 instances**, not batch
size, idle time or CPU load. The mechanism inside miniflare and workerd was
**not** established. E's sample is small (20 batches), so CPU contention is not
excluded; it is only not reproduced.

**Fix, targeted at the trigger** (`local_d1_guard.ts`):

- **One local D1 instance at a time**, enforced by a lock file with stale-lock
  detection. A second is refused with a clear message.
- A transport failure becomes a typed `LocalD1TransportError` ("the outcome is
  unknown"). The scheduler records it, reopens the store and carries on: a sync is
  crash-safe, so the next one recovers.
- **No blind write retry.** After a reset the batch may or may not have applied.

**Verification** (smaller, controlled, as asked): the lock refuses a second
instance (tests), and a single-instance 20,000-entry **synthetic** evaluation on
local D1 ran alone, start to finish, **without a crash** (11 minutes: 160,047 rows
written at 8.0 per entry, a re-key of 160,097 writes, lookups 81 of 81 matching
during it). It also exercised the new mass-delisting behaviour on D1: the cut-off
list withheld 8,021 removals, **50 of 50** dropped entries still matched, the source
read degraded, and the first good fetch recovered. **A full real-data local D1 run
was not repeated**, so the real-data D1 figures for lookups, faults and rotation
remain Node SQLite only.

---

## 10. Mass delisting (found in the real-data fault run, fixed 2026-11-25)

**What the two reports said, reconciled.** The detailed run showed a cut-off
download **with no declared length** activating a generation that removed
**50,880 of 127,179** indicators. The later summary said failed downloads
"left the active list untouched". Both were true of different cases:

- A truncation **with** a `Content-Length`, invalid UTF-8, or a high
  malformed-entry rate is detected, **fails**, and leaves the active list untouched.
- A truncation with **no** length parses cleanly and passes every structural
  check. The design (plan §4.7, F3) then **applied its removals eagerly** and
  only flagged the source `incomplete`.

**Fixed.** A suspected mass delisting (removals above R) now activates a
**`withheld`** generation that applies **nothing**: the last trusted list stays in
force, the source reports `incomplete: mass_delisting_unconfirmed`, matches keep
showing, and the change applies only after K identical re-fetches. A delisting
at or below R still applies at once. The confirmation procedure is in plan §4.7.
The real-data fault check now asserts that every entry the cut-off file dropped
**still matches**, the source reads degraded, and the first good fetch recovers
(**1** fetch, not 3).

This reverses part of the design that G2a approved. The change is recorded as
F9 (reported as "F6") in [security-review.md](security-review.md) and needs your re-confirmation.

---

## 11. Source category and listing times

- **`sourceCategory` is nullable.** CERT Polska publishes no category. It is
  stored and served as `null`. Our own wording is a separate field,
  `displayDescription` ("This domain appears on the CERT Polska Warning List"),
  identified as ours in the contract. Existing evaluation databases used a
  placeholder category and must be recreated.
- **TXT** stays the routine active-list feed. **JSON** supplies the source's
  per-entry listing time, and is downloaded sparingly inside the same 30-minute
  cadence and 64 MiB cap. The tooling (`listing_times.ts`) never fabricates a
  time: an entry the source gives none for is `null`, and our download time is
  never used as one.

---

## 12. Free versus Paid: projection from §7, local only

Unchanged by the new work, restated with the real numbers: the Free plan cannot
carry the **initial ingestion** (1.02 M writes against 100 k a day) or a
**key rotation** within a day, and cannot run a changed sync as a hosted cron
(seconds of CPU against 10 ms). Incremental writes (about 290 to 650 per sync)
fit. Reads (about 127 k per changed sync) exceed 5 M a day at 48 syncs and fit
only at about 39 or fewer. Workers Paid, at $5 a month, is inside every included
amount for this list. Overage prices were not recorded. These are projections,
**not hosted verification**.

---

## 13. Retention and deletion periods (approved 2026-11-25, round 9)

**Approved by the owner on 2026-11-25 (round 9), "with earlier deletion when
required by the evaluation-use limits".** Applied as: the periods below are
**maxima**. Data is deleted **sooner** when the source's evaluation-use terms,
the licence-register review date, a withdrawn approval or a download-limit
change so require, and the date of that event is recorded here. The licence's
own limit is the hard stop: **everything below is deleted by 2027-02-23 unless
production use is approved.**

| Item | Where | Keep | Then |
|---|---|---|---|
| Raw TXT snapshots | `%LOCALAPPDATA%\phishguard-eval\cert-pl-warning-list` | **30 days**, rolling | Delete. Counts-only logs stay |
| Raw JSON snapshots (22 MB) | same | **14 days**, but the newest two always | Delete |
| Observation and sync logs (counts only) | same | Until the evaluation ends | Keep with the reports |
| Evaluation databases and local D1 directories | same, and `synthetic-eval` | **14 days** after the report they support is accepted | Delete, **with their HMAC key files** |
| Scratch databases (tests, diagnostics) | temp and `d1-diagnostic` | Delete after each run | |
| Corpus items and CrUX candidates | `...\phishguard-eval\corpus` | Until the G8 holdout run, **plus 90 days** | Delete. Only the holdout seal (a SHA-256) is committed |
| Raw CrUX download | `corpus\raw` | Until annotation completes, **90 days at most** | Delete |
| Anything the licence governs | all of the above | **Never past 2027-02-23** | Delete unless production use is approved |

Nothing downloaded or any evaluation database is ever committed.

**Execution:** no deletion has been carried out yet; every item is within its
period. A deletion pass (counts-only report) is a task for the end of the
observation window ([tasks.md](tasks.md), round 9).

---

## 14. Delisting confirmation checked against the real snapshots (round 10, counts only)

The rule of plan §4.7.2 (`evaluateCorroboration`) was run against the **real**
TXT snapshot of 10:01 UTC and the **real** JSON snapshot of 10:32 UTC (published
10:30:10 UTC, 127,209 records), with suspicions **simulated** by cutting files.
No network access; counts only.

| Simulated fault | Rule outcome | Counts |
|---|---|---|
| TXT cut off at 60% (the last 50,860 entries "removed") | **contradicted** | 50,849 of 50,860 still active in the JSON; 11 absent; 0 with a DeleteDate; JSON complete (76,276 of 76,289 stable entries active) |
| TXT **and** JSON cut at the same point (a fault upstream of both) | **corroborated** | The rule cannot tell. A 40% change is above the **provisional automatic ceiling of 10%**, so it would need an operator; below the ceiling this is the documented residual risk |
| TXT cut as above, JSON truncated to half | **contradicted** | the suspected entries are still present in the remaining half |

**What this shows:** the JSON refutes a TXT-only cut-off, and a fault shared by
both formats is not detectable by format comparison alone, which is why the
ceiling exists (owner, round 10: "JSON corroboration is independent in format,
not origin").

**Local wiring:** `staging/eval/scheduled_sync.ts` now passes the newest JSON
snapshot already on disk (`staging/eval/corroboration_source.ts`) to the sync,
so corroboration spends no download of its own. The scheduled sync has **not**
been re-run on real data this round: no suspicion has occurred, and the rule is
verified on synthetic faults (27 tests) and on the real snapshots above.
**G9 stays blocked until the rule is verified on real data in staging.**

---

## 15. Cumulative churn checked against the real snapshots (round 11, counts only)

The window limit of plan §4.7.3 (10% over 24 h) was compared with the **real**
snapshots already on disk. No network access; no value printed.

| Observed | Figure |
|---|---|
| Snapshots / observed span | 15 / 10.9 h (**not extrapolated** to a day) |
| Windows evaluated | 105 (every start and end pair within 24 h) |
| Worst **gross removed** share inside any window | **0.26%** of the list at the window start |
| Worst **gross added** share inside any window | **0.33%** |

Both are far below the provisional 10%. This is an **observation, not a frozen
threshold**: the span is under 11 hours, and the thresholds wait for at least
7 days. The mass-addition and cumulative rules are verified on synthetic faults
(`mass_change_confirmation.test.ts`); **no real mass addition has occurred**, so
**G9 stays blocked** until the whole rule is verified on real data in staging.
