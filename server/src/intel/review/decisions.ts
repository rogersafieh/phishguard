// T535: human review of held listings (plan §5.3; owner decisions 2026-11-25;
// security review S24, S28).
//
// - Only an AUTHORISED reviewer may decide. Initially that is the project
//   owner alone.
// - Release: the next generation stages the indicator (sync/diff.ts); until
//   that generation is active the hold still reports pending_review.
// - Reject: requires a recorded reason; the value stays excluded while the
//   source keeps listing it.
// - Nothing here is automatic, and nothing here is reachable over HTTP: this
//   is a library for restricted, authenticated operator tooling. The Worker
//   registers no review route (test/intel/boundaries.test.ts).
// - A decision is final for that hold. Re-listing after the source withdraws
//   the value creates a new hold.

import type { SqlDatabase } from '../store/db.ts';

/// Identities allowed to decide holds. The project owner only, initially.
export const AUTHORISED_REVIEWERS: readonly string[] = Object.freeze(['project-owner']);

export type HoldDecisionResult =
  | 'decided'
  | 'unauthorised_reviewer'
  | 'reason_required'
  | 'not_open';

export interface HoldDecision {
  readonly holdId: number;
  readonly decision: 'released' | 'rejected';
  readonly reviewer: string;
  readonly reason: string | null;
  readonly nowMs: number;
}

export async function decideHold(
  db: SqlDatabase,
  input: HoldDecision,
  reviewers: readonly string[] = AUTHORISED_REVIEWERS,
): Promise<HoldDecisionResult> {
  if (!reviewers.includes(input.reviewer)) return 'unauthorised_reviewer';
  const reason = input.reason?.trim() ?? '';
  if (input.decision === 'rejected' && reason.length === 0) return 'reason_required';

  // Only a live, undecided hold in the ACTIVE generation can be decided. The
  // audit row is written in the same transaction, from the row just decided,
  // and survives any later revert of the hold (security review F2).
  const [decided] = await db.batch([
    db
      .prepare(
        `UPDATE held_listings
            SET decision = ?, decided_at = ?, decided_by = ?, decision_reason = ?
          WHERE hold_id = ? AND decision IS NULL AND withdrawn_gen IS NULL
            AND held_gen <= (SELECT active_gen FROM control WHERE singleton = 1)`,
      )
      .bind(input.decision, input.nowMs, input.reviewer, reason.length > 0 ? reason : null, input.holdId),
    db
      .prepare(
        `INSERT OR IGNORE INTO hold_decisions
           (hold_id, held_gen, match_type, display_value, source_category,
            decision, decided_at, decided_by, decision_reason)
         SELECT hold_id, held_gen, match_type, display_value, source_category,
                decision, decided_at, decided_by, decision_reason
           FROM held_listings
          WHERE hold_id = ? AND decision = ? AND decided_at = ? AND decided_by = ?`,
      )
      .bind(input.holdId, input.decision, input.nowMs, input.reviewer),
  ]);
  return decided?.meta.changes === 1 ? 'decided' : 'not_open';
}
