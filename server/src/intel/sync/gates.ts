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
// A withheld MASS ADDITION is applied once the same content has been re-fetched
// K more times (`confirmed`). A suspected mass DELISTING is not confirmed here:
// it opens a suspicion, and sync/delisting.ts decides it from the PERSISTENCE of
// the removals over K counted observations plus JSON corroboration (plan §4.7.2;
// identical content never counts). Every later feed is diffed against the
// retained trusted list, so an unconfirmed delisting can never be absorbed into
// a "complete" list (F3).
//
// Below R, a delisting is legitimate and applies at once. Both cases are
// flagged `incomplete` while withheld: nothing withheld is ever presented as a
// no-match.

import type { ActivationGates } from '../sources/types.ts';
import type { FeedDiff } from './diff.ts';

export type GateDecision =
  | { readonly kind: 'full' }
  | {
      readonly kind: 'removals_only';
      readonly reason: 'mass_addition_unconfirmed';
    }
  | {
      readonly kind: 'withheld';
      readonly reason: 'mass_delisting_unconfirmed';
    };

export function decideGeneration(
  diff: FeedDiff,
  parentEntryCount: number,
  gates: ActivationGates,
  confirmed: boolean,
): GateDecision {
  if (confirmed) return { kind: 'full' };
  const added = diff.additions.length + diff.newHolds.length;
  // A mass delisting is checked FIRST: it withholds the WHOLE feed, so it must
  // be the recorded reason whenever it occurs (security review F3).
  if (parentEntryCount > 0 && diff.removals.length / parentEntryCount > gates.maxRemovalRatio) {
    return { kind: 'withheld', reason: 'mass_delisting_unconfirmed' };
  }
  if (diff.newHolds.length > gates.maxNewHoldsPerGeneration) {
    return { kind: 'removals_only', reason: 'mass_addition_unconfirmed' };
  }
  if (parentEntryCount > 0 && added / parentEntryCount > gates.maxAdditionRatio) {
    return { kind: 'removals_only', reason: 'mass_addition_unconfirmed' };
  }
  return { kind: 'full' };
}

/// Structural checks on the fetched feed, before anything is staged.
export function parseErrorTooHigh(entryLines: number, rejected: number, gates: ActivationGates) {
  return entryLines > 0 && rejected / entryLines > gates.maxParseErrorRatio;
}
