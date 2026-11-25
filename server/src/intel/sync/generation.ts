// T533/T534: allocating, validating and activating generations.
//
// INVARIANTS THIS FILE CARRIES (plan §4.1)
//   I3  activation is ONE transaction (a batch) whose pointer move is a
//       compare-and-set on active_gen = parent; every other statement in the
//       batch is conditional on that CAS having taken effect.
//   I4  allocation inserts only if no generation above active_gen is
//       un-reverted — checked inside the INSERT itself.
//   I5  every write is fenced by the lease.
//   I7  generation ids come from AUTOINCREMENT and are never reused.
// Observations are written INSIDE the activation batch, so an active indicator
// can never lack its first-observed time.

import type { IncompleteReason, GenerationKind } from '../types.ts';
import type { SqlDatabase } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { Lease } from './lease.ts';
import type { WindowUsage } from './gates.ts';

export interface ActiveGeneration {
  readonly genId: number;
  readonly kind: GenerationKind;
  readonly completeness: 'complete' | 'incomplete';
  readonly incompleteReason: IncompleteReason | null;
  readonly contentSha256: string;
  readonly sourcePublishedAt: number | null;
  readonly fetchedAt: number;
  readonly entryCount: number;
}

export interface ControlState {
  readonly activeGen: number | null;
  readonly keyVersion: number;
  readonly rotationTo: number | null;
  readonly active: ActiveGeneration | null;
}

interface ControlRow {
  active_gen: number | null;
  key_version: number;
  rotation_to: number | null;
  kind: GenerationKind | null;
  completeness: 'complete' | 'incomplete' | null;
  incomplete_reason: IncompleteReason | null;
  content_sha256: string | null;
  source_published_at: number | null;
  fetched_at: number | null;
  entry_count: number | null;
}

/// One statement, so the pointer and the generation it names are consistent.
export async function readControl(db: SqlDatabase): Promise<ControlState> {
  const row = await db
    .prepare(
      `SELECT c.active_gen, c.key_version, c.rotation_to, g.kind, g.completeness,
              g.incomplete_reason, g.content_sha256, g.source_published_at, g.fetched_at,
              g.entry_count
         FROM control c LEFT JOIN generations g ON g.gen_id = c.active_gen
        WHERE c.singleton = 1`,
    )
    .first<ControlRow>();
  if (row === null) throw new Error('intel store is not migrated');
  const active =
    row.active_gen === null || row.kind === null
      ? null
      : {
          genId: row.active_gen,
          kind: row.kind,
          completeness: row.completeness ?? 'complete',
          incompleteReason: row.incomplete_reason,
          contentSha256: row.content_sha256 ?? '',
          sourcePublishedAt: row.source_published_at,
          fetchedAt: row.fetched_at ?? 0,
          entryCount: row.entry_count ?? 0,
        };
  return { activeGen: row.active_gen, keyVersion: row.key_version, rotationTo: row.rotation_to, active };
}

export interface NewGeneration {
  readonly kind: GenerationKind;
  readonly completeness: 'complete' | 'incomplete';
  readonly incompleteReason: IncompleteReason | null;
  readonly keyVersion: number;
  readonly contentSha256: string;
  readonly sourcePublishedAt: number | null;
  readonly fetchedAt: number;
  readonly entryCount: number;
  readonly addedCount: number;
  readonly removedCount: number;
  readonly heldCount: number;
}

export interface Allocated {
  readonly genId: number;
  readonly parentGen: number | null;
}

