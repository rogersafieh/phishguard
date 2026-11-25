# Feature 005 — implementation plan

**Spec:** [spec.md](spec.md) · **Branch:** `005-threat-intelligence`
**Status:** 005-M0 design. **Nothing here is implemented.** Every Cloudflare
and Dart behaviour this design depends on is listed in §8 as an assumption to
verify before code relies on it.

---

## 1. Constitution check (v2.3.0, text pending G1)

| Principle / constraint | Compliance |
|---|---|
| I. PRD traceability | FR-25 is created by Amendment 003 before any code; every file maps to a task |
| II. Privacy, explicit consent | A separate single-use consent shows the exact hostname. **Only the hostname** is transmitted (D10), and it never leaves our infrastructure |
| III. Security | Feed input is treated as untrusted ([security-review.md](security-review.md)); client input is re-validated on the server; no new client secret |
| IV. No false certainty | `threat_intelligence_match` only. Absence is a limitation; *unsupported* is never a no-match; *pending review* is uncertainty, never a no-match |
| V. Hebrew-first | All copy is in [consent-wording.md](consent-wording.md); a source's category, when it publishes one, is shown verbatim with a Hebrew gloss; PhishGuard's own `displayDescription` is shown as ours |
| VI. Data minimisation | Hostname-only request; read-only lookup; HMAC-keyed queries (§3.2); nothing persisted |
| VII. Engineering quality | Every integrity scenario in §4 has a named test; shared hostname vectors bind client and server |
| VIII. Scope | `Should`; hidden until G9; not an MVP gate |
| IX. Verified development | A measured-cost study (§7) replaces estimates before any commitment |
| Threat-intelligence sources | Per-source preconditions, isolation, atomic activation, licence register, vocabulary, granularity, states, quarantine |
| FR-24 path | Untouched. The intel module may call `src/url/` pure functions; the reverse is forbidden and tested |

---

## 2. Components

```
server/src/intel/                         (M2-L, implemented; nothing under src/url/ changes)
  types.ts, alerts.ts       shared vocabulary; local source-side-only admin alerts
  hostname/                 server re-validation, request schema, candidate keys
  crypto/keyring.ts         HMAC keying and content hashing
  store/                    D1-shaped interface; schema and migrations
  sources/                  descriptors, the strict domain-list parser, the catalogue
  register/                 licence-register mirror and gate
  review/                   high-impact set; owner-only decisions; 72 h escalation
  sync/                     lease, revert/recover, diff, gates, staging, generations,
                            run, rollback, GC, re-key
  lookup/                   reader query, check, response schema (read-only)
  eval/partition.ts         M1 split and seal (evaluation tooling; not runtime)
server/src/routes/intel_check_url.ts      the endpoint — M4 (T570), NOT built
lib/domain/intel/                         hostname extraction + normalisation; request
lib/data/intel/ada_host_parser.dart       ada over dart:ffi
third_party/ada/ + android/app/src/main/cpp/   vendored ada 3.4.4 and its NDK build
lib/features/intel/                       paste, host choice, consent, result — M4, NOT built
```

There's one D1 database **per source** (`intel_<sourceId>`), plus
`intel_control` for the licence-register mirror, the high-impact watchlist,
global switches, and the review audit trail. Free allows 10 databases at 500 MB
each; Paid allows 10 GB each.

The server's `hostname/` module **reuses** `src/url/psl.ts`
(`registrableDomainOf`, `hasListedSuffix`) and `src/url/il_zones.ts`
(`isRestrictedZone`) as pure imports. It changes neither.

---

## 3. Data model (per-source database)

### 3.1 Tables

```sql
CREATE TABLE control (              -- exactly one row
  singleton         INTEGER PRIMARY KEY CHECK (singleton = 1),
  active_gen        INTEGER NULL,           -- NULL until first activation
  lease_token       TEXT    NULL,           -- random per acquisition
  lease_fence       INTEGER NOT NULL DEFAULT 0,  -- +1 on every acquisition
  lease_expires_at  INTEGER NULL,           -- unix ms
  last_success_at   INTEGER NULL,           -- last sync that CONFIRMED the active content
  last_attempt_at   INTEGER NULL,
  last_error_code   TEXT    NULL,
  key_version       INTEGER NOT NULL,       -- HMAC key the ACTIVE generation is keyed under (§3.5)
  rotation_to       INTEGER NULL            -- set only while a re-key is in progress
);

CREATE TABLE generations (
  gen_id              INTEGER PRIMARY KEY AUTOINCREMENT,  -- never reused (A2)
  parent_gen          INTEGER NULL,          -- active_gen when this was allocated
  lease_fence         INTEGER NOT NULL,      -- fence of the job that created it
  status              TEXT NOT NULL CHECK (status IN
                        ('staging','validated','active','superseded',
                         'reverting','reverted','failed')),
  kind                TEXT NOT NULL CHECK (kind IN ('full','removals_only','withheld','rekey')),
  completeness        TEXT NOT NULL CHECK (completeness IN ('complete','incomplete')),
  incomplete_reason   TEXT NULL,
  key_version         INTEGER NOT NULL,
  content_sha256      TEXT NOT NULL,
  source_published_at INTEGER NULL,          -- only if the source states one
  fetched_at          INTEGER NOT NULL,
  entry_count         INTEGER, added_count INTEGER, removed_count INTEGER, held_count INTEGER,
  created_at INTEGER, activated_at INTEGER NULL, closed_at INTEGER NULL
);

CREATE TABLE indicators (
  key_hmac          TEXT NOT NULL,     -- HMAC-SHA256(k[key_version], match_type ‖ 0x00 ‖ host)
  key_version       INTEGER NOT NULL,
  match_type        TEXT NOT NULL CHECK (match_type IN ('exact_host','domain_and_subdomains')),
  display_value     TEXT NOT NULL,     -- the canonical host/domain as the SOURCE published it
  source_category   TEXT NULL,         -- the source's own category verbatim; NULL when it publishes none (2026-11-25)
  source_listed_at  INTEGER NULL,
  added_gen         INTEGER NOT NULL,
  removed_gen       INTEGER NULL,
  PRIMARY KEY (key_hmac, added_gen)
);
CREATE INDEX ix_ind_key ON indicators (key_hmac);

CREATE TABLE observations (           -- OUR first activated observation; survives churn
  display_value        TEXT NOT NULL,  -- keyed by the SOURCE's value, so a re-key doesn't reset it
  match_type           TEXT NOT NULL,
  first_observed_gen   INTEGER NOT NULL,
  first_observed_at    INTEGER NOT NULL, -- fetched_at of that activated generation
  present_at_bootstrap INTEGER NOT NULL, -- 1 if already listed in our first generation
  PRIMARY KEY (match_type, display_value)
);
-- No last_observed_at: refreshing it would rewrite every row on every sync.

CREATE TABLE held_listings (          -- high-impact additions awaiting human review (§5)
  hold_id           INTEGER PRIMARY KEY AUTOINCREMENT,
  match_type        TEXT NOT NULL,
  display_value     TEXT NOT NULL,
  source_category   TEXT NOT NULL,
  source_listed_at  INTEGER NULL,
  trigger           TEXT NOT NULL CHECK (trigger IN ('restricted_zone','watchlist')),
  -- Generation-versioned, like indicators (§3.3), so staged changes stay invisible
  -- and a revert can undo them:
  held_gen          INTEGER NOT NULL,  -- the generation whose diff created the hold
  withdrawn_gen     INTEGER NULL,      -- the generation in which the source dropped the value
  materialised_gen  INTEGER NULL,      -- the generation that added the released indicator
  held_at           INTEGER NOT NULL,
  -- Human decisions are NOT generation-versioned: they're recorded, audited acts.
  decision          TEXT NULL CHECK (decision IN ('released','rejected')),
  decided_at        INTEGER NULL,
  decided_by        TEXT NULL,         -- reviewer identity; never automatic
  decision_reason   TEXT NULL,         -- REQUIRED for 'rejected'
  escalated_at      INTEGER NULL,      -- set when the review deadline passed (§5.3); decides nothing
  CHECK (decision IS NULL OR (decided_at IS NOT NULL AND decided_by IS NOT NULL)),
  CHECK (decision IS NOT 'rejected' OR decision_reason IS NOT NULL),
  CHECK (materialised_gen IS NULL OR decision = 'released')
);

CREATE TABLE hold_keys (              -- a hold's lookup keys, one per HMAC key version (§3.5)
  hold_id     INTEGER NOT NULL REFERENCES held_listings(hold_id),
  key_version INTEGER NOT NULL,
  key_hmac    TEXT NOT NULL,
  added_gen   INTEGER NOT NULL,       -- the hold's own generation, or the re-key generation
  PRIMARY KEY (hold_id, key_version)
);
CREATE INDEX ix_hold_key ON hold_keys (key_hmac);

CREATE TABLE rejected_content (       -- whole feed contents we rolled back or refused
  content_sha256 TEXT PRIMARY KEY, gen_id INTEGER, reason TEXT, at INTEGER
);

CREATE TABLE hold_decisions (         -- append-only audit of review decisions (added 2026-11-25, F2)
  hold_id INTEGER PRIMARY KEY, held_gen INTEGER, match_type TEXT, display_value TEXT,
  source_category TEXT, decision TEXT, decided_at INTEGER, decided_by TEXT, decision_reason TEXT
);                                    -- written with the decision; revert, rollback and GC never touch it
```

