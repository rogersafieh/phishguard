// T534/T535: staging a generation's changes (plan I2, I5).
//
// Every row written here belongs to generation G, which is above active_gen
// until activation, so it is invisible by construction (I2): additions carry
// added_gen = G, removals removed_gen = G, hold changes held_gen /
// withdrawn_gen / materialised_gen = G. Every statement is fenced (I5), and
// the lease is renewed between chunks, so a job that has lost its lease stops
// and anything it already wrote is reverted by the next job's recovery.

import { indicatorKey, type KeyringEntry } from '../crypto/keyring.ts';
import type { SqlDatabase, SqlStatement, SqlValue } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { FeedEntry } from '../sources/domain_list.ts';
import type { LiveHold, NewHold, VisibleIndicator } from './diff.ts';
import type { Lease } from './lease.ts';

export interface StagePlan {
  readonly additions: readonly FeedEntry[];
  readonly removals: readonly VisibleIndicator[];
  readonly newHolds: readonly NewHold[];
  readonly materialisations: readonly { hold: LiveHold; entry: FeedEntry }[];
  readonly withdrawals: readonly LiveHold[];
}

export interface StageContext {
  readonly db: SqlDatabase;
  readonly lease: Lease;
  readonly genId: number;
  readonly parentGen: number | null;
  readonly key: KeyringEntry;
  readonly nowMs: number;
  readonly chunkRows: number;
  /// Called between chunks; throws LeaseLostError if the lease is gone.
  readonly renew: () => Promise<void>;
}

/// A unit of work whose statements must land in the same batch.
type Unit = readonly SqlStatement[];

export async function stageChanges(ctx: StageContext, plan: StagePlan): Promise<void> {
  const { db, lease, genId } = ctx;
  const parent = ctx.parentGen ?? 0;
  const fenced = (sql: string, ...values: SqlValue[]) =>
    db.prepare(sql).bind(...values, lease.token, lease.fence);

  const addIndicator = async (entry: FeedEntry): Promise<SqlStatement> =>
    fenced(
      `INSERT INTO indicators
         (key_hmac, key_version, match_type, display_value, source_category, source_listed_at, added_gen)
       SELECT ?, ?, ?, ?, ?, ?, ? WHERE ${FENCE}`,
      await indicatorKey(ctx.key, entry.matchType, entry.value),
      ctx.key.version,
      entry.matchType,
      entry.value,
      entry.category,
      entry.listedAt,
      genId,
    );

  const units: Unit[] = [];

  for (const removal of plan.removals) {
    units.push([
      fenced(
        `UPDATE indicators SET removed_gen = ?
          WHERE match_type = ? AND display_value = ? AND added_gen <= ? AND removed_gen IS NULL
            AND ${FENCE}`,
        genId,
        removal.matchType,
        removal.value,
        parent,
      ),
    ]);
  }
  for (const hold of plan.withdrawals) {
    units.push([
      fenced(
        `UPDATE held_listings SET withdrawn_gen = ?
          WHERE hold_id = ? AND withdrawn_gen IS NULL AND ${FENCE}`,
        genId,
        hold.holdId,
      ),
    ]);
  }
  for (const entry of plan.additions) {
    units.push([await addIndicator(entry)]);
  }
  for (const { hold, entry } of plan.materialisations) {
    units.push([
      await addIndicator(entry),
      fenced(
        `UPDATE held_listings SET materialised_gen = ?
          WHERE hold_id = ? AND decision = 'released' AND materialised_gen IS NULL AND ${FENCE}`,
        genId,
        hold.holdId,
      ),
    ]);
  }
  for (const { entry, trigger } of plan.newHolds) {
    units.push([
      fenced(
        `INSERT INTO held_listings
           (match_type, display_value, source_category, source_listed_at, trigger, held_gen, held_at)
         SELECT ?, ?, ?, ?, ?, ?, ? WHERE ${FENCE}`,
        entry.matchType,
        entry.value,
        entry.category,
        entry.listedAt,
        trigger,
        genId,
        ctx.nowMs,
      ),
      fenced(
        `INSERT INTO hold_keys (hold_id, key_version, key_hmac, added_gen)
         SELECT hold_id, ?, ?, ? FROM held_listings
          WHERE held_gen = ? AND match_type = ? AND display_value = ? AND ${FENCE}`,
        ctx.key.version,
        await indicatorKey(ctx.key, entry.matchType, entry.value),
        genId,
        genId,
        entry.matchType,
        entry.value,
      ),
    ]);
  }

  let batch: SqlStatement[] = [];
  for (const unit of units) {
    if (batch.length > 0 && batch.length + unit.length > ctx.chunkRows) {
      await db.batch(batch);
      await ctx.renew();
      batch = [];
    }
    batch.push(...unit);
  }
  if (batch.length > 0) {
    await db.batch(batch);
    await ctx.renew();
  }
}
