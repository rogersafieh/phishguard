// T535: the human-review escalation deadline (owner decision 2026-11-25).
//
// 72 hours after a hold is created, an undecided hold is ESCALATED: it gets
// `escalated_at` and the operator receives a local administrative alert
// carrying source-side information only.
//
// EXPIRY NEVER DECIDES. This function cannot release or reject — it does not
// touch `decision` — and an overdue hold keeps reporting pending_review. It
// never lapses into "not listed" (constitution item 9, security review S23).
// Escalation is idempotent: a hold is escalated once.

import type { AlertSink } from '../alerts.ts';
import type { SqlDatabase } from '../store/db.ts';

export const REVIEW_DEADLINE_MS = 72 * 60 * 60 * 1000;

export async function escalateOverdueHolds(
  db: SqlDatabase,
  sourceId: string,
  nowMs: number,
  alerts: AlertSink,
  deadlineMs: number = REVIEW_DEADLINE_MS,
): Promise<number> {
  const overdue = await db
    .prepare(
      `SELECT hold_id, display_value, held_at FROM held_listings
        WHERE decision IS NULL AND withdrawn_gen IS NULL AND escalated_at IS NULL
          AND held_at <= ?
          AND held_gen <= (SELECT active_gen FROM control WHERE singleton = 1)`,
    )
    .bind(nowMs - deadlineMs)
    .all<{ hold_id: number; display_value: string; held_at: number }>();

  let escalated = 0;
  for (const hold of overdue.results) {
    const marked = await db
      .prepare(
        'UPDATE held_listings SET escalated_at = ? WHERE hold_id = ? AND escalated_at IS NULL AND decision IS NULL',
      )
      .bind(nowMs, hold.hold_id)
      .run();
    if (marked.meta.changes !== 1) continue;
    escalated += 1;
    alerts.emit({
      kind: 'hold_review_overdue',
      sourceId,
      holdId: hold.hold_id,
      listedValue: hold.display_value,
      heldAt: hold.held_at,
      ageMs: nowMs - hold.held_at,
    });
  }
  return escalated;
}