The reader query (§3.4) also returns `control.key_version`. A keyring without
that version makes the source `unavailable: query_failed`, never a silent
no-match. A rollback sets `key_version` to the target's (F5).

`rejected_content` was called `quarantine` in the first M0 draft. It was
renamed so that "quarantine" refers only to the high-impact listing holds (§5)
and the two can't be confused.

### 3.2 Why indicators are keyed by HMAC

The lookup must bind a user-derived hostname as query parameters. If any
Cloudflare analytics or tracing surface recorded bound parameter values (A6,
unverified), user hostnames would land in an analytics store, which Constitution
v2.3.0 forbids. Keying every indicator and every candidate by
`HMAC-SHA256(k, match_type ‖ 0x00 ‖ canonical host)` means **no user-derived
plaintext reaches the database layer**, in data or in parameters. The key lives
in the Workers secrets store. `display_value` holds only the source's own
published value, never a user's.

This is defence in depth, not anonymity. Anyone holding the key can test
candidates, so the key is scoped to these databases and rotatable (§3.5).

### 3.3 Visibility rule

A row is visible in generation `G` iff
`added_gen ≤ G AND (removed_gen IS NULL OR removed_gen > G)`.

This numeric rule is correct **only under the linear-history invariant (I4)**:
no generation numbered above the active one may retain un-reverted rows when a
new generation is allocated. Without I4, the additions of a rolled-back
generation would reappear in every later generation. §4.5 explains how I4 is
kept.

### 3.4 Reader query: one statement, one snapshot

```sql
SELECT c.active_gen, c.key_version, g.fetched_at, g.completeness, g.incomplete_reason,
       c.last_success_at,
       i.match_type, i.display_value, i.source_category, i.source_listed_at,
       o.first_observed_at,
       (SELECT COUNT(*) FROM hold_keys k JOIN held_listings h ON h.hold_id = k.hold_id
         WHERE k.key_hmac IN (?1, …, ?n)
           AND h.held_gen <= c.active_gen                                    -- hold is live
           AND (h.withdrawn_gen IS NULL OR h.withdrawn_gen > c.active_gen)   -- still listed
           AND h.decision IS NOT 'rejected'
           AND (h.materialised_gen IS NULL OR h.materialised_gen > c.active_gen)
       ) AS pending_holds
FROM control c
LEFT JOIN generations g ON g.gen_id = c.active_gen
LEFT JOIN indicators  i ON i.key_hmac IN (?1, …, ?n)
                       AND i.added_gen <= c.active_gen
                       AND (i.removed_gen IS NULL OR i.removed_gen > c.active_gen)
LEFT JOIN observations o ON o.match_type = i.match_type AND o.display_value = i.display_value
WHERE c.singleton = 1;
```

- The active generation is resolved **inside** the statement, so a reader can
  never combine one generation's pointer with another generation's rows. The
  response reports the generation it actually used.
- `pending_holds > 0` produces the `pending_review` condition. The response
  discloses neither the number of holds nor their content (spec §4).
- **A released hold keeps counting as pending until its indicator is active**
  (`materialised_gen ≤ active_gen`). Release and activation are separate
  events, and without this rule the gap between them would be a silent no-match
  (T514 finding I1).
- A hold's withdrawal and materialisation are generation-versioned. A staged
  change is invisible until its generation activates, and a revert clears it
  (T514 finding I2).
- **Candidate count.** For a hostname with `d` labels above its registrable
  domain, there are `d + 2` keys: one `exact_host`, plus one
  `domain_and_subdomains` for each of the host and its ancestors, down to the
  registrable domain. During a re-key both key versions are bound, so `2(d + 2)`.
- **Long hostnames.** When the keys exceed 90 parameters, the lookup splits them
  across statements in **one `batch()`**, which D1 documents as a transaction
  (A1). Every statement then resolves the same `active_gen`, and the response
  asserts that they agree (A11). No candidate is ever dropped to fit a limit,
  because a dropped candidate would be a silent false negative.

### 3.5 HMAC key rotation (privacy item P4)

Rotation reuses the normal activation pipeline instead of mutating rows in place.

1. The owner adds key `v+1` to the secrets store. `control.rotation_to = v+1`.
2. A re-key job, holding the lease, builds a generation of `kind = 'rekey'`.
   For each indicator visible in the active generation it adds a row keyed
   under `v+1` (`added_gen = G`) and marks the `v` row `removed_gen = G`. So
   readers at the old generation see the `v` rows, readers at `G` see the
   `v+1` rows, and a revert of `G` restores the `v` rows exactly. Holds aren't
   versioned by generation, so each live hold gains a `hold_keys` row under
   `v+1`. Those rows are harmless before `G` activates, because the old keys
   still match. The generation activates by the same CAS, which also sets
   `control.key_version = v+1`.
