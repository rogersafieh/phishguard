// T533/T536: physical revert of a generation, and recovery (plan I4, I6).
//
// Reverting generation G undoes everything G staged, and nothing else:
//   - indicators and hold keys created at G are deleted;
//   - holds created at G are deleted;
//   - every removed_gen / withdrawn_gen / materialised_gen equal to G is
//     cleared, so rows G removed become visible again;
//   - observations first recorded at G are deleted;
//   - G is marked 'reverted'.
// Every statement is fenced and naturally idempotent, so a revert interrupted
// half-way is simply run again. All of it is one batch, so a revert is atomic
// too (plan A1).
//
// Recovery reverts every generation above active_gen that is not already
// 'reverted', newest first, BEFORE anything new is allocated (I6). That keeps
// the linear-history invariant (I4) on which the numeric visibility rule rests.

import type { SqlDatabase } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { Lease } from './lease.ts';

export async function revertGeneration(
  db: SqlDatabase,
  lease: Lease,
  gen: number,
  nowMs: number,
): Promise<void> {
  const fenced = (sql: string, ...values: (string | number | null)[]) =>
    db.prepare(`${sql} AND ${FENCE}`).bind(...values, lease.token, lease.fence);

  await db.batch([
    fenced('DELETE FROM hold_keys WHERE added_gen = ?', gen),
    fenced('DELETE FROM held_listings WHERE held_gen = ?', gen),
    fenced('UPDATE held_listings SET withdrawn_gen = NULL WHERE withdrawn_gen = ?', gen),
    fenced('UPDATE held_listings SET materialised_gen = NULL WHERE materialised_gen = ?', gen),
    fenced('DELETE FROM indicators WHERE added_gen = ?', gen),
    fenced('UPDATE indicators SET removed_gen = NULL WHERE removed_gen = ?', gen),
    fenced('DELETE FROM observations WHERE first_observed_gen = ?', gen),
    fenced(
      "UPDATE generations SET status = 'reverted', closed_at = ? WHERE gen_id = ? AND status <> 'reverted'",
      nowMs,
      gen,
    ),
  ]);
}

/// Reverts every residue above the active generation. Returns how many.
export async function recover(db: SqlDatabase, lease: Lease, nowMs: number): Promise<number> {
  const residues = await db
    .prepare(
      `SELECT gen_id FROM generations
        WHERE gen_id > COALESCE((SELECT active_gen FROM control WHERE singleton = 1), 0)
          AND status <> 'reverted'
        ORDER BY gen_id DESC`,
    )
    .all<{ gen_id: number }>();
  for (const { gen_id } of residues.results) {
    await revertGeneration(db, lease, gen_id, nowMs);
  }
  return residues.results.length;
}
