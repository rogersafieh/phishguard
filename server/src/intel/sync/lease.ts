// T533: the sync lease and its fence (plan I5; scenario "concurrent sync jobs").
//
// Acquisition is a compare-and-set on the control row: it succeeds only if no
// unexpired lease exists, and it increments `lease_fence`. Every later write
// by the job carries the FENCE clause (store/schema.ts), so a job whose lease
// expired — and was taken over — writes nothing at all. Renewal between
// chunks detects the loss and stops the job.

import type { SqlDatabase } from '../store/db.ts';

export interface Lease {
  readonly token: string;
  readonly fence: number;
}

export class LeaseLostError extends Error {
  constructor() {
    super('sync lease lost');
    this.name = 'LeaseLostError';
  }
}

export function newLeaseToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(16));
  return [...bytes].map((b) => b.toString(16).padStart(2, '0')).join('');
}

export async function acquireLease(
  db: SqlDatabase,
  token: string,
  nowMs: number,
  ttlMs: number,
): Promise<Lease | null> {
  const result = await db
    .prepare(
      `UPDATE control
          SET lease_token = ?, lease_fence = lease_fence + 1, lease_expires_at = ?,
              last_attempt_at = ?
        WHERE singleton = 1 AND (lease_token IS NULL OR lease_expires_at < ?)`,
    )
    .bind(token, nowMs + ttlMs, nowMs, nowMs)
    .run();
  if (result.meta.changes !== 1) return null;
  const row = await db
    .prepare('SELECT lease_fence FROM control WHERE singleton = 1 AND lease_token = ?')
    .bind(token)
    .first<{ lease_fence: number }>();
  return row === null ? null : { token, fence: row.lease_fence };
}

/// Extends the lease, or throws LeaseLostError if another job now holds it.
export async function renewLease(
  db: SqlDatabase,
  lease: Lease,
  nowMs: number,
  ttlMs: number,
): Promise<void> {
  const result = await db
    .prepare(
      `UPDATE control SET lease_expires_at = ?
        WHERE singleton = 1 AND lease_token = ? AND lease_fence = ? AND lease_expires_at >= ?`,
    )
    .bind(nowMs + ttlMs, lease.token, lease.fence, nowMs)
    .run();
  if (result.meta.changes !== 1) throw new LeaseLostError();
}

export async function releaseLease(db: SqlDatabase, lease: Lease): Promise<void> {
  await db
    .prepare(
      `UPDATE control SET lease_token = NULL, lease_expires_at = NULL
        WHERE singleton = 1 AND lease_token = ? AND lease_fence = ?`,
    )
    .bind(lease.token, lease.fence)
    .run();
}