3. Lookups bind candidates under **every key in the keyring**, so a check made
   during the rotation can't miss. Outside a rotation the keyring has one key.
4. After activation and one rollback horizon `H`, rows under `v` are
   garbage-collected along with `v`'s `hold_keys` rows, `rotation_to` is
   cleared, and key `v` is deleted from the secrets store. **User lookup data
   plays no part in rotation:** the lookup path only reads, and rotation only
   rewrites source indicators.

A rollback across a re-key is refused once key `v` is deleted. Before then it's
allowed, and lookups keep binding both versions.

---

## 4. Ingestion integrity

### 4.1 Invariants (each one has a test)

| # | Invariant |
|---|---|
| **I1** | Readers see only rows visible at the `active_gen` resolved within their own statement |
| **I2** | Every staged row has `added_gen > active_gen`; every staged removal has `removed_gen > active_gen`. **Staged data is invisible by construction** |
| **I3** | Activation is one transaction whose pointer move is a compare-and-set; its status updates are conditional on that CAS having taken effect |
| **I4** | **Linear history:** no new generation is allocated while any generation above `active_gen` is not `reverted` |
| **I5** | **Fencing:** every write by a sync job is conditional on that job still holding the lease, by token *and* fence |
| **I6** | **Recovery precedes allocation:** a job reverts every residue above `active_gen` before allocating |
| **I7** | Generation identifiers are never reused |
| **I8** | The lookup path never writes |
| **I9** | **No silent negative:** a high-impact addition is either an active indicator or a `pending` hold. It is never dropped without a recorded human decision |

### 4.2 The sync state machine

```
acquire lease (CAS) ──fail──▶ exit: skipped_concurrent        (no writes)
   │
recover: revert every generation > active_gen that is not 'reverted'   (I6, I4)
   │
fetch ──fail──▶ record last_error_code; exit                   (active untouched)
   │
hash == active.content_sha256 ──▶ heartbeat: last_success_at = now; exit (no new gen)
hash ∈ rejected_content        ──▶ exit: rejected_content
   │
allocate gen G (status 'staging', parent = active_gen, fence = lease_fence)
   │
stage diff vs parent in fenced chunks        (I2, I5)
   │   additions in the high-impact set ──▶ staged as holds, not indicators   (§5, I9)
   │   released holds still in the feed ──▶ indicator staged; materialised_gen = G
   │   live holds no longer in the feed  ──▶ withdrawn_gen = G
   │   rejected holds still in the feed  ──▶ left excluded (a recorded human decision)
   │
validate ──fail──▶ status 'failed'; revert G; exit
   │
activation gates (§4.7) ──▶ full │ removals_only │ withheld │ rekey
   │
activate (one transaction, CAS)              (I3)
   │
post-activation: write observations (idempotent); alert on new holds; GC (bounded); release lease
```

**As implemented:** the activation gates (§4.7) are evaluated on the computed
diff *before* allocation, so a withheld addition is never staged at all. The
structural, parse-error, entry-floor and replay checks run before allocation
too, so a failed fetch allocates nothing. Observations are written inside the
activation transaction itself, so an active indicator always has its
first-observed time.

Hold changes staged under `G` follow the same visibility discipline as
indicators: they take effect only once `G` is active. A reverted `G` deletes the
holds it created and clears the `withdrawn_gen` and `materialised_gen` values
it set.

### 4.3 The nine required scenarios

| Scenario | Handling | Test |
|---|---|---|
| **Concurrent sync jobs** | The lease is acquired by `UPDATE control SET lease_token=:t, lease_fence=lease_fence+1, lease_expires_at=:e WHERE singleton=1 AND (lease_token IS NULL OR lease_expires_at < :now)`. Only `meta.changes = 1` wins. Losers exit having written nothing. Every later write carries `AND EXISTS (SELECT 1 FROM control WHERE lease_token=:t AND lease_fence=:f)`, so a job whose lease expired mid-run becomes a no-op (I5). The TTL comfortably exceeds the maximum run time and is renewed between chunks | Two jobs started together: exactly one generation, no interleaved rows. A job whose lease is stolen mid-staging: its later writes change zero rows |
| **Interrupted and partially completed updates** | Staged rows are invisible (I2). The generation stays `staging`. The next job's recovery reverts it: it deletes the indicators and holds (with their `hold_keys`) created at `G`, and clears every `removed_gen`, `withdrawn_gen` and `materialised_gen` equal to `G`. All are fenced and naturally idempotent. It then marks the generation `reverted` | Kill the job after every chunk boundary in turn: the reader output is identical to before, and the next run recovers |
| **Idempotent retries** | The content hash decides. Unchanged content is a heartbeat with no new generation. Activation is a CAS on `active_gen = parent`; a retry after a lost response re-reads `control` and treats `active_gen = G` as success. Revert, observations, holds and GC are idempotent by construction | Replay every step twice: one generation, the same final state |
| **Generation identifier reuse** | `AUTOINCREMENT` (A2). Rows are never deleted while referenced; old generations become compact tombstones. Cross-source references always use `(sourceId, gen_id)` | Allocate, delete the highest row, allocate again: the new ID is strictly greater |
| **Rollback followed by another sync** | (a) One transaction CASes `active_gen` back to target `T`, which must be a retained, complete, non-rejected **ancestor**. It marks every generation above `T` as `reverting` and records their hashes in `rejected_content`. Readers are correct **immediately**: everything added above `T` is now invisible, and everything removed above `T` is visible again. (b) A fenced, idempotent physical revert, newest first. (c) I4 blocks any new generation until (b) finishes. (d) The next sync diffs against `T`, and rejected content is refused, so the rolled-back data isn't silently re-applied. Only the owner can release rejected content | Roll back G+2 → G, then sync: no row from G+1 or G+2 is visible at G+3. Re-fetching G+2's content is refused |
| **Readers querying during activation** | A single-statement snapshot (§3.4). Activation's CAS is one write. There is no read of the pointer separate from the rows. D1 read replication stays **disabled** in Feature 005 (A5) | A reader hammered during activation: each answer is entirely G or entirely G+1, never mixed, and reports which |
| **Expiry and legitimate mass delisting** | Entries leaving the feed are removed by the diff. A removal at or below the threshold is applied at once. A removal **above** it, with structural signals intact, activates a **`withheld`** generation (changed 2026-11-25): **nothing from that feed is applied**, the last trusted list stays in force, and the source is flagged `incomplete: mass_delisting_unconfirmed` until the suspicion is resolved by persistence plus JSON corroboration, or an operator (§4.7.2, §4.7.3). A removed entry is matched until then, never reported as a clean no-match. History is kept only for metrics and rollback | A legitimate 40% delisting: the trusted list stays, the state is `incomplete`, and the delisting is applied once K consistent re-fetches confirm it. A cut-off download with no length: `withheld`, the trusted list unchanged, then the first good fetch recovers. A truncated download **with** a declared length: `failed`, the active one untouched |
| **Bounded retention** | Rollback horizon `H`. GC deletes rows with `removed_gen ≤ min_retained_gen` and compacts generations older than `H` into tombstones. Tombstones are kept for audit and for `rejected_content` for a fixed period. Decided holds are retained for audit. Unchanged content creates no generation. Work per run is bounded. Storage watermark alerts fire at 50% and 80% of the per-database limit | Growth across simulated weeks stays bounded; a rollback target older than `H` is refused |
| **Stale and incomplete at once** | `stale` (from `last_success_at`), `incomplete` (from the active generation) and `pending_review` (from holds) are computed independently and reported together | A `removals_only` or `withheld` generation whose source then stops updating, with a pending hold on the host, reports all three conditions |

