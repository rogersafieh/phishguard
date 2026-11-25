// The store side of a suspected mass delisting OR mass addition (plan §4.7.2,
// §4.7.3). Every write is
// fenced by the sync lease (I5), except the operator's acceptance, which is
// an audited human act like a hold decision (review/decisions.ts).
//
// A suspicion is HONOURED only while the generation that opened it, or a
// re-key of that generation, is the active one. A rollback, a later
// generation or a crash between activation and bookkeeping therefore never
// leaves a stale suspicion steering the sync: it is closed as `superseded`,
// and the next feed is judged afresh against the trusted list.

import type { SqlDatabase } from '../store/db.ts';
import { FENCE } from '../store/schema.ts';
import type { Lease } from './lease.ts';

export type SuspicionDirection = 'removal' | 'addition';

export interface Suspicion {
  readonly id: number;
  readonly openedGen: number;
  readonly trustedGen: number;
  readonly openedAt: number;
  readonly trustedFetchedAt: number;
  readonly trustedEntryCount: number;
  readonly suspectedCount: number;
  readonly direction: SuspicionDirection;
  readonly trigger: 'single_feed' | 'cumulative';
  /// Changes already applied in the window when it opened, and the window-start size.
  readonly priorChanged: number;
  readonly windowBaseline: number;
  readonly countedObservations: number;
  readonly lastCountedAt: number;
  readonly lastCountedPublishedAt: number | null;
  readonly lastJsonSha256: string | null;
  readonly lastJsonPublishedAt: number | null;
  readonly acceptedAt: number | null;
}

interface SuspicionRow {
  suspicion_id: number;
  opened_gen: number;
  trusted_gen: number;
  opened_at: number;
  trusted_fetched_at: number;
  trusted_entry_count: number;
  suspected_count: number;
  direction: SuspicionDirection;
  trigger_kind: 'single_feed' | 'cumulative';
  prior_changed: number;
  window_baseline: number;
  counted_observations: number;
  last_counted_at: number;
  last_counted_published_at: number | null;
  last_json_sha256: string | null;
  last_json_published_at: number | null;
  accepted_at: number | null;
}

const toSuspicion = (r: SuspicionRow): Suspicion => ({
  id: r.suspicion_id,
  openedGen: r.opened_gen,
  trustedGen: r.trusted_gen,
  openedAt: r.opened_at,
  trustedFetchedAt: r.trusted_fetched_at,
  trustedEntryCount: r.trusted_entry_count,
  suspectedCount: r.suspected_count,
  direction: r.direction,
  trigger: r.trigger_kind,
  priorChanged: r.prior_changed,
  windowBaseline: r.window_baseline,
  countedObservations: r.counted_observations,
  lastCountedAt: r.last_counted_at,
  lastCountedPublishedAt: r.last_counted_published_at,
  lastJsonSha256: r.last_json_sha256,
  lastJsonPublishedAt: r.last_json_published_at,
  acceptedAt: r.accepted_at,
});

/// The open suspicion that still governs `activeGen`, or null. Open
/// suspicions that no longer govern it are closed as `superseded`.
export async function governingSuspicion(
  db: SqlDatabase,
  lease: Lease,
  activeGen: number | null,
  nowMs: number,
): Promise<Suspicion | null> {
  const open = await db
    .prepare(`SELECT * FROM delisting_suspicions WHERE status = 'open' ORDER BY suspicion_id DESC`)
    .all<SuspicionRow>();
  let governing: Suspicion | null = null;
  for (const row of open.results) {
    const valid =
      governing === null &&
      activeGen !== null &&
      row.opened_gen <= activeGen &&
      (await db
        .prepare(
          `SELECT COUNT(*) AS n FROM generations
            WHERE gen_id > ? AND gen_id <= ? AND status IN ('active','superseded') AND kind <> 'rekey'`,
        )
        .bind(row.opened_gen, activeGen)
        .first<{ n: number }>())?.n === 0;
    if (valid) {
      governing = toSuspicion(row);
    } else {
      await closeSuspicion(db, lease, row.suspicion_id, 'superseded', 'no_longer_governs_active_generation', null, nowMs);
    }
  }
  return governing;
}

export interface NewSuspicion {
  readonly openedGen: number;
  readonly trustedGen: number;
  readonly openedAt: number;
  readonly openedPublishedAt: number | null;
  readonly openedSha256: string;
  readonly trustedFetchedAt: number;
  readonly trustedEntryCount: number;
  readonly suspected: readonly string[];
  readonly direction: SuspicionDirection;
  readonly trigger: 'single_feed' | 'cumulative';
  readonly priorChanged: number;
  readonly windowBaseline: number;
}

/// Records a new suspicion and its suspected set, in fenced chunks.
export async function createSuspicion(
  db: SqlDatabase,
  lease: Lease,
  spec: NewSuspicion,
  chunkRows: number,
  renew: () => Promise<void>,
): Promise<number | null> {
  const inserted = await db
    .prepare(
      `INSERT INTO delisting_suspicions
         (opened_gen, trusted_gen, opened_at, opened_published_at, trusted_fetched_at,
          trusted_entry_count, suspected_count, direction, trigger_kind, prior_changed,
          window_baseline, status, last_counted_at)
       SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'open', ? WHERE ${FENCE}`,
    )
    .bind(
      spec.openedGen,
      spec.trustedGen,
      spec.openedAt,
      spec.openedPublishedAt,
      spec.trustedFetchedAt,
      spec.trustedEntryCount,
      spec.suspected.length,
      spec.direction,
      spec.trigger,
      spec.priorChanged,
      Math.max(1, spec.windowBaseline),
      spec.openedAt,
      lease.token,
      lease.fence,
    )
    .run();
  if (inserted.meta.changes !== 1) return null;
  const id = inserted.meta.last_row_id;
  const size = Math.max(1, chunkRows);
  for (let i = 0; i < spec.suspected.length; i += size) {
    await renew();
    await db.batch(
      spec.suspected.slice(i, i + size).map((value) =>
        db
          .prepare(
            `INSERT OR IGNORE INTO suspected_removals (suspicion_id, display_value)
             SELECT ?, ? WHERE ${FENCE}`,
          )
          .bind(id, value, lease.token, lease.fence),
      ),
    );
  }
  await recordObservation(db, lease, id, spec.openedAt, spec.openedSha256, 'opened', spec.suspected.length, 0, null);
  return id;
}