/// Allocates a 'staging' generation whose parent is the CURRENT active one,
/// read inside the same statement. Returns null if the lease is lost or I4
/// would be violated (an un-reverted residue exists).
export async function allocateGeneration(
  db: SqlDatabase,
  lease: Lease,
  spec: NewGeneration,
  nowMs: number,
): Promise<Allocated | null> {
  const result = await db
    .prepare(
      `INSERT INTO generations
         (parent_gen, lease_fence, status, kind, completeness, incomplete_reason, key_version,
          content_sha256, source_published_at, fetched_at, entry_count, added_count,
          removed_count, held_count, created_at)
       SELECT c.active_gen, c.lease_fence, 'staging', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?
         FROM control c
        WHERE c.singleton = 1 AND c.lease_token = ? AND c.lease_fence = ?
          AND NOT EXISTS (SELECT 1 FROM generations g
                           WHERE g.gen_id > COALESCE(c.active_gen, 0) AND g.status <> 'reverted')`,
    )
    .bind(
      spec.kind,
      spec.completeness,
      spec.incompleteReason,
      spec.keyVersion,
      spec.contentSha256,
      spec.sourcePublishedAt,
      spec.fetchedAt,
      spec.entryCount,
      spec.addedCount,
      spec.removedCount,
      spec.heldCount,
      nowMs,
      lease.token,
      lease.fence,
    )
    .run();
  if (result.meta.changes !== 1) return null;
  const genId = result.meta.last_row_id;
  const row = await db
    .prepare('SELECT parent_gen FROM generations WHERE gen_id = ?')
    .bind(genId)
    .first<{ parent_gen: number | null }>();
  return { genId, parentGen: row?.parent_gen ?? null };
}

export interface StagedCounts {
  readonly added: number;
  readonly removed: number;
  readonly held: number;
  readonly materialised: number;
  readonly withdrawn: number;
}

/// Checks that exactly the planned rows were staged, then marks 'validated'.
export async function validateStaged(
  db: SqlDatabase,
  lease: Lease,
  genId: number,
  planned: StagedCounts,
): Promise<boolean> {
  const counts = await db
    .prepare(
      `SELECT (SELECT COUNT(*) FROM indicators WHERE added_gen = ?1)          AS added,
              (SELECT COUNT(*) FROM indicators WHERE removed_gen = ?1)        AS removed,
              (SELECT COUNT(*) FROM held_listings WHERE held_gen = ?1)        AS held,
              (SELECT COUNT(*) FROM held_listings WHERE materialised_gen = ?1) AS materialised,
              (SELECT COUNT(*) FROM held_listings WHERE withdrawn_gen = ?1)    AS withdrawn`,
    )
    .bind(genId)
    .first<StagedCounts>();
  if (
    counts === null ||
    counts.added !== planned.added ||
    counts.removed !== planned.removed ||
    counts.held !== planned.held ||
    counts.materialised !== planned.materialised ||
    counts.withdrawn !== planned.withdrawn
  ) {
    return false;
  }
  const marked = await db
    .prepare(
      `UPDATE generations SET status = 'validated'
        WHERE gen_id = ? AND status = 'staging' AND ${FENCE}`,
    )
    .bind(genId, lease.token, lease.fence)
    .run();
  return marked.meta.changes === 1;
}

export async function markFailed(db: SqlDatabase, lease: Lease, genId: number, nowMs: number) {
  await db
    .prepare(
      `UPDATE generations SET status = 'failed', closed_at = ?
        WHERE gen_id = ? AND status IN ('staging','validated') AND ${FENCE}`,
    )
    .bind(nowMs, genId, lease.token, lease.fence)
    .run();
}

export interface ActivationOptions {
  /// A sync confirms fresh content; a re-key does not, so staleness is kept.
  readonly confirmsContent: boolean;
  readonly keyVersion: number;
  readonly fetchedAt: number;
}