### 4.4 A failed synchronisation can't corrupt the active generation

This follows from the invariants, not from careful ordering:

- staged data is invisible (I2);
- the only write that changes what readers see is the activation CAS (I3);
- a job that lost its lease can't write (I5);
- residues are reverted before anything new begins (I6, I4).

Hold decisions (§5.3) are the one write outside sync. They only change a hold's
`state`. A release takes effect through the **next generation**, never by
writing an indicator directly.

### 4.5 Keeping the linear-history invariant

I4 holds because a generation above `active_gen` arises in only three ways:
staging, a failed validation, or a rollback. Each path leaves it in a status
that recovery reverts before allocating. The allocation statement is itself
conditional: it inserts only if no generation above `active_gen` has a status
other than `reverted`.

### 4.6 Timestamps

| Field | Meaning | Source |
|---|---|---|
| `source_listed_at` | When the **source** says it listed the entry | The feed, if it publishes one (A8) |
| `source_published_at` | When the **source** says it produced the file | The feed, if stated |
| `fetched_at` | When **we** downloaded it | Our clock |
| `first_observed_at` | The `fetched_at` of the earliest **activated** generation containing the entry | Our records |
| `present_at_bootstrap` | The entry was already present in our first generation, so `first_observed_at` says nothing about when it was listed | Our records |
| `held_at` | When we withheld a high-impact addition | Our records |

They're never substituted for one another. For a released hold,
`first_observed_at` is the fetch that first contained it, not the release time.
The evaluation reports hold-to-release time separately. It excludes
`present_at_bootstrap` entries from every latency metric.

### 4.7 Activation gates

The policy is asymmetric. **A removal can only reduce accusations; an addition
can only increase them.** So removals may be honoured eagerly, and additions
only after full validation.

| Check | On failure |
|---|---|
| HTTP status, `Content-Length` against bytes received, compression integrity, format | `failed`; active untouched |
| An over-long line | `failed` (a structural fault, not a bad entry) |
| An entry that is a public suffix, or isn't a canonical, accepted hostname under [hostname-vectors.v2.json](contracts/hostname-vectors.v2.json)'s server rules | **That entry is rejected** and counted as a parse error; the generation continues (spec §5, security review S6) |
| A parse-error rate above ε | `failed` |
| A source timestamp **older** than the active generation's (a replay) | `failed`, recorded in `rejected_content` |
| A source timestamp more than **1 hour ahead** of our clock (added 2026-11-25, security review F4) | `failed: published_at_in_future`. Otherwise one such fetch would make every later feed look like a replay |
| An entry count below the floor | `failed` |
| **Removals above R%**, with every structural check intact. **Checked first** (F3, F9) | **`withheld`**, `incomplete: mass_delisting_unconfirmed` (changed 2026-11-25). **Nothing from the feed is applied**, not the removals and not the additions: the last trusted generation stays in force. A **suspicion** records the suspected removals. Later feeds are observed against it (§4.7.2): the change is applied only when the removals **persist** over K counted observations **and** the source's JSON **corroborates** them, or an authorised operator accepts it. A feed that restores them refutes it. Identical re-fetches never count (changed 2026-11-25, round 10) |
| **Additions above A%**, or **above the new-hold flood limit** (a sudden mass addition, the poisoning direction) | **`removals_only`**: the diff's removals applied, its additions withheld, `incomplete: mass_addition_unconfirmed`, owner alerted. A **suspicion** records the suspected additions; they apply only when they **persist** over K counted observations **and** the JSON corroborates them as active and newly inserted, or an operator accepts (§4.7.3; changed round 11: identical-content confirmation is gone) |
| **Changes applied over a 24 h window** above the cumulative limit (several smaller steps; added round 11) | The same withholding as a single large feed, trigger `cumulative`; counted gross, against the list at the window start (§4.7.3) |
| **An addition in the high-impact set** | Not a gate failure. The addition becomes a **pending hold** (§5); the rest of the generation proceeds |

**Why a delisting is withheld, not applied (2026-11-25, F9; called "F6" in the round 8 and 9 reports).** A removal only
ever reduces accusations, which is why the first design applied removals
eagerly. Real data showed the cost: a list cut off mid-download, with no
declared length to compare, parsed cleanly and removed **50,880** of 127,179
indicators. Every one of those hosts then read as not listed. Withholding
costs only delay: a genuine mass delisting is applied once confirmed (§4.7.2),
and until then its entries keep matching and the source reports `incomplete`.

#### 4.7.1 Assessment: K identical downloads are not proof of completeness (round 9, 2026-11-25)

The owner accepted **K = 3 provisionally** and ruled that *repeated identical
downloads alone must not be treated as definitive proof of completeness*. This
assessment checks that against the real data. **Approved and implemented in round 10 as §4.7.2.**

**Finding 1: the identical-content test is the wrong test for this source.**
The CERT Polska list is regenerated every 30 minutes and changes in most
cycles. Of **9 TXT snapshots over about 8 hours, all 9 have different content
hashes; none of the 6 consecutive intervals was byte-identical**
([local-staging.md](local-staging.md) §8). So, as built:

- a **genuine** mass delisting would be **withheld indefinitely**, because the
  next feed is never byte-identical to the withheld one, and while it is
  withheld **nothing else from the feed is applied either** (the list stops
  following the source). That fails safe, but it is a **liveness failure**;
- the case that **would** confirm is a **frozen** source: a stuck generator or a
  cached object serving the same truncated file three times. The test confirms
  exactly the stuck case it was meant to guard against.

**Finding 2: persistent truncation is not detectable from the TXT file.**
The TXT download has **no declared length** and **no trailing newline** (the
last byte is the last character of the last hostname), so there is no
structural signal for a cut-off file. A persistent truncation (a cached partial
object, or a generator that writes a short file every cycle) would be
consistent and, if frozen, identical.

**Finding 3: independent-format corroboration is feasible and strong.** The
same operator also publishes the list as JSON with `InsertDate` and
`DeleteDate`. Compared by set membership, counts only, on the real snapshots:

