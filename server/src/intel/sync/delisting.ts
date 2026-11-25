// Confirming a suspected mass delisting (plan §4.7.2; owner, 2026-11-25,
// round 10). PURE: no I/O. The store side is suspicion.ts; the flow is run.ts.
//
// WHY NOT "THE SAME CONTENT K TIMES". The real CERT Polska list changes almost
// every 30 minutes: 9 of 9 snapshots had different hashes. Identical-content
// confirmation would therefore never confirm a genuine delisting, and would
// confirm exactly the case it should fear: a FROZEN source serving the same
// truncated file again and again.
//
// THE RULE. A suspicion is the set S of trusted entries a feed dropped when it
// removed more than R of the list. While it is open the last trusted
// generation stays active and NOTHING from any feed is applied. Then:
//
//   1. PERSISTENCE (each later TXT feed). Denominator: |S|.
//        persisting = |S \ feed|.  persisting / |S| < minPersistenceRatio
//        → REFUTED: the removals came back, so the opening feed was cut off.
//      An observation COUNTS only if its content differs from every one seen
//      in this suspicion (a frozen repeat never counts), it is at least
//      minObservationIntervalMs after the previous counted one (or the
//      opening), its own published-at (if any) is newer, and it removes no
//      further mass of entries outside S.
//   2. After K counted observations, CORROBORATION by the JSON format, which
//      is independent in FORMAT ONLY: same operator, same upstream. Rules
//      below, in order; the first that applies decides.
//   3. A delisting larger than maxAutoConfirmRemovalRatio of the trusted list
//      is never confirmed automatically: a fault upstream of both formats
//      would corroborate itself. It needs a recorded operator acceptance.
//
// Nothing here is a production threshold. Every value is provisional.

import type { CorroborationThresholds, CumulativeLimits, DelistingConfirmation } from '../sources/types.ts';

const MINUTE = 60_000;

/// PROVISIONAL values (owner, round 10): the evaluation default, never a
/// production threshold. They are frozen only after ≥ 7 days of observation.
export const PROVISIONAL_DELISTING_CONFIRMATION: DelistingConfirmation = Object.freeze({
  observationsRequired: 3,
  minObservationIntervalMs: 30 * MINUTE,
  minPersistenceRatio: 0.99,
  // 100 times the largest removed share seen in any real interval (0.10%):
  // a JSON cut at the same point as the TXT corroborates itself (plan §4.7.2),
  // so anything larger needs a recorded operator acceptance.
  maxAutoConfirmRemovalRatio: 0.1,
  // The same ceiling for a suspected mass ADDITION (plan §4.7.3).
  maxAutoConfirmAdditionRatio: 0.1,
  corroboration: Object.freeze({
    minCorroborationRatio: 0.99,
    maxContradictionRatio: 0.01,
    minJsonCompletenessRatio: 0.99,
    maxSnapshotGapMs: 120 * MINUTE,
    maxJsonAgeMs: 360 * MINUTE,
    clockSkewMs: 15 * MINUTE,
    txtJsonSkewMs: 120 * MINUTE,
  }),
});

/// PROVISIONAL (owner, round 11): a day of the worst observed churn (0.10% per
/// interval x 48) is under 5%, so 10% over 24 hours is twice that. Frozen only
/// after ≥ 7 days of observation.
export const PROVISIONAL_CUMULATIVE_LIMITS: CumulativeLimits = Object.freeze({
  windowMs: 24 * 60 * MINUTE,
  maxRemovalRatio: 0.1,
  maxAdditionRatio: 0.1,
});

/// The source's JSON listing, reduced to what corroboration needs.
export interface CorroborationSnapshot {
  /// When WE fetched it.
  readonly fetchedAt: number;
  /// When the SOURCE published it: its Last-Modified, or null if not given.
  readonly publishedAt: number | null;
  readonly contentSha256: string;
  /// Lower-cased domain → the source's DeleteDate (null: not deleted).
  readonly records: ReadonlyMap<string, { readonly insertedAt: number | null; readonly deletedAt: number | null }>;
}

export type ObservationReason =
  | 'counted'
  | 'identical_content'
  | 'too_soon'
  | 'not_newer'
  | 'additional_mass_removal'
  | 'additional_mass_addition'
  | 'refuted';

export interface ObservationInput {
  readonly suspected: readonly string[];
  readonly feed: ReadonlySet<string>;
  /// Removals of this feed against the trusted list that are NOT in S.
  readonly otherRemovals: number;
  readonly trustedEntryCount: number;
  readonly fetchedAt: number;
  readonly publishedAt: number | null;
  readonly contentSha256: string;
  readonly seenShas: ReadonlySet<string>;
  readonly lastCountedAt: number;
  readonly lastCountedPublishedAt: number | null;
  readonly maxRemovalRatio: number;
  readonly config: DelistingConfirmation;
}