/// The compare-and-set activation (I3). Returns true when `genId` is active
/// afterwards — including on a retry after a lost response (idempotent).
export async function activateGeneration(
  db: SqlDatabase,
  lease: Lease,
  alloc: Allocated,
  options: ActivationOptions,
  nowMs: number,
): Promise<boolean> {
  const { genId, parentGen } = alloc;
  const bootstrap = parentGen === null ? 1 : 0;
  const isActive = '(SELECT active_gen FROM control WHERE singleton = 1) = ?';
  const results = await db.batch([
    db
      .prepare(
        `UPDATE control
            SET active_gen = ?,
                last_success_at = CASE WHEN ? = 1 THEN ? ELSE last_success_at END,
                last_error_code = CASE WHEN ? = 1 THEN NULL ELSE last_error_code END,
                key_version = ?
          WHERE singleton = 1 AND active_gen IS ? AND lease_token = ? AND lease_fence = ?
            AND EXISTS (SELECT 1 FROM generations WHERE gen_id = ? AND status = 'validated')`,
      )
      .bind(
        genId,
        options.confirmsContent ? 1 : 0,
        nowMs,
        options.confirmsContent ? 1 : 0,
        options.keyVersion,
        parentGen,
        lease.token,
        lease.fence,
        genId,
      ),
    db
      .prepare(
        `UPDATE generations SET status = 'active', activated_at = ?
          WHERE gen_id = ? AND status = 'validated' AND ${isActive}`,
      )
      .bind(nowMs, genId, genId),
    db
      .prepare(
        `UPDATE generations SET status = 'superseded', closed_at = ?
          WHERE gen_id = ? AND status = 'active' AND ${isActive}`,
      )
      .bind(nowMs, parentGen, genId),
    db
      .prepare(
        `INSERT OR IGNORE INTO observations
           (match_type, display_value, first_observed_gen, first_observed_at, present_at_bootstrap)
         SELECT match_type, display_value, ?, ?, ? FROM indicators
          WHERE added_gen = ? AND ${isActive}`,
      )
      .bind(genId, options.fetchedAt, bootstrap, genId, genId),
    db
      .prepare(
        `INSERT OR IGNORE INTO observations
           (match_type, display_value, first_observed_gen, first_observed_at, present_at_bootstrap)
         SELECT match_type, display_value, ?, ?, ? FROM held_listings
          WHERE held_gen = ? AND ${isActive}`,
      )
      .bind(genId, options.fetchedAt, bootstrap, genId, genId),
  ]);
  if (results[0]?.meta.changes === 1) return true;
  const control = await readControl(db);
  return control.activeGen === genId;
}

export async function recordAttempt(
  db: SqlDatabase,
  lease: Lease,
  errorCode: string | null,
  nowMs: number,
): Promise<void> {
  await db
    .prepare(
      `UPDATE control SET last_attempt_at = ?, last_error_code = ? WHERE singleton = 1 AND ${FENCE}`,
    )
    .bind(nowMs, errorCode, lease.token, lease.fence)
    .run();
}

/// Unchanged content: the active generation is confirmed current.
export async function heartbeat(db: SqlDatabase, lease: Lease, nowMs: number): Promise<void> {
  await db
    .prepare(
      `UPDATE control SET last_success_at = ?, last_attempt_at = ?, last_error_code = NULL
        WHERE singleton = 1 AND ${FENCE}`,
    )
    .bind(nowMs, nowMs, lease.token, lease.fence)
    .run();
}

/// What the rolling window has already applied (plan §4.7.3). Gross counts of
/// the generations that actually changed the list (not a re-key, not a withheld
/// one), excluding the very first load and any generation that closed a
/// confirmed suspicion (those changes were confirmed one by one). `baseline` is
/// the list as it stood at the window start.
export async function windowUsage(
  db: SqlDatabase,
  parentGen: number,
  visibleCount: number,
  nowMs: number,
  windowMs: number,
): Promise<WindowUsage> {
  const row = await db
    .prepare(
      `SELECT COALESCE(SUM(removed_count), 0) AS removed, COALESCE(SUM(added_count), 0) AS added
         FROM generations
        WHERE gen_id <= ? AND fetched_at >= ? AND parent_gen IS NOT NULL
          AND kind IN ('full','removals_only') AND status IN ('active','superseded')
          AND gen_id NOT IN (SELECT closed_gen FROM delisting_suspicions
                              WHERE status = 'confirmed' AND closed_gen IS NOT NULL)`,
    )
    .bind(parentGen, nowMs - windowMs)
    .first<{ removed: number; added: number }>();
  const removed = row?.removed ?? 0;
  const added = row?.added ?? 0;
  return { removed, added, baseline: Math.max(1, visibleCount + removed - added) };
}