| Check | Result |
|---|---|
| JSON-active entries against a TXT snapshot taken 30 minutes earlier | 39 only in JSON, 24 only in TXT (of 127,149): a time-skew difference of about 0.05% |
| Entries a real 30-minute TXT delisting removed (44) | 24 already absent from the JSON, 20 still active in the earlier JSON (removed after it was taken) |
| A **simulated** TXT cut-off dropping the last 40% (50,860 entries) | **50,849 (99.98%) are still active in the JSON**; 11 absent; **0** carry a `DeleteDate` |

A real cut-off is therefore refuted by the JSON, and a genuine delisting would
be corroborated by the JSON (removed entries absent or carrying a
`DeleteDate`). **Limits:** it is **independent in format, not in origin**. The
JSON and TXT come from the same operator; a fault in the upstream database
that corrupts both would corroborate itself. The JSON is about 22 MB, so a
corroboration fetch counts against the download cadence (§ licence limits).

#### 4.7.2 The confirmation rule: persistence plus JSON corroboration (approved and implemented, round 10)

**Approved by the owner on 2026-11-25 (round 10)**, replacing identical-content
confirmation. **Every value is provisional**; none is frozen before ≥ 7 days of
observation. Code: `server/src/intel/sync/delisting.ts` (pure rules),
`sync/suspicion.ts` (store), `sync/run.ts` (flow). Tests:
`test/intel/delisting_confirmation.test.ts` (27 synthetic fault tests).
**G9 stays blocked until this rule is verified on real data in staging.**

**While a suspicion is open, the last trusted generation stays active and
nothing from any feed is applied** (no removal and no addition). Lookups keep
matching every trusted entry and report `incomplete: mass_delisting_unconfirmed`.

**Opening.** A feed whose removals exceed R of the trusted list activates an
empty `withheld` generation and records a **suspicion**: the suspected set S
(the trusted entries the feed dropped), the opening time, and the fetch time of
the last trusted generation.

**Each later TXT feed** is assessed against S (`assessObservation`), in this
order:

| Step | Rule | Denominator | Outcome |
|---|---|---|---|
| 1 | Content already seen in this suspicion (any earlier hash, the opening one included) | n/a | `identical_content`: **not counted**. A frozen source never confirms anything, and no JSON is fetched |
| 2 | persisting = entries of S still absent from the feed | **\|S\|** | below **99%** → `refuted`: the suspicion closes and the feed is judged afresh against the trusted list (a complete feed restores everything) |
| 3 | removals outside S | **the trusted list** | above R → `additional_mass_removal`: not counted |
| 4 | spacing since the previous counted observation (or the opening) | n/a | under **30 minutes** → `too_soon`: not counted |
| 5 | the feed's own published-at, when it has one | n/a | not newer than the last counted one → `not_newer`: not counted |
| 6 | otherwise | | **counted** |

Continuing legitimate churn does not disturb this: additions and ordinary
removals outside S are ignored by steps 2 and 3, held back while the suspicion
is open, and applied with the confirming feed's full diff, where its additions
still face the ordinary addition gate.

**After K = 3 counted observations:**

1. **Above the automatic ceiling** (S larger than **10%** of the trusted list):
   `requires_operator`. No JSON is fetched, nothing is applied, an alert is
   raised. The ceiling exists because the JSON is **independent in format, not
   in origin**: a fault upstream of both formats corroborates itself. On the real
   snapshots, a 40% cut-off applied to **both** formats at the same point was
   corroborated by the rule, so only an operator may confirm a change that large.
   Real churn has never exceeded 0.10% of the list in one interval.
2. **Otherwise the JSON is requested** (`corroboration` dependency; in local
   staging, the newest JSON snapshot already on disk, so no extra download) and
   evaluated (`evaluateCorroboration`), in this order:

| Check | Requirement | If not met |
|---|---|---|
| Available | a parsed JSON | `incomplete: json_unavailable` |
| Dated | the source's own publication time (HTTP Last-Modified). **A download time is never a publication time** | `json_undated` |
| Not from the future | published ≤ fetched + 15 min clock skew | `json_future_dated` |
| **After the removal** | published **after** the suspicion opened | `json_predates_suspicion` |
| Fresh | fetched − published ≤ **6 h** | `json_stale` |
| Not frozen | not the same content as the previous attempt without a newer publication | `json_frozen` |
| Contemporaneous | JSON fetched within **2 h** of the TXT observation | `json_not_contemporaneous` |
| **Not contradicted** | persisting suspected entries the JSON still shows **active** (no DeleteDate, or a future one) ≤ **1%**. Denominator: **the persisting suspected entries** | `contradicted`: the TXT is the faulty one; alert, nothing applied |
| **JSON complete** | entries in both the trusted list and the current TXT that are active in the JSON ≥ **99%**. Denominator: **those stable entries** | `json_incomplete`: absence from a truncated JSON proves nothing |
| **Corroborated** | persisting suspected entries with an **explicit valid DeleteDate** or **absent** from the JSON ≥ **99%**. Denominator: **the persisting suspected entries** | `insufficient_corroboration` |

**Explicit evidence and absence are counted apart** (`explicitDelete`, `absent`).
CERT Polska's JSON keeps only recent deletions (45 of 127,209 records carry a
DeleteDate), so **expired indicators are usually absent**; absence is accepted
only because the completeness check has shown the JSON is not itself cut off.
**A DeleteDate is rejected as evidence** (`inconsistentDates`) if it is earlier
than our last trusted sight of the entry by more than the 2 h TXT/JSON
publication lag, or earlier than its own InsertDate. A DeleteDate in the future
is a scheduled removal: the entry is still active.

**TXT/JSON publication-time difference.** The two files are generated at
different times. The 1% contradiction tolerance and the 2 h contemporaneity
window absorb the real skew measured on 2026-11-25 (about 0.05% of the list
between a TXT and a JSON 30 minutes apart).

**When corroboration is incomplete:** nothing is applied, the suspicion stays
open, an `awaiting_corroboration` alert names the reason, and every later
counted observation tries again. **There is no timeout that applies a change.**

**Confirmation** applies the confirming feed's full diff as a `full`,
`complete` generation, closes the suspicion as `confirmed` and raises a
`confirmed` alert with the counts.

**Recovery procedures**

1. **A cut-off or frozen feed** needs no action: frozen repeats are not counted,
   and the first complete feed refutes the suspicion and restores full service.
2. **Contradicted** (the JSON still lists the entries): treat the TXT as
   faulty. Check the source's status; wait for a complete TXT, which refutes it.
   Nothing is applied meanwhile.
3. **Awaiting corroboration** (no usable JSON): fetch the JSON with the gated
   downloader (`download_cert_pl.ts json`) inside the combined
   30-minute cadence; the next counted observation uses it.
4. **Requires operator** (above the automatic ceiling), or JSON persistently
   unusable: an authorised reviewer may record an acceptance with a reason
   citing the evidence (`acceptSuspectedDelisting`; the reviewer list is the
   hold-review list). **Acceptance applies nothing by itself**: the change applies
   on the next counted observation in which the removals still persist, and a
   restoring feed still refutes it.
