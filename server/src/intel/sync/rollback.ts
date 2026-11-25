// T536: rollback to an earlier generation (plan §4.3, "rollback followed by
// another sync").
//
//   (a) ONE transaction CASes active_gen back to target T, marks every
//       generation above T 'reverting', and records their content hashes as
//       rejected. Readers are correct IMMEDIATELY: rows added above T are
//       invisible at T, and rows removed above T are visible again.
//   (b) Recovery then physically reverts the residues, newest first.
//   (c) I4 blocks any new generation until (b) has finished.
//   (d) The next sync diffs against T and refuses the rejected content, so the
//       rolled-back data is not silently re-applied.
//
// T must be a retained, complete, uncompacted ANCESTOR of the active
// generation, and its own content must not have been rejected.
//
// Rollback is an operator action, invoked from restricted operator tooling
// (never a public endpoint), and it runs under the sync lease.

import type { SqlDatabase } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { Lease } from './lease.ts';
import { recover } from './revert.ts';

export type RollbackResult =
  | { readonly ok: true; readonly reverted: number }
  | {
      readonly ok: false;
      readonly reason: 'not_an_ancestor' | 'not_retained' | 'incomplete_target' | 'rejected_target' | 'conflict';
    };

interface GenRow {
  gen_id: number;
  parent_gen: number | null;
  status: string;
  completeness: string;
  compacted: number;
  content_sha256: string;
}

export async function rollbackTo(
  db: SqlDatabase,
  lease: Lease,
  target: number,
  nowMs: number,
): Promise<RollbackResult> {
  const control = await db
    .prepare('SELECT active_gen FROM control WHERE singleton = 1')
    .first<{ active_gen: number | null }>();
  const current = control?.active_gen ?? null;
  if (current === null || current === target) return { ok: false, reason: 'not_an_ancestor' };

  // Walk the parent chain from the active generation.
  let cursor: number | null = current;
  let targetRow: GenRow | null = null;
  while (cursor !== null) {
    const row: GenRow | null = await db
      .prepare(
        `SELECT gen_id, parent_gen, status, completeness, compacted, content_sha256
           FROM generations WHERE gen_id = ?`,
      )
      .bind(cursor)
      .first<GenRow>();
    if (row === null) break;
    if (row.gen_id === target) {
      targetRow = row;
      break;
    }
    cursor = row.parent_gen;
  }
  if (targetRow === null) return { ok: false, reason: 'not_an_ancestor' };
  if (targetRow.status !== 'superseded' || targetRow.compacted === 1) {
    return { ok: false, reason: 'not_retained' };
  }
  if (targetRow.completeness !== 'complete') return { ok: false, reason: 'incomplete_target' };
  const rejected = await db
    .prepare('SELECT 1 AS hit FROM rejected_content WHERE content_sha256 = ?')
    .bind(targetRow.content_sha256)
    .first();
  if (rejected !== null) return { ok: false, reason: 'rejected_target' };

  const isTarget = '(SELECT active_gen FROM control WHERE singleton = 1) = ?';
  const results = await db.batch([
    // key_version follows the target: its rows are keyed with the target's
    // version, and the lookup refuses a keyring that lacks it (security
    // review F5). Rolling back past a re-key leaves the rotation pending.
    db
      .prepare(
        `UPDATE control
            SET active_gen = ?,
                key_version = (SELECT key_version FROM generations WHERE gen_id = ?)
          WHERE singleton = 1 AND active_gen = ? AND ${FENCE}`,
      )
      .bind(target, target, current, lease.token, lease.fence),
    db
      .prepare(
        `INSERT OR IGNORE INTO rejected_content (content_sha256, gen_id, reason, at)
         SELECT content_sha256, gen_id, 'rolled_back', ? FROM generations
          WHERE gen_id > ? AND status IN ('active','superseded','validated') AND ${isTarget}`,
      )
      .bind(nowMs, target, target),
    db
      .prepare(
        `UPDATE generations SET status = 'reverting', closed_at = ?
          WHERE gen_id > ? AND status IN ('active','superseded','validated') AND ${isTarget}`,
      )
      .bind(nowMs, target, target),
    db
      .prepare(
        `UPDATE generations SET status = 'active', closed_at = NULL
          WHERE gen_id = ? AND status = 'superseded' AND ${isTarget}`,
      )
      .bind(target, target),
  ]);
  if (results[0]?.meta.changes !== 1) return { ok: false, reason: 'conflict' };

  const reverted = await recover(db, lease, nowMs);
  return { ok: true, reverted };
}
