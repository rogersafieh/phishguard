// T536: bounded retention (plan §4.3, "bounded retention").
//
// The rollback horizon H keeps the active generation and its H most recent
// ancestors as valid rollback targets. A row removed at or before the oldest
// retained generation is invisible in EVERY retained generation (removed_gen ≤
// min_retained ≤ G), so deleting it changes no answer any retained generation
// can give. Older generations are compacted into tombstones: their rows stay
// for audit, but they are no longer rollback targets. Work per run is bounded.
// Decided holds and `rejected_content` are retained for audit.

import type { SqlDatabase } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { Lease } from './lease.ts';

export interface GcResult {
  readonly deletedRows: number;
  readonly compacted: number;
  readonly minRetained: number | null;
}

export async function collectGarbage(
  db: SqlDatabase,
  lease: Lease,
  horizon: number,
  maxRows: number,
): Promise<GcResult> {
  const control = await db
    .prepare('SELECT active_gen FROM control WHERE singleton = 1')
    .first<{ active_gen: number | null }>();
  let cursor = control?.active_gen ?? null;
  if (cursor === null) return { deletedRows: 0, compacted: 0, minRetained: null };

  // The active generation plus up to `horizon` ancestors.
  let minRetained = cursor;
  for (let kept = 0; kept < horizon && cursor !== null; kept += 1) {
    const row: { parent_gen: number | null } | null = await db
      .prepare('SELECT parent_gen FROM generations WHERE gen_id = ?')
      .bind(cursor)
      .first<{ parent_gen: number | null }>();
    cursor = row?.parent_gen ?? null;
    if (cursor !== null) minRetained = cursor;
  }

  const [deleted, compacted] = await db.batch([
    db
      .prepare(
        `DELETE FROM indicators WHERE rowid IN (
           SELECT rowid FROM indicators
            WHERE removed_gen IS NOT NULL AND removed_gen <= ? LIMIT ?)
           AND ${FENCE}`,
      )
      .bind(minRetained, maxRows, lease.token, lease.fence),
    db
      .prepare(
        `UPDATE generations SET compacted = 1
          WHERE gen_id < ? AND compacted = 0 AND status = 'superseded' AND ${FENCE}`,
      )
      .bind(minRetained, lease.token, lease.fence),
  ]);
  return {
    deletedRows: deleted?.meta.changes ?? 0,
    compacted: compacted?.meta.changes ?? 0,
    minRetained,
  };
}