5. **A wrong confirmation** (for example a fault in both formats below the
   ceiling): roll back to the last trusted generation with the existing
   rollback (`sync/rollback.ts`, within the horizon H), which supersedes the
   generation; then raise the ceiling question with the owner.
6. **Lost bookkeeping** (a crash between activation and recording the
   suspicion): the withheld generation is re-judged on the next feed, which
   re-opens the suspicion. Nothing is applied.

**Mass additions** use the same idea (persistence plus corroboration, not identical files): see §4.7.3.

#### 4.7.3 Cumulative changes and mass additions (owner, round 11, 2026-11-25; implemented locally, provisional)

The owner approved the **10% automatic ceiling** and asked for two follow-ups:
several smaller steps must not slip past it, and the mass-addition
confirmation, which had the same liveness defect as the old delisting rule,
must use persistence and corroboration instead of identical complete files.
**All values are provisional; G9 stays blocked.**

**A. The rolling-window limit (cumulative changes).** `R` and `A` bound one
feed. Ten feeds that each stay under `R` would still remove everything, so the
changes *applied* over a window are bounded as well.

| Item | Rule |
|---|---|
| Window | `cumulative.windowMs` = **24 h** (provisional) |
| Counted | Gross removals and gross additions of generations that actually changed the list (`full`, `removals_only`) inside the window. **An addition never offsets a removal** |
| Not counted | The first load (no parent); `withheld` and `rekey` generations; a generation that closed a **confirmed** suspicion (those changes were confirmed one by one) |
| Baseline (denominator) | The list **at the window start**: current size + removed in window − added in window (floor 1) |
| Trip | (removed in window + this feed's removals) / baseline > `cumulative.maxRemovalRatio` (**10%**), and this feed removes something → **`withheld`**, `mass_delisting_unconfirmed`, trigger `cumulative`. Additions: the same with `maxAdditionRatio` (**10%**) → `removals_only`, `mass_addition_unconfirmed`. A full window never withholds a feed that changes nothing in that direction |
| Opened suspicion | Records `trigger_kind` (`single_feed` or `cumulative`), `prior_changed` (what the window had already applied) and `window_baseline` |
| Automatic ceiling | (suspected + `prior_changed`) / `window_baseline` > ceiling → **requires an operator**, whatever the JSON says. So steps of 4%, 4% and 4% cannot add up to an automatic confirmation: the third is withheld and, at 12%, needs an operator |

Sanity check against the **real** snapshots on disk (counts only, observed
span 10.9 h, 15 snapshots, 105 windows; **not extrapolated** to a day): the
worst gross removed share inside any window was **0.26%** and the worst added
share **0.33%**, far below 10%.

**B. A withheld mass addition** (additions or new holds above `A`, the flood
limit, or the window limit). Ordinary removals below `R` are applied, as for any
feed; the additions are withheld; the source reports `incomplete:
mass_addition_unconfirmed`. A suspicion of direction `addition` records the
**suspected additions** S (additions plus new holds).

- **Identical content never counts** and never confirms: a frozen source serving
  one file again and again would otherwise confirm the additions, and a live list
  never repeats a file.
- **Persistence.** Denominator |S|. A later feed in which fewer than **99%** of S
  are still present **refutes** the suspicion (the additions vanished: a
  transient or injected feed); the feed is then judged afresh. A feed counts only
  if its content is new, it is ≥ 30 min after the previous counted observation,
  its published-at is newer, and it adds no further mass of entries outside S
  (`additional_mass_addition`).
- **K = 3 counted observations**, then, in order:
  1. **Ceiling.** (|S| + `prior_changed`) / `window_baseline` above
     `maxAutoConfirmAdditionRatio` (**10%**, provisional) → **requires an
     operator**. A poisoned addition makes *legitimate* domains look listed, and a
     fault upstream of both formats corroborates itself, so size alone sends it to
     a person.
  2. **JSON corroboration**, with the same timing rules as removals (available,
     dated, not future-dated, published after the suspicion opened, fresh, not
     frozen, contemporaneous). Then:

     | Check | Rule | Otherwise |
     |---|---|---|
     | Not contradicted | persisting suspected additions that are **absent** from the JSON or carry a past DeleteDate ≤ **1%**. Denominator: the persisting suspected additions | `contradicted`: the TXT is the faulty one; alert, nothing applied |
     | JSON complete | stable entries (in both the trusted list and the TXT) active in the JSON ≥ **99%** | `json_incomplete` |
     | Newly inserted | persisting suspected additions **active** in the JSON with an **InsertDate** that fits a *new* entry (not missing, not in the future, not older than our last trusted sight of the list minus 2 h) ≥ **99%** | `insufficient_corroboration`. An entry the source listed long ago that our trusted list lacked is not a new addition and is not corroborated by this rule |
  3. **Confirmation** applies the confirming feed's diff **without** S counted
     against the gates (so the change just confirmed cannot re-trigger one), as a
     `full` generation. **High-impact entries are still quarantined** as pending
     holds for human review: confirmation goes through the ordinary diff, and a
     poisoned feed cannot make a protected-zone or watchlist domain go live.
- **While a suspicion is open nothing from later feeds is applied**, ordinary
  additions included (the same rule as for delisting). Trade-off, stated: a
  genuine large addition, and any other new entry, is delayed by at least K × 30
  min (about 1.5 h) and longer while the JSON is unusable. The first
  `removals_only` generation has already applied the ordinary removals.
- **A mass removal supersedes an open addition suspicion**: it is closed as
  `superseded` (`mass_removal_observed`), the feed is judged afresh, withheld, and
  a delisting suspicion opens. An addition suspicion never blocks the delisting
  safeguards.
- **No timeout applies a change.** An operator may accept a suspicion with a
  reason (`acceptSuspectedDelisting`, either direction); acceptance applies
  nothing by itself and a refuting feed still refutes it.

**C. Isolation between sources.** A suspicion, a quarantine hold and a degraded
state belong to one source's own store and generation. A lookup reports each
source's state separately, so an unresolved suspicion in one source leaves every
other approved source answering normally (test: *an unresolved suspicion stays
inside its own source*).

**D. Recovery procedures for additions** (in addition to §4.7.2's six):

7. **A suspected addition that is contradicted** (the JSON lacks the entries):
   treat the TXT as faulty; wait for a TXT without them, which refutes it.
8. **Requires operator** (above the ceiling, or JSON persistently unusable):
   verify against the source's own announcement, then record an acceptance; the
   additions apply on the next counted observation in which they still persist.
9. **A wrong confirmation of an addition:** roll back with `sync/rollback.ts`
   within the horizon H. Reviewing the false positives it caused is a lookup
   concern: the quarantine rules of §5 still apply to any high-impact entry.

**E. Residual risk, stated.** A fault shared by both formats that adds or removes
less than the ceiling in each step *and* less than the window limit in total is
undetectable by comparing formats; the thresholds are provisional and are frozen
only after at least 7 days of observation. Real-data verification of the whole
rule in staging remains open, so **G9 stays blocked**.

Tests: `test/intel/mass_change_confirmation.test.ts` (36), plus the rewritten
mass-addition test in `sync.test.ts`. Disabling the window check, the prior-changes
term of the ceiling, or the addition corroboration makes 3, 1 and 3 of them fail.

`R`, `A`, `K`, `ε` and the floor are **set from 005-M2 measurement** of real
feed churn. No value is invented here.

### 4.8 Resource limits

All of these apply per source. All are proposed defaults to be finalised from
M2 measurement:

- maximum download bytes, maximum entries and maximum line length;
- a streaming parse within the 128 MB isolate;
- bounded rows per chunk (≤100 bound parameters per statement);
- bounded GC work per run;
- a lease TTL longer than the maximum run.

On the lookup path: no candidate cap (§3.4); a per-source timeout, after which
that source is `unavailable` for that check; and parallel per-source queries.

---

## 5. Quarantine of high-impact listings (G2a decisions recorded 2026-11-25)

### 5.1 The high-impact set

| Part | Members | Determined by |
|---|---|---|
| **Protected government zones** (owner-approved, subject to verification) | **`gov.il`, `idf.il`, `muni.il`** — each verified against ISOC-IL *Rules for the Allocation of Domain Names Under .IL*, v1.11 (September 2026), §4.3, as cited in `src/url/il_zones.ts` | The listed value's public suffix is one of these |
| **`.ישראל` equivalents** | **None at present.** ממשל.ישראל and צהל.ישראל: the binding rules text (v1.2) couldn't be read, and ISOC-IL's non-binding summary gives no eligibility wording. ישוב.ישראל: only the non-binding summary states it's for local authorities. **None is assumed** (owner decision, 2026-11-25) | Added only when the binding definition is verified, with a citation |
| **Owner watchlist** | **Empty at start.** Each entry needs a registrable domain, a citation to the organisation's own published statement of the domain, and an owner approval with a date | The listed value equals a watchlist domain or is a subdomain of one |

- The zone list lives in `server/src/intel/review/high_impact.ts`, with each
  member's citation. Membership of the `.il` zones is cross-checked in a test
  against the engine's existing `isRestrictedZone` table.
- **Not protected:** `ac.il`, `k12.il` and `net.il`. They're restricted, but
  they aren't the government, defence or municipal bodies the owner approved.
  Excluding a zone removes a hold. It never suppresses a listing.
- **Never used:** the provisional brand registry (T443). Its records aren't
  verified ownership evidence (FR-25.18), and they're never copied into the
  watchlist.
- **Lookalikes are never in the set.** `gov-il.com` and `gov.il.example.ru` are
  exactly what the feeds exist to report. The rule matches the *public suffix*
  or a watchlist domain's *own subtree*, never a string resemblance.

### 5.2 What a hold does

- The addition is staged in `held_listings`, not `indicators`. Like any
  indicator, it's keyed by HMAC.
- A lookup any of whose candidate keys matches a pending hold reports
  `pending_review` for that source (§3.4). It is **never a silent no-match**
  (I9). The response discloses nothing else about the hold.
- A listing for a *different* host never triggers `pending_review` here. The
  hold's own match type governs, exactly as for indicators.

### 5.3 Human review

| Decision | Who | Effect | Recorded |
|---|---|---|---|
| **Release** | The owner | The next generation stages it as an ordinary addition (§4.2); it then matches normally. Until that generation is active, the hold still reports `pending_review` | `decided_by`, `decided_at`, and an optional reason |
| **Reject** | The owner | It stays excluded while the source keeps listing that value | `decided_by`, `decided_at`, and a **required** reason, such as a demonstrable feed error |
| **Withdrawn by source** | Automatic, on removal from the feed (`withdrawn_gen`) | Closes the hold. A removal can only reduce accusations | The generation that removed it |
| Anything automatic that releases or rejects | — | **Forbidden** | — |

- **Who decides.** The project owner is initially the **only** authorised
  reviewer (owner decision, 2026-11-25). The reviewer allow-list is code, and a
  decision by anyone else is refused.
- **Where.** **Restricted, authenticated, operator-only tooling. No public or
  internet-reachable administration endpoint exists** (owner decision,
  2026-11-25). In M2-L the decision is a library function exercised by tests.
  Operating it in staging is a local command-line tool run with the operator's
  own Cloudflare account credentials (T556). The Worker serves no review route.
- **Deadline: 72 hours** (owner decision, 2026-11-25). When a live hold passes
  72 hours without a decision, `escalated_at` is set and an escalation alert is
  raised. **Expiry never releases or rejects.** An overdue hold stays
  `pending_review` and never lapses into "not listed".
- **Alerts are local administrative records carrying source-side information
  only**: source id, generation, hold id, the source's listed value and
  category, and times. The alert type has no field that could hold a
  user-submitted hostname, and the lookup path can't reach the alert sink (a
  static test).
- **Re-listing.** If the source removes the value and lists it again later, that
  is a new addition and a new hold.
- **Whitelisting is forbidden.** No rule suppresses a listing *because* the host
  is official. A compromised official site is a real event. Once released, it's
  shown like any other match.

### 5.4 Resolved at G2a (2026-11-25), and what remains

| Item | Resolution |
|---|---|
| Zone set | `gov.il`, `idf.il`, `muni.il`. The `.ישראל` equivalents are held back until verified (§5.1) |
| Review deadline | 72 hours; escalation only (§5.3) |
| Reviewers | The owner only |
| Alerts | Local administrative records, source-side only |
| Review tooling | Operator-only, authenticated; no public endpoint |
| **Remains open** | Verifying the `.ישראל` definitions from the binding rules text (T557) |

---

## 6. Client hostname extraction and normalisation

```
lib/domain/intel/hostname/
  extract.dart      link candidates in pasted text (http/https or scheme-less host-like tokens)
  normalise.dart    → Hostname | Malformed | UnsupportedScheme | IpLiteral | NotProcessable
  hostname.dart     value type: only constructible by normalise()
  whatwg_host_parser.dart   the parser interface normalise() depends on
lib/data/intel/
  ada_host_parser.dart      dart:ffi binding to ada (Android); unavailable elsewhere
android/app/src/main/cpp/   CMake build of the vendored ada (third_party/ada/)
```

- **The contract** is [contracts/hostname-vectors.v2.json](contracts/hostname-vectors.v2.json).
  A Flutter test runs every `clientVectors` entry, and a server test runs every
  `clientVectors[].server` and `serverOnlyVectors` entry. A changed expectation
  is a contract change.
- **The API client** accepts only a `Hostname` value. The type system makes it
  impossible to send a raw string, a URL or message text. A recording fake
  enforces AC-05-3.
- **Extraction reuses no FR-24 client code**, under D9 option B. If FR-24's
  extractor would serve, it's *copied*, so FR-24's files stay byte-identical.
- **Malformed, unsupported-scheme and IP-literal** results are resolved on the
  device and send nothing. IP detection needs no PSL, and sending an address
  only to be told "unsupported" would be needless transmission (T514 finding
  C1). The server keeps its own `ip_literal` check as defence in depth. The
  other server-side reasons (`non_ldh_label`, `no_listed_public_suffix`,
  `is_public_suffix`) aren't pre-empted, because that would need the PSL on the
  device, and a client-only copy could drift from the server's.
- **Not processable.** If the reference parser can't run on the device (it
  isn't loaded, or the platform isn't Android), the result is `NotProcessable`
  and nothing is sent. A hostname that can't be normalised reliably is rejected
  explicitly, never approximated.

