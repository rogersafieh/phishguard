// Corroborating a suspected mass ADDITION (plan §4.7.3; owner, 2026-11-25,
// round 11). PURE: no I/O. The persistence rule lives with the delisting one
// (`assessAdditionObservation` in delisting.ts); this file is the JSON side.
//
// WHY THIS EXISTS. A withheld mass addition used to be confirmed by receiving
// the SAME COMPLETE FILE again. The real list changes about every 30 minutes, so
// that never happens: the additions were withheld forever, and a frozen source
// serving one file repeatedly would have confirmed them instead.
//
// FALSE-POSITIVE CONSEQUENCE. A poisoned mass addition lists legitimate
// domains, so users are told a harmless site appears in a phishing list. The
// rule therefore asks for more than a repeat: persistence over K different
// feeds, a second FORMAT that shows the same entries as active and newly
// inserted, and an operator for anything above the automatic ceiling. The JSON
// is independent in format, not in origin: a fault upstream of both corroborates
// itself, which is what the ceiling is for. High-impact entries are still
// quarantined for human review AFTER confirmation (they never go live by this
// path), because confirmation applies the feed through the ordinary diff.
//
// Provisional values only (see PROVISIONAL_DELISTING_CONFIRMATION).

import type { CorroborationThresholds } from '../sources/types.ts';
import {
  snapshotTimingProblem,
  type CorroborationReason,
  type CorroborationSnapshot,
  type CorroborationStatus,
} from './delisting.ts';

export interface AdditionCorroborationCounts {
  /// Denominator: the persisting suspected additions.
  readonly suspected: number;
  /// Active in the JSON and inserted inside the window we expect.
  readonly present: number;
  /// Absent from the JSON, or carrying a DeleteDate already in the past.
  readonly missingOrDeleted: number;
  /// Active in the JSON, but with an InsertDate that does not fit a NEW entry:
  /// missing, in the future, or older than our last trusted sight of the list.
  readonly inconsistentDates: number;
  /// Denominator for completeness: entries in both the trusted list and the TXT.
  readonly stable: number;
  readonly stableActiveInJson: number;
}

export interface AdditionCorroborationResult {
  readonly status: CorroborationStatus;
  readonly reason: CorroborationReason;
  readonly counts: AdditionCorroborationCounts;
}

export interface AdditionCorroborationInput {
  readonly json: CorroborationSnapshot | null;
  /// The persisting suspected additions (from the latest counted observation).
  readonly suspected: readonly string[];
  /// Entries in both the trusted list and the latest TXT (not suspected).
  readonly stable: readonly string[];
  readonly openedAt: number;
  /// When we fetched the TRUSTED list, in which no suspected entry was present.
  readonly trustedFetchedAt: number;
  readonly observedAt: number;
  readonly previousJsonSha: string | null;
  readonly previousJsonPublishedAt: number | null;
  readonly thresholds: CorroborationThresholds;
}

const EMPTY: AdditionCorroborationCounts = Object.freeze({
  suspected: 0,
  present: 0,
  missingOrDeleted: 0,
  inconsistentDates: 0,
  stable: 0,
  stableActiveInJson: 0,
});

const incomplete = (
  reason: CorroborationReason,
  counts: AdditionCorroborationCounts = EMPTY,
): AdditionCorroborationResult => ({ status: 'incomplete', reason, counts });

/// In order, the first rule that applies decides:
///  a) availability and TIMING (shared with removals): otherwise `incomplete`;
///  b) CONTRADICTION: too many suspected additions are absent from, or deleted
///     in, a JSON that is fresh and contemporaneous → `contradicted` (the TXT
///     is the faulty one);
///  c) COMPLETENESS: the JSON must hold the stable entries, otherwise it cannot
///     vouch for anything → `incomplete`;
///  d) the share that is active AND newly inserted → `corroborated`, or
///     `incomplete`.
export function evaluateAdditionCorroboration(input: AdditionCorroborationInput): AdditionCorroborationResult {
  const t = input.thresholds;
  const json = input.json;
  if (json === null) return incomplete('json_unavailable');
  if (input.suspected.length === 0) return incomplete('nothing_to_corroborate');
  const timing = snapshotTimingProblem(json, input, t);
  if (timing !== null) return incomplete(timing);

  let present = 0;
  let missingOrDeleted = 0;
  let inconsistentDates = 0;
  for (const value of input.suspected) {
    const record = json.records.get(value);
    if (record === undefined || (record.deletedAt !== null && record.deletedAt <= json.fetchedAt + t.clockSkewMs)) {
      missingOrDeleted += 1;
      continue;
    }
    const inserted = record.insertedAt;
    if (
      inserted === null ||
      inserted > json.fetchedAt + t.clockSkewMs ||
      inserted < input.trustedFetchedAt - t.txtJsonSkewMs
    ) {
      inconsistentDates += 1;
    } else {
      present += 1;
    }
  }
  let stableActiveInJson = 0;
  for (const value of input.stable) {
    const record = json.records.get(value);
    if (record !== undefined && (record.deletedAt === null || record.deletedAt > json.fetchedAt + t.clockSkewMs)) {
      stableActiveInJson += 1;
    }
  }
  const counts: AdditionCorroborationCounts = {
    suspected: input.suspected.length,
    present,
    missingOrDeleted,
    inconsistentDates,
    stable: input.stable.length,
    stableActiveInJson,
  };
  if (missingOrDeleted / counts.suspected > t.maxContradictionRatio) {
    return { status: 'contradicted', reason: 'json_contradicts_txt', counts };
  }
  if (counts.stable === 0 || stableActiveInJson / counts.stable < t.minJsonCompletenessRatio) {
    return incomplete('json_incomplete', counts);
  }
  if (present / counts.suspected < t.minCorroborationRatio) {
    return incomplete('insufficient_corroboration', counts);
  }
  return { status: 'corroborated', reason: 'corroborated', counts };
}
