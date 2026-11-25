// T532: the per-source store schema (plan §3.1). One database per source.
//
// Generation-versioned rows follow the visibility rule of plan §3.3:
//   visible at G  ⇔  added_gen ≤ G AND (removed_gen IS NULL OR removed_gen > G)
// which is correct only under the linear-history invariant I4 (plan §4.5).
//
// Holds are generation-versioned too (held_gen, withdrawn_gen,
// materialised_gen), so a staged hold change is invisible until its generation
// activates and a revert can undo it (T514 findings I1, I2). Human decisions
// (`decision`) are not versioned: they are recorded, audited acts.

import type { SqlDatabase } from './db.ts';

export const SCHEMA_VERSION = 1;

const STATEMENTS: readonly string[] = [
  `CREATE TABLE IF NOT EXISTS control (
     singleton         INTEGER PRIMARY KEY CHECK (singleton = 1),
     schema_version    INTEGER NOT NULL,
     active_gen        INTEGER NULL,
     lease_token       TEXT    NULL,
     lease_fence       INTEGER NOT NULL DEFAULT 0,
     lease_expires_at  INTEGER NULL,
     last_success_at   INTEGER NULL,
     last_attempt_at   INTEGER NULL,
     last_error_code   TEXT    NULL,
     key_version       INTEGER NOT NULL,
     rotation_to       INTEGER NULL
   )`,
  `CREATE TABLE IF NOT EXISTS generations (
     gen_id              INTEGER PRIMARY KEY AUTOINCREMENT,
     parent_gen          INTEGER NULL,
     lease_fence         INTEGER NOT NULL,
     status              TEXT NOT NULL CHECK (status IN
                           ('staging','validated','active','superseded',
                            'reverting','reverted','failed')),
     kind                TEXT NOT NULL CHECK (kind IN ('full','removals_only','withheld','rekey')),
     completeness        TEXT NOT NULL CHECK (completeness IN ('complete','incomplete')),
     incomplete_reason   TEXT NULL,
     key_version         INTEGER NOT NULL,
     content_sha256      TEXT NOT NULL,
     source_published_at INTEGER NULL,
     fetched_at          INTEGER NOT NULL,
     entry_count         INTEGER NOT NULL,
     added_count         INTEGER NOT NULL,
     removed_count       INTEGER NOT NULL,
     held_count          INTEGER NOT NULL,
     compacted           INTEGER NOT NULL DEFAULT 0,
     created_at          INTEGER NOT NULL,
     activated_at        INTEGER NULL,
     closed_at           INTEGER NULL
   )`,
  `CREATE TABLE IF NOT EXISTS indicators (
     key_hmac          TEXT NOT NULL,
     key_version       INTEGER NOT NULL,
     match_type        TEXT NOT NULL CHECK (match_type IN ('exact_host','domain_and_subdomains')),
     display_value     TEXT NOT NULL,
     source_category   TEXT NULL,
     source_listed_at  INTEGER NULL,
     added_gen         INTEGER NOT NULL,
     removed_gen       INTEGER NULL,
     PRIMARY KEY (key_hmac, added_gen)
   )`,
  `CREATE INDEX IF NOT EXISTS ix_ind_key ON indicators (key_hmac)`,
  `CREATE INDEX IF NOT EXISTS ix_ind_value ON indicators (match_type, display_value)`,
  `CREATE INDEX IF NOT EXISTS ix_ind_added ON indicators (added_gen)`,
  `CREATE INDEX IF NOT EXISTS ix_ind_removed ON indicators (removed_gen)`,
  `CREATE TABLE IF NOT EXISTS observations (
     match_type           TEXT NOT NULL,
     display_value        TEXT NOT NULL,
     first_observed_gen   INTEGER NOT NULL,
     first_observed_at    INTEGER NOT NULL,
     present_at_bootstrap INTEGER NOT NULL,
     PRIMARY KEY (match_type, display_value)
   )`,
  `CREATE TABLE IF NOT EXISTS held_listings (
     hold_id           INTEGER PRIMARY KEY AUTOINCREMENT,
     match_type        TEXT NOT NULL,
     display_value     TEXT NOT NULL,
     source_category   TEXT NULL,
     source_listed_at  INTEGER NULL,
     trigger           TEXT NOT NULL CHECK (trigger IN ('restricted_zone','watchlist')),
     held_gen          INTEGER NOT NULL,
     withdrawn_gen     INTEGER NULL,
     materialised_gen  INTEGER NULL,
     held_at           INTEGER NOT NULL,
     decision          TEXT NULL CHECK (decision IN ('released','rejected')),
     decided_at        INTEGER NULL,
     decided_by        TEXT NULL,
     decision_reason   TEXT NULL,
     escalated_at      INTEGER NULL,
     CHECK (decision IS NULL OR (decided_at IS NOT NULL AND decided_by IS NOT NULL)),
     CHECK (decision IS NOT 'rejected' OR decision_reason IS NOT NULL),
     CHECK (materialised_gen IS NULL OR decision = 'released')
   )`,
  `CREATE UNIQUE INDEX IF NOT EXISTS ux_hold_gen_value
     ON held_listings (held_gen, match_type, display_value)`,
  `CREATE TABLE IF NOT EXISTS hold_keys (
     hold_id     INTEGER NOT NULL REFERENCES held_listings(hold_id),
     key_version INTEGER NOT NULL,
     key_hmac    TEXT NOT NULL,
     added_gen   INTEGER NOT NULL,
     PRIMARY KEY (hold_id, key_version)
   )`,
  `CREATE INDEX IF NOT EXISTS ix_hold_key ON hold_keys (key_hmac)`,
  // Append-only audit of human review decisions (plan §4.3 "decided holds
  // are retained for audit"; S24). Written in the same transaction as the
  // decision. Neither revert, rollback nor GC touches it, so a reverted hold
  // row never takes its decision record with it (security review F2).
  // Source-side values only: no user lookup data.
  `CREATE TABLE IF NOT EXISTS hold_decisions (
     hold_id          INTEGER PRIMARY KEY,
     held_gen         INTEGER NOT NULL,
     match_type       TEXT NOT NULL,
     display_value    TEXT NOT NULL,
     source_category  TEXT NULL,
     decision         TEXT NOT NULL CHECK (decision IN ('released','rejected')),
     decided_at       INTEGER NOT NULL,
     decided_by       TEXT NOT NULL,
     decision_reason  TEXT NULL,
     CHECK (decision IS NOT 'rejected' OR decision_reason IS NOT NULL)
   )`,
  // Suspected mass delistings (plan §4.7.2, 2026-11-25). Source-side values
  // only. A suspicion is honoured only while its withheld generation (or a
  // re-key of it) is the active one; anything else supersedes it.
  `CREATE TABLE IF NOT EXISTS delisting_suspicions (
     suspicion_id            INTEGER PRIMARY KEY AUTOINCREMENT,
     opened_gen              INTEGER NOT NULL,
     trusted_gen             INTEGER NOT NULL,
     opened_at               INTEGER NOT NULL,
     opened_published_at     INTEGER NULL,
     trusted_fetched_at      INTEGER NOT NULL,
     trusted_entry_count     INTEGER NOT NULL,
     suspected_count         INTEGER NOT NULL,
     -- 'removal': a suspected mass delisting; 'addition': a suspected mass
     -- addition (plan §4.7.3). The table keeps its name; one open at a time.
     direction               TEXT NOT NULL DEFAULT 'removal' CHECK (direction IN ('removal','addition')),
     trigger_kind            TEXT NOT NULL DEFAULT 'single_feed' CHECK (trigger_kind IN ('single_feed','cumulative')),
     -- Changes already applied in the rolling window, and the list size at its
     -- start: the denominator of the automatic-ceiling test (plan §4.7.3).
     prior_changed           INTEGER NOT NULL DEFAULT 0,
     window_baseline         INTEGER NOT NULL DEFAULT 1,
     status                  TEXT NOT NULL CHECK (status IN ('open','confirmed','refuted','superseded')),
     counted_observations    INTEGER NOT NULL DEFAULT 0,
     last_counted_at         INTEGER NOT NULL,
     last_counted_published_at INTEGER NULL,
     last_corroboration      TEXT NULL,
     last_json_sha256        TEXT NULL,
     last_json_published_at  INTEGER NULL,
     accepted_at             INTEGER NULL,
     accepted_by             TEXT NULL,
     accepted_reason         TEXT NULL,
     closed_at               INTEGER NULL,
     closed_reason           TEXT NULL,
     closed_gen              INTEGER NULL,
     CHECK (accepted_at IS NULL OR (accepted_by IS NOT NULL AND accepted_reason IS NOT NULL))
   )`,
  // The suspected entries of either direction (the name predates additions).
  `CREATE TABLE IF NOT EXISTS suspected_removals (
     suspicion_id   INTEGER NOT NULL REFERENCES delisting_suspicions(suspicion_id),
     display_value  TEXT NOT NULL,
     PRIMARY KEY (suspicion_id, display_value)
   )`,
  // Every feed seen while a suspicion is open: counts only, no entries.
  `CREATE TABLE IF NOT EXISTS suspicion_observations (
     suspicion_id   INTEGER NOT NULL REFERENCES delisting_suspicions(suspicion_id),
     at             INTEGER NOT NULL,
     content_sha256 TEXT NOT NULL,
     reason         TEXT NOT NULL,
     persisting     INTEGER NOT NULL,
     reappeared     INTEGER NOT NULL,
     corroboration  TEXT NULL
   )`,
  `CREATE INDEX IF NOT EXISTS ix_susp_obs ON suspicion_observations (suspicion_id)`,
  `CREATE TABLE IF NOT EXISTS rejected_content (
     content_sha256 TEXT PRIMARY KEY,
     gen_id         INTEGER NULL,
     reason         TEXT NOT NULL,
     at             INTEGER NOT NULL
   )`,
];

/// Creates the schema and the single control row. Idempotent.
export async function migrate(db: SqlDatabase, initialKeyVersion: number): Promise<void> {
  await db.batch([
    ...STATEMENTS.map((sql) => db.prepare(sql)),
    db
      .prepare(
        'INSERT OR IGNORE INTO control (singleton, schema_version, key_version) VALUES (1, ?, ?)',
      )
      .bind(SCHEMA_VERSION, initialKeyVersion),
  ]);
}

/// The fencing clause every sync write carries (plan I5): the write applies
/// only while the job still holds the lease, by token AND fence. Bind the
/// token and the fence, in that order, wherever this clause appears.
export const FENCE =
  'EXISTS (SELECT 1 FROM control WHERE singleton = 1 AND lease_token = ? AND lease_fence = ?)';

/// The visibility predicate for generation-versioned rows (plan §3.3), with
/// the generation bound twice.
export const VISIBLE_AT = 'added_gen <= ? AND (removed_gen IS NULL OR removed_gen > ?)';