### 6.1 D11 — evaluation and decision (2026-11-25)

The owner asked for maintained, standards-compliant implementations to be
evaluated before any in-repository implementation, and **no custom Punycode or
IDNA**. Facts were read from each project's own pages on 2026-11-25.

| Candidate | Standards fit | Maintenance and security | Licence | Server compatibility | Verdict |
|---|---|---|---|---|---|
| **ada 3.4.4** (C++, vendored, via `dart:ffi`) | A full WHATWG URL parser, including UTS-46 per the URL Standard; *"passes the full range of tests from the specification"* (README) | Active, widely deployed (Node.js, Cloudflare Workers); fuzzed. Pinned by version and SHA-256 | Apache-2.0 **or** MIT, commercial use permitted | **Same engine as the reference runtime:** Node v24.16.0 reports `process.versions.ada = 3.4.4`, the version that generated the vectors. *Corrected 2026-11-25:* local workerd's `URL` does **not** behave like ada 3.4.4 (see A13), so the server also checks with tr46 (S30) | **Chosen** |
| Android `android.icu.text.IDNA` (platform, API 24+) | UTS-46 nontransitional available, but **no CheckHyphens or VerifyDnsLength switch**; and it supplies IDNA only, not WHATWG URL parsing | Maintained with Android. **The Unicode version varies by OS** (Android 10 = Unicode 11; Android 15 = 15.1) | Platform | Divergence possible by device | Rejected |
| `icu_kit` 0.2.0 (pub.dev) | `uts46()` forces CheckHyphens on; `url()` flags undocumented | 0.x API; **downloads a prebuilt native binary at build time** | MIT / Unicode-3.0 | Unproven | Rejected |
| `punycoder`, `punycode`, `punycode_converter` | Punycode (RFC 3492) only; **no UTS-46 mapping** | Varies | MIT / BSD | Would need custom mapping, which is forbidden | Rejected |
| `apiverve_punycode` | A remote API | — | — | **Sends hostnames to a third party** | Rejected outright |
| Dart core `Uri` | Not documented to perform IDNA | — | — | — | Not applicable |