export interface ObservationAssessment {
  readonly reason: ObservationReason;
  readonly persisting: number;
  readonly reappeared: number;
  readonly persistenceRatio: number;
  /// The suspected entries still absent from this feed (the next denominator).
  readonly persistingValues: readonly string[];
}

export function assessObservation(input: ObservationInput): ObservationAssessment {
  const persistingValues = input.suspected.filter((v) => !input.feed.has(v));
  return judgeObservation(input, persistingValues, 'additional_mass_removal');
}

/// A suspected mass ADDITION (plan §4.7.3). The same rule with the direction
/// reversed: the suspected additions PERSIST while they are still PRESENT in the
/// feed, and the feed must not add a further mass of entries outside S.
/// `otherRemovals` carries the additions outside S; `maxRemovalRatio` carries A.
/// In the result, `persisting` counts suspected additions still present and
/// `reappeared` counts those that have since vanished.
export function assessAdditionObservation(input: ObservationInput): ObservationAssessment {
  const persistingValues = input.suspected.filter((v) => input.feed.has(v));
  return judgeObservation(input, persistingValues, 'additional_mass_addition');
}

function judgeObservation(
  input: ObservationInput,
  persistingValues: readonly string[],
  massReason: 'additional_mass_removal' | 'additional_mass_addition',
): ObservationAssessment {
  const persisting = persistingValues.length;
  const total = input.suspected.length;
  const persistenceRatio = total === 0 ? 0 : persisting / total;
  const base = { persisting, reappeared: total - persisting, persistenceRatio, persistingValues };
  // Order matters: a frozen repeat says nothing, so it is checked before the
  // ratio; refutation is checked before spacing, because a feed that restores
  // the entries is decisive whenever it arrives.
  if (input.seenShas.has(input.contentSha256)) return { reason: 'identical_content', ...base };
  if (total === 0 || persistenceRatio < input.config.minPersistenceRatio) return { reason: 'refuted', ...base };
  if (input.trustedEntryCount > 0 && input.otherRemovals / input.trustedEntryCount > input.maxRemovalRatio) {
    return { reason: massReason, ...base };
  }
  if (input.fetchedAt - input.lastCountedAt < input.config.minObservationIntervalMs) return { reason: 'too_soon', ...base };
  if (
    input.publishedAt !== null &&
    input.lastCountedPublishedAt !== null &&
    input.publishedAt <= input.lastCountedPublishedAt
  ) {
    return { reason: 'not_newer', ...base };
  }
  return { reason: 'counted', ...base };
}

export type CorroborationStatus = 'corroborated' | 'contradicted' | 'incomplete';

export type CorroborationReason =
  | 'corroborated'
  | 'json_unavailable'
  | 'json_undated'
  | 'json_future_dated'
  | 'json_predates_suspicion'
  | 'json_stale'
  | 'json_frozen'
  | 'json_not_contemporaneous'
  | 'json_incomplete'
  | 'json_contradicts_txt'
  | 'insufficient_corroboration'
  | 'nothing_to_corroborate';

export interface CorroborationCounts {
  /// Denominator for the next three: the persisting suspected removals.
  readonly suspected: number;
  /// The JSON carries a valid DeleteDate (explicit evidence).
  readonly explicitDelete: number;
  /// The JSON has no record at all (expired and purged, or never there).
  readonly absent: number;
  /// The JSON shows the entry active: no DeleteDate, or one in the future.
  readonly stillActive: number;
  /// A DeleteDate the TXT contradicts: earlier than our last trusted sight of
  /// the entry by more than txtJsonSkewMs, or earlier than its InsertDate.
  readonly inconsistentDates: number;
  /// Denominator for completeness: entries in both the trusted list and the TXT.
  readonly stable: number;
  readonly stableActiveInJson: number;
}

export interface CorroborationResult {
  readonly status: CorroborationStatus;
  readonly reason: CorroborationReason;
  readonly counts: CorroborationCounts;
}

export interface CorroborationInput {
  readonly json: CorroborationSnapshot | null;
  /// The persisting suspected removals (from the latest counted observation).
  readonly suspected: readonly string[];
  /// Entries in both the trusted list and the latest TXT (not suspected).
  readonly stable: readonly string[];
  /// When the opening TXT was fetched: the JSON must be published after it.
  readonly openedAt: number;
  /// When we fetched the TRUSTED list in which every suspected entry was present.
  readonly trustedFetchedAt: number;
  /// When the latest TXT observation was fetched.
  readonly observedAt: number;
  /// The JSON seen at the previous corroboration attempt, if any.
  readonly previousJsonSha: string | null;
  readonly previousJsonPublishedAt: number | null;
  readonly thresholds: CorroborationThresholds;
}

