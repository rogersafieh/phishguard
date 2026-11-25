// Per-source descriptors (plan §2, §4.7, §4.8).
//
// Thresholds and limits are DATA, not code, and the real sources carry `null`
// until they are set from staging measurement (T553). A descriptor with null
// gates cannot be synchronised: the job refuses rather than guess.

import type { MatchType } from '../types.ts';

export interface ActivationGates {
  /// R: removals above this share of the parent's entries → removals_only.
  readonly maxRemovalRatio: number;
  /// A: additions above this share of the parent's entries → removals_only.
  readonly maxAdditionRatio: number;
  /// K for a withheld MASS ADDITION: unchanged re-fetches that confirm it.
  /// (A suspected mass DELISTING uses `delisting` below, not this.)
  readonly confirmationsRequired: number;
  /// How a suspected mass delisting is confirmed (plan §4.7.2). PROVISIONAL
  /// values everywhere; production values wait for ≥ 7 days of observation.
  readonly delisting: DelistingConfirmation;
  /// ε: rejected entries above this share of all entries → failed.
  readonly maxParseErrorRatio: number;
  /// The entry-count floor; fewer entries → failed.
  readonly minEntries: number;
  /// S25: more new holds than this in one generation counts as a mass addition.
  readonly maxNewHoldsPerGeneration: number;
}

/// Persistence plus independent-format corroboration (owner, 2026-11-25,
/// round 10). Every ratio below states its denominator in plan §4.7.2.
export interface DelistingConfirmation {
  /// K: counted observations in which the suspected removals persist.
  readonly observationsRequired: number;
  /// Minimum spacing between two COUNTED observations, and between the
  /// opening feed and the first counted one.
  readonly minObservationIntervalMs: number;
  /// Of the suspected removals, the share that must still be absent from a
  /// feed for it to count. Below it, the suspicion is refuted.
  readonly minPersistenceRatio: number;
  /// Above this share of the trusted list, a delisting is never confirmed
  /// automatically, whatever the corroboration says (shared-origin risk).
  readonly maxAutoConfirmRemovalRatio: number;
  readonly corroboration: CorroborationThresholds;
}

export interface CorroborationThresholds {
  /// Of the persisting suspected removals, the share the JSON must show as
  /// removed (an explicit DeleteDate, or absence from a complete JSON).
  readonly minCorroborationRatio: number;
  /// Of the persisting suspected removals, the share the JSON may still show
  /// as ACTIVE before the TXT is taken to be wrong (contradicted).
  readonly maxContradictionRatio: number;
  /// Of the entries present in BOTH the trusted list and the current TXT, the
  /// share that must be active in the JSON for the JSON to count as complete.
  readonly minJsonCompletenessRatio: number;
  /// The JSON must have been fetched within this time of the TXT observation.
  readonly maxSnapshotGapMs: number;
  /// The JSON's publication time may lag its fetch time by at most this.
  readonly maxJsonAgeMs: number;
  /// Tolerated clock difference between the source's timestamps and ours.
  readonly clockSkewMs: number;
  /// Tolerated lag between the source's TXT and JSON publications.
  readonly txtJsonSkewMs: number;
}

export interface SourceLimits {
  readonly maxBytes: number;
  readonly maxEntries: number;
  readonly maxLineLength: number;
  /// Rows written per fenced batch; the lease is renewed between batches.
  readonly chunkRows: number;
  /// Rows deleted per garbage-collection run.
  readonly gcRowsPerRun: number;
}

export interface SourceDescriptor {
  readonly id: string;
  readonly displayName: string;
  /// The granularity the SOURCE defines for its entries (spec §5).
  readonly matchType: MatchType;
  readonly format: 'domain_list';
  /// Category recorded when an entry carries none; verbatim from the source,
  /// and only for a source that really documents one. NULL for a source that
  /// publishes no category (CERT Polska's lists carry none): the category is
  /// then stored and served as null, never invented.
  readonly defaultCategory: string | null;
  /// PhishGuard's OWN one-line description of what a listing means, shown beside
  /// a match. It is ours, not the source's, and the response identifies it as
  /// such (`displayDescription`, never `sourceCategory`).
  readonly listingDescription: string;
  /// Null until confirmed at G6 (plan A10). Never guessed.
  readonly fetchUrl: string | null;
  readonly staleAfterMs: number;
  readonly lookupTimeoutMs: number;
  /// H: how many past generations stay valid rollback targets.
  readonly rollbackHorizonGenerations: number;
  readonly limits: SourceLimits;
  readonly gates: ActivationGates | null;
}