export async function suspectedValues(db: SqlDatabase, id: number): Promise<string[]> {
  const rows = await db
    .prepare('SELECT display_value FROM suspected_removals WHERE suspicion_id = ? ORDER BY display_value')
    .bind(id)
    .all<{ display_value: string }>();
  return rows.results.map((r) => r.display_value);
}

/// Every content hash seen in this suspicion, the opening one included.
export async function seenContent(db: SqlDatabase, id: number): Promise<Set<string>> {
  const rows = await db
    .prepare('SELECT DISTINCT content_sha256 FROM suspicion_observations WHERE suspicion_id = ?')
    .bind(id)
    .all<{ content_sha256: string }>();
  return new Set(rows.results.map((r) => r.content_sha256));
}

export async function recordObservation(
  db: SqlDatabase,
  lease: Lease,
  id: number,
  at: number,
  sha: string,
  reason: string,
  persisting: number,
  reappeared: number,
  corroboration: string | null,
): Promise<void> {
  await db
    .prepare(
      `INSERT INTO suspicion_observations
         (suspicion_id, at, content_sha256, reason, persisting, reappeared, corroboration)
       SELECT ?, ?, ?, ?, ?, ?, ? WHERE ${FENCE}`,
    )
    .bind(id, at, sha, reason, persisting, reappeared, corroboration, lease.token, lease.fence)
    .run();
}

export async function countObservation(
  db: SqlDatabase,
  lease: Lease,
  id: number,
  at: number,
  publishedAt: number | null,
): Promise<number> {
  await db
    .prepare(
      `UPDATE delisting_suspicions
          SET counted_observations = counted_observations + 1,
              last_counted_at = ?, last_counted_published_at = COALESCE(?, last_counted_published_at)
        WHERE suspicion_id = ? AND status = 'open' AND ${FENCE}`,
    )
    .bind(at, publishedAt, id, lease.token, lease.fence)
    .run();
  const row = await db
    .prepare('SELECT counted_observations FROM delisting_suspicions WHERE suspicion_id = ?')
    .bind(id)
    .first<{ counted_observations: number }>();
  return row?.counted_observations ?? 0;
}

export async function recordCorroboration(
  db: SqlDatabase,
  lease: Lease,
  id: number,
  summary: string,
  jsonSha: string | null,
  jsonPublishedAt: number | null,
): Promise<void> {
  await db
    .prepare(
      `UPDATE delisting_suspicions
          SET last_corroboration = ?,
              last_json_sha256 = COALESCE(?, last_json_sha256),
              last_json_published_at = COALESCE(?, last_json_published_at)
        WHERE suspicion_id = ? AND ${FENCE}`,
    )
    .bind(summary, jsonSha, jsonPublishedAt, id, lease.token, lease.fence)
    .run();
}

export type ClosedStatus = 'confirmed' | 'refuted' | 'superseded';

export async function closeSuspicion(
  db: SqlDatabase,
  lease: Lease,
  id: number,
  status: ClosedStatus,
  reason: string,
  closedGen: number | null,
  nowMs: number,
): Promise<void> {
  await db
    .prepare(
      `UPDATE delisting_suspicions SET status = ?, closed_reason = ?, closed_gen = ?, closed_at = ?
        WHERE suspicion_id = ? AND status = 'open' AND ${FENCE}`,
    )
    .bind(status, reason, closedGen, nowMs, id, lease.token, lease.fence)
    .run();
}

export type AcceptOutcome = 'accepted' | 'unauthorised_reviewer' | 'reason_required' | 'not_open';

/// RECOVERY PROCEDURE, step 3 (plan §4.7.2): an authorised reviewer records
/// that a delisting the automatic rule cannot confirm (above the automatic
/// ceiling, or with no usable JSON) is genuine, citing the evidence. It does
/// NOT apply anything. The change still waits for K counted observations in
/// which the removals persist, and then applies on the next such feed.
export async function acceptSuspectedDelisting(
  db: SqlDatabase,
  input: { readonly suspicionId: number; readonly reviewer: string; readonly reason: string; readonly nowMs: number },
  reviewers: readonly string[],
): Promise<AcceptOutcome> {
  if (!reviewers.includes(input.reviewer)) return 'unauthorised_reviewer';
  const reason = input.reason.trim();
  if (reason.length === 0) return 'reason_required';
  const result = await db
    .prepare(
      `UPDATE delisting_suspicions SET accepted_at = ?, accepted_by = ?, accepted_reason = ?
        WHERE suspicion_id = ? AND status = 'open' AND accepted_at IS NULL`,
    )
    .bind(input.nowMs, input.reviewer, reason, input.suspicionId)
    .run();
  return result.meta.changes === 1 ? 'accepted' : 'not_open';
}
