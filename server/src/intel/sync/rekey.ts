// T536: HMAC key rotation (plan §3.5; privacy item P4).
//
// Rotation reuses the normal generation pipeline instead of mutating rows in
// place, so it inherits every integrity guarantee:
//   1. beginRotation records the target version (owner action).
//   2. runRekey allocates a 'rekey' generation G. For every indicator visible
//      at the parent it adds the same listing keyed under the new version
//      (added_gen = G) and marks the old row removed_gen = G. Readers at the
//      parent see the old rows; readers at G see the new ones; a revert of G
//      restores the old rows exactly. Each live hold gains a hold_keys row
//      under the new version (added_gen = G).
//   3. Activation is the same CAS; it sets control.key_version and does NOT
//      refresh last_success_at, so a re-key never hides staleness.
//   4. finishRotation, once GC has removed every old-version row, deletes the
//      old hold keys and clears rotation_to. The owner then deletes the old key.
// Lookups bind candidates under every key in the keyring throughout.
//
// USER LOOKUP DATA PLAYS NO PART: only source indicators and holds are touched.

import { indicatorKey, keyringEntry, type Keyring } from '../crypto/keyring.ts';
import type { SqlDatabase, SqlStatement } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { MatchType } from '../types.ts';
import {
  activateGeneration,
  allocateGeneration,
  readControl,
  validateStaged,
  markFailed,
} from './generation.ts';
import type { Lease } from './lease.ts';
import { revertGeneration } from './revert.ts';

export async function beginRotation(db: SqlDatabase, newVersion: number): Promise<boolean> {
  const result = await db
    .prepare(
      `UPDATE control SET rotation_to = ?
        WHERE singleton = 1 AND rotation_to IS NULL AND key_version < ?`,
    )
    .bind(newVersion, newVersion)
    .run();
  return result.meta.changes === 1;
}

export type RekeyResult =
  | { readonly ok: true; readonly generation: number; readonly rekeyed: number; readonly holdKeys: number }
  | { readonly ok: false; readonly reason: 'no_rotation' | 'key_unavailable' | 'not_synchronised' | 'lease_lost' | 'staging_mismatch' };

export async function runRekey(
  db: SqlDatabase,
  lease: Lease,
  keyring: Keyring,
  chunkRows: number,
  renew: () => Promise<void>,
  nowMs: number,
): Promise<RekeyResult> {
  const control = await readControl(db);
  if (control.rotationTo === null) return { ok: false, reason: 'no_rotation' };
  if (control.active === null || control.activeGen === null) return { ok: false, reason: 'not_synchronised' };
  const next = keyringEntry(keyring, control.rotationTo);
  if (next === undefined) return { ok: false, reason: 'key_unavailable' };
  const parent = control.activeGen;
  const active = control.active;

  const rows = await db
    .prepare(
      `SELECT match_type, display_value, source_category, source_listed_at, key_version
         FROM indicators WHERE added_gen <= ? AND (removed_gen IS NULL OR removed_gen > ?)`,
    )
    .bind(parent, parent)
    .all<{
      match_type: MatchType;
      display_value: string;
      source_category: string | null;
      source_listed_at: number | null;
      key_version: number;
    }>();
  const holds = await db
    .prepare(
      `SELECT hold_id, match_type, display_value FROM held_listings
        WHERE held_gen <= ? AND withdrawn_gen IS NULL AND materialised_gen IS NULL
          AND (decision IS NULL OR decision = 'released')`,
    )
    .bind(parent)
    .all<{ hold_id: number; match_type: MatchType; display_value: string }>();

  const toRekey = rows.results.filter((row) => row.key_version !== next.version);
  const alloc = await allocateGeneration(
    db,
    lease,
    {
      kind: 'rekey',
      completeness: active.completeness,
      incompleteReason: active.incompleteReason,
      keyVersion: next.version,
      contentSha256: `rekey:${parent}:${next.version}`,
      sourcePublishedAt: active.sourcePublishedAt,
      fetchedAt: active.fetchedAt,
      entryCount: active.entryCount,
      addedCount: toRekey.length,
      removedCount: toRekey.length,
      heldCount: 0,
    },
    nowMs,
  );
  if (alloc === null) return { ok: false, reason: 'lease_lost' };
  const gen = alloc.genId;

  const statements: SqlStatement[] = [];
  for (const row of toRekey) {
    statements.push(
      db
        .prepare(
          `UPDATE indicators SET removed_gen = ?
            WHERE match_type = ? AND display_value = ? AND key_version = ? AND added_gen <= ?
              AND removed_gen IS NULL AND ${FENCE}`,
        )
        .bind(gen, row.match_type, row.display_value, row.key_version, parent, lease.token, lease.fence),
      db
        .prepare(
          `INSERT INTO indicators
             (key_hmac, key_version, match_type, display_value, source_category, source_listed_at, added_gen)
           SELECT ?, ?, ?, ?, ?, ?, ? WHERE ${FENCE}`,
        )
        .bind(
          await indicatorKey(next, row.match_type, row.display_value),
          next.version,
          row.match_type,
          row.display_value,
          row.source_category,
          row.source_listed_at,
          gen,
          lease.token,
          lease.fence,
        ),
    );
  }
  for (const hold of holds.results) {
    statements.push(
      db
        .prepare(
          `INSERT OR IGNORE INTO hold_keys (hold_id, key_version, key_hmac, added_gen)
           SELECT ?, ?, ?, ? WHERE ${FENCE}`,
        )
        .bind(
          hold.hold_id,
          next.version,
          await indicatorKey(next, hold.match_type, hold.display_value),
          gen,
          lease.token,
          lease.fence,
        ),
    );
  }
  for (let i = 0; i < statements.length; i += chunkRows) {
    await db.batch(statements.slice(i, i + chunkRows));
    await renew();
  }

  const valid = await validateStaged(db, lease, gen, {
    added: toRekey.length,
    removed: toRekey.length,
    held: 0,
    materialised: 0,
    withdrawn: 0,
  });
  if (!valid) {
    await markFailed(db, lease, gen, nowMs);
    await revertGeneration(db, lease, gen, nowMs);
    return { ok: false, reason: 'staging_mismatch' };
  }
  const activated = await activateGeneration(
    db,
    lease,
    alloc,
    { confirmsContent: false, keyVersion: next.version, fetchedAt: active.fetchedAt },
    nowMs,
  );
  if (!activated) return { ok: false, reason: 'lease_lost' };
  return { ok: true, generation: gen, rekeyed: toRekey.length, holdKeys: holds.results.length };
}

/// Completes a rotation once no row under an older key version remains.
export async function finishRotation(
  db: SqlDatabase,
  lease: Lease,
): Promise<{ readonly ok: boolean; readonly remainingOldRows: number }> {
  const control = await readControl(db);
  if (control.rotationTo === null || control.keyVersion !== control.rotationTo) {
    return { ok: false, remainingOldRows: -1 };
  }
  const remaining = await db
    .prepare('SELECT COUNT(*) AS n FROM indicators WHERE key_version < ?')
    .bind(control.keyVersion)
    .first<{ n: number }>();
  const n = remaining?.n ?? 0;
  if (n > 0) return { ok: false, remainingOldRows: n };
  await db.batch([
    db
      .prepare(`DELETE FROM hold_keys WHERE key_version < ? AND ${FENCE}`)
      .bind(control.keyVersion, lease.token, lease.fence),
    db
      .prepare(`UPDATE control SET rotation_to = NULL WHERE singleton = 1 AND ${FENCE}`)
      .bind(lease.token, lease.fence),
  ]);
  return { ok: true, remainingOldRows: 0 };
}