const EMPTY: CorroborationCounts = Object.freeze({
  suspected: 0,
  explicitDelete: 0,
  absent: 0,
  stillActive: 0,
  inconsistentDates: 0,
  stable: 0,
  stableActiveInJson: 0,
});

const incomplete = (reason: CorroborationReason, counts: CorroborationCounts = EMPTY): CorroborationResult => ({
  status: 'incomplete',
  reason,
  counts,
});

/// The timing rules every JSON corroboration shares, removals and additions
/// alike. Returns the reason the snapshot cannot be used, or null if it can.
/// The JSON must be dated, not from the future, published after the suspicion
/// opened, fresh, not a frozen repeat, and fetched close to the TXT observation.
export function snapshotTimingProblem(
  json: CorroborationSnapshot,
  input: {
    readonly openedAt: number;
    readonly observedAt: number;
    readonly previousJsonSha: string | null;
    readonly previousJsonPublishedAt: number | null;
  },
  t: CorroborationThresholds,
): CorroborationReason | null {
  if (json.publishedAt === null) return 'json_undated';
  if (json.publishedAt > json.fetchedAt + t.clockSkewMs) return 'json_future_dated';
  if (json.publishedAt <= input.openedAt) return 'json_predates_suspicion';
  if (json.fetchedAt - json.publishedAt > t.maxJsonAgeMs) return 'json_stale';
  if (
    input.previousJsonSha !== null &&
    json.contentSha256 === input.previousJsonSha &&
    (input.previousJsonPublishedAt === null || json.publishedAt <= input.previousJsonPublishedAt)
  ) {
    return 'json_frozen';
  }
  if (Math.abs(json.fetchedAt - input.observedAt) > t.maxSnapshotGapMs) return 'json_not_contemporaneous';
  return null;
}

/// Decides whether the JSON corroborates the TXT's removals. In order:
///  a) availability and TIMING (the JSON must be dated, not from the future,
///     published after the suspicion opened, fresh, not a frozen repeat, and
///     fetched close to the TXT observation): otherwise `incomplete`;
///  b) CONTRADICTION: the JSON still shows too many suspected entries active →
///     `contradicted` (the TXT is the faulty one);
///  c) COMPLETENESS: the JSON must hold the stable entries, otherwise its
///     "absences" mean nothing → `incomplete`;
///  d) the share removed by explicit DeleteDate or absence → `corroborated`,
///     or `incomplete`.
export function evaluateCorroboration(input: CorroborationInput): CorroborationResult {
  const t = input.thresholds;
  const json = input.json;
  if (json === null) return incomplete('json_unavailable');
  if (input.suspected.length === 0) return incomplete('nothing_to_corroborate');
  const timing = snapshotTimingProblem(json, input, t);
  if (timing !== null) return incomplete(timing);

  let explicitDelete = 0;
  let absent = 0;
  let stillActive = 0;
  let inconsistentDates = 0;
  for (const value of input.suspected) {
    const record = json.records.get(value);
    if (record === undefined) {
      absent += 1;
      continue;
    }
    const deleted = record.deletedAt;
    if (deleted === null || deleted > json.fetchedAt + t.clockSkewMs) {
      stillActive += 1;
    } else if (
      deleted < input.trustedFetchedAt - t.txtJsonSkewMs ||
      (record.insertedAt !== null && deleted < record.insertedAt)
    ) {
      inconsistentDates += 1;
    } else {
      explicitDelete += 1;
    }
  }
  let stableActiveInJson = 0;
  for (const value of input.stable) {
    const record = json.records.get(value);
    if (record !== undefined && (record.deletedAt === null || record.deletedAt > json.fetchedAt + t.clockSkewMs)) {
      stableActiveInJson += 1;
    }
  }
  const counts: CorroborationCounts = {
    suspected: input.suspected.length,
    explicitDelete,
    absent,
    stillActive,
    inconsistentDates,
    stable: input.stable.length,
    stableActiveInJson,
  };
  if (stillActive / counts.suspected > t.maxContradictionRatio) {
    return { status: 'contradicted', reason: 'json_contradicts_txt', counts };
  }
  if (counts.stable === 0 || stableActiveInJson / counts.stable < t.minJsonCompletenessRatio) {
    return incomplete('json_incomplete', counts);
  }
  if ((explicitDelete + absent) / counts.suspected < t.minCorroborationRatio) {
    return incomplete('insufficient_corroboration', counts);
  }
  return { status: 'corroborated', reason: 'corroborated', counts };
}
