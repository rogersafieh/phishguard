// T534: activation gates (plan §4.7). Pure.
//
// Two different risks, two different treatments:
//
//   removals > R of the parent   → withheld, mass_delisting_unconfirmed
//       NOTHING from the feed is applied. A feed that suddenly drops a large
//       share of its entries may be truncated, partial or poisoned, and an
//       accepted removal silently stops warning about hosts that were
//       listed. The last TRUSTED list stays in force; the source is flagged
//       incomplete so a lookup reports it, and matches keep showing.
//       (Changed 2026-11-25. Before, removals were applied eagerly and a
//       truncated download with no Content-Length removed 50,880 indicators.)
//   additions (incl. new holds) > A of the parent, or new holds > the S25
//   flood limit                  → removals_only, mass_addition_unconfirmed
//       Ordinary removals apply, additions are withheld.
//   otherwise                    → full, complete
//
// R and A bound ONE feed. They are not enough alone: ten feeds that each stay
// under R would remove everything. So the changes APPLIED over a rolling window
// are bounded as well (plan §4.7.3; owner, round 11): removals already applied
// in the window plus this feed's, above `cumulative.maxRemovalRatio` of the
// list as it stood at the window start, trigger the same withholding as a
// single large feed; additions likewise.
//
// Both kinds of suspicion are then decided in sync/delisting.ts and
// sync/addition.ts: PERSISTENCE of the suspected entries over K counted
// observations plus JSON CORROBORATION, with an operator above the automatic
// ceiling. Identical content never counts (it would never occur on a live
// list, and a frozen source would produce it). Every later feed is diffed
// against the retained trusted list, so an unconfirmed change can never be
// absorbed into a "complete" list (F3).
//
// A confirmed suspicion is applied by judging the confirming feed WITHOUT the
// confirmed entries (run.ts filters them out of the diff given to this
// function), so the very change that was confirmed cannot re-trigger a gate.
//
// Below R and A, and inside the window limits, a change is legitimate and
// applies at once. Both cases are flagged `incomplete` while withheld: nothing
// withheld is ever presented as a no-match.

import type { ActivationGates } from '../sources/types.ts';
import type { FeedDiff } from './diff.ts';

/// What the rolling window has already applied (gross counts) and the size of
/// the list at the start of the window.
export interface WindowUsage {
  readonly removed: number;
  readonly added: number;
  readonly baseline: number;
}

export type GateTrigger = 'single_feed' | 'cumulative';

export type GateDecision =
  | { readonly kind: 'full' }
  | {
      readonly kind: 'removals_only';
      readonly reason: 'mass_addition_unconfirmed';
      readonly trigger: GateTrigger;
    }
  | {
      readonly kind: 'withheld';
      readonly reason: 'mass_delisting_unconfirmed';
      readonly trigger: GateTrigger;
    };

export function decideGeneration(
  diff: FeedDiff,
  parentEntryCount: number,
  gates: ActivationGates,
  window: WindowUsage | null = null,
): GateDecision {
  const added = diff.additions.length + diff.newHolds.length;
  // A mass delisting is checked FIRST: it withholds the WHOLE feed, so it must
  // be the recorded reason whenever it occurs (security review F3).
  if (parentEntryCount > 0 && diff.removals.length / parentEntryCount > gates.maxRemovalRatio) {
    return { kind: 'withheld', reason: 'mass_delisting_unconfirmed', trigger: 'single_feed' };
  }
  if (
    window !== null &&
    window.baseline > 0 &&
    diff.removals.length > 0 &&
    (window.removed + diff.removals.length) / window.baseline > gates.cumulative.maxRemovalRatio
  ) {
    return { kind: 'withheld', reason: 'mass_delisting_unconfirmed', trigger: 'cumulative' };
  }
  if (diff.newHolds.length > gates.maxNewHoldsPerGeneration) {
    return { kind: 'removals_only', reason: 'mass_addition_unconfirmed', trigger: 'single_feed' };
  }
  if (parentEntryCount > 0 && added / parentEntryCount > gates.maxAdditionRatio) {
    return { kind: 'removals_only', reason: 'mass_addition_unconfirmed', trigger: 'single_feed' };
  }
  if (
    window !== null &&
    window.baseline > 0 &&
    added > 0 &&
    (window.added + added) / window.baseline > gates.cumulative.maxAdditionRatio
  ) {
    return { kind: 'removals_only', reason: 'mass_addition_unconfirmed', trigger: 'cumulative' };
  }
  return { kind: 'full' };
}

/// Structural checks on the fetched feed, before anything is staged.
export function parseErrorTooHigh(entryLines: number, rejected: number, gates: ActivationGates) {
  return entryLines > 0 && rejected / entryLines > gates.maxParseErrorRatio;
}
