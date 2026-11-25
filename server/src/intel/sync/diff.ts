// T534/T535: what a fetched feed changes, relative to the active generation.
// Pure: no I/O.
//
// For each entry the source now lists:
//   already an active indicator (same category)  → unchanged
//   already an active indicator, new category    → removed and re-added
//   a live hold exists, decision 'released'      → MATERIALISE (indicator added)
//   a live hold exists, pending or rejected      → unchanged (pending stays
//                                                   pending; a rejection is a
//                                                   recorded human decision)
//   new, and in the high-impact set              → NEW HOLD (never an indicator)
//   new                                           → addition
// Active indicators the source no longer lists → removals.
// Live holds the source no longer lists        → withdrawals.

import type { FeedEntry } from '../sources/domain_list.ts';
import type { HoldTrigger } from '../review/high_impact.ts';
import type { MatchType } from '../types.ts';

export interface VisibleIndicator {
  readonly matchType: MatchType;
  readonly value: string;
  readonly category: string | null;
}

export interface LiveHold {
  readonly holdId: number;
  readonly matchType: MatchType;
  readonly value: string;
  readonly decision: 'released' | 'rejected' | null;
}

export interface NewHold {
  readonly entry: FeedEntry;
  readonly trigger: HoldTrigger;
}

export interface Materialisation {
  readonly hold: LiveHold;
  readonly entry: FeedEntry;
}

export interface FeedDiff {
  readonly additions: readonly FeedEntry[];
  readonly removals: readonly VisibleIndicator[];
  readonly newHolds: readonly NewHold[];
  readonly materialisations: readonly Materialisation[];
  readonly withdrawals: readonly LiveHold[];
  readonly unchanged: number;
}

const keyOf = (matchType: MatchType, value: string) => `${matchType}\u0000${value}`;

export function computeDiff(
  feed: readonly FeedEntry[],
  visible: readonly VisibleIndicator[],
  holds: readonly LiveHold[],
  triggerFor: (value: string) => HoldTrigger | null,
): FeedDiff {
  const visibleByKey = new Map(visible.map((v) => [keyOf(v.matchType, v.value), v]));
  const holdByKey = new Map(holds.map((h) => [keyOf(h.matchType, h.value), h]));
  const listed = new Set<string>();

  const additions: FeedEntry[] = [];
  const removals: VisibleIndicator[] = [];
  const newHolds: NewHold[] = [];
  const materialisations: Materialisation[] = [];
  let unchanged = 0;

  for (const entry of feed) {
    const key = keyOf(entry.matchType, entry.value);
    listed.add(key);
    const current = visibleByKey.get(key);
    if (current !== undefined) {
      if (current.category === entry.category) {
        unchanged += 1;
      } else {
        removals.push(current);
        additions.push(entry);
      }
      continue;
    }
    const hold = holdByKey.get(key);
    if (hold !== undefined) {
      if (hold.decision === 'released') materialisations.push({ hold, entry });
      else unchanged += 1;
      continue;
    }
    const trigger = triggerFor(entry.value);
    if (trigger !== null) newHolds.push({ entry, trigger });
    else additions.push(entry);
  }

  for (const [key, indicator] of visibleByKey) {
    if (!listed.has(key)) removals.push(indicator);
  }
  const withdrawals = holds.filter((hold) => !listed.has(keyOf(hold.matchType, hold.value)));

  return { additions, removals, newHolds, materialisations, withdrawals, unchanged };
}