**Consequences of choosing ada:**

1. The vendored sources live in `third_party/ada/`, with both licences, the
   version, and the SHA-256 of each file. They're compiled for Android by the
   NDK already used by the build. **No pub.dev package is added**; `package:ffi`
   is already in the lock file as a transitive dependency and becomes a direct
   one.
2. Dart code implements **no** URL or IDNA logic. It only (i) strips
   surrounding C0 and space characters and decides the scheme, (ii) asks ada
   for the hostname and host type, and (iii) applies the contract's length and
   trailing-dot rules. All three are pinned by the vectors.
3. **Host-side `flutter test` can't load ada.** No host C++ toolchain is
   installed, and installing one wasn't authorised. So the real-engine vector
   test runs on the Android emulator (`integration_test`). Host unit tests
   cover the Dart-side rules through the parser interface, plus a check that
   the vectors embedded for the device test are byte-identical to the contract.
4. The native library ships in the APK but is reachable only from FR-25's
   hidden flow. Nothing renders before G9.

---

## 7. Measured-cost validation (replaces the estimate)

The earlier figure of about $5/month is a **hypothesis**, not a commitment.

| Step | Measure | How | Precondition |
|---|---|---|---|
| 1 | Feed size, entry count, churn per sync | 2–4 weeks of downloads | **G6 effective** |
| 2 | CPU-ms per sync, rows written per sync, bootstrap cost | Staging account; Workers analytics; D1 per-query metadata (A9) | G6 effective |
| 3 | CPU-ms, rows read and DO requests per lookup, at p50 and p99 | Synthetic load at 1k, 10k and 100k against staging | Synthetic fixtures, then G6 |
| 4 | Whether sync fits the Free plan's 10 ms cron CPU and 100k D1 writes/day | From steps 2 and 3 | — |
| 5 | A cost model per check and per sync, times 1k, 10k, 100k and 1M | From measured coefficients | — |
| 6 | Billing alerts, storage watermarks, per-source write budget | Configured before G9 | — |

No paid account is opened for this without your approval.

---

## 8. Assumptions to verify before code relies on them

| # | Assumption | If it's false |
|---|---|---|
| A1 | A D1 `batch()` is one transaction: *"Batched statements are SQL transactions… rolls back the entire sequence"* (read 2026-11-24) | The activation design changes |
| A2 | D1 honours SQLite `AUTOINCREMENT` (never-reused IDs) | Use an explicit monotonic counter row |
| A3 | A single D1 statement reads a consistent snapshot | Readers move to a transactional read batch |
| A4 | D1 serialises writes, so a fenced conditional write is atomic | The lease design changes |
| A5 | Read replication stays off unless enabled | If it's enabled, use session bookmarks |
| A6 | Whether any analytics or tracing surface records **bound parameter values** | HMAC keying (§3.2) already mitigates this; verify regardless |
| A7 | Cron CPU and wall limits for long syncs (Paid: up to 5 or 15 min) | Chunk across invocations |
| A8 | Whether CERT Polska publishes per-entry listing times | If not, only `first_observed_at` exists |
| A9 | D1 result metadata exposes rows read and written | Measure through account analytics instead |
| A10 | CERT Polska's current v2 download endpoints (v1 is deprecated) | Confirmed at G6, not before |
| A11 | The statements in one read `batch()` see the same `active_gen` | Long hostnames are checked by a single statement with a raised parameter budget, or answered `unavailable: query_failed`, never silently truncated |
| A12 | ada 3.4.4 via FFI passes every client vector on the Android emulator | Investigate the build; D11 stands, because the engine is the reference itself |
| A13 | Workers' WHATWG `URL` matches the Node reference runtime that generated the vectors | **False locally (2026-11-25).** workerd 1.20260815.1 accepts every malformed A-label in the contract, and rejects three Bidi cases that ada accepts. **Resolved without relying on A13:** `validateHostname` also requires agreement with tr46 (security review S30), so the server's answers match the contract under workerd exactly. The runtime's own behaviour is recorded in `test-workers/intel.spec.ts` and re-recorded in staging (T551) |
| A15 | ada 3.4.4 (client) and tr46 7.0.0 (server check) agree on IDNA | **False in four Bidi cases** (`idnaReferenceVectors`). The server refuses those values, and the client shows an explicit failure (consent-wording §4.6). A new disagreement fails the generator and the tests until it's reviewed |
| A14 | Local D1 (miniflare) and the Node `node:sqlite` adapter behave like production D1 for A1–A4 and A11 | Local evidence is provisional by definition; re-verified in staging (T551) before G2b |
