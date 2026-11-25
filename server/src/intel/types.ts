// Feature 005 (FR-25): shared vocabulary for the threat-intelligence module.
//
// Nothing in src/intel/ is reachable from the router before M4 (T570), and
// nothing is exposed to users before G9. See specs/005-threat-intelligence/.

/// How far a listing reaches (spec §5). Feature 005 is hostname-only (D10),
/// so there is deliberately no exact-URL match type.
export type MatchType = 'exact_host' | 'domain_and_subdomains';

export const MATCH_TYPES: readonly MatchType[] = ['exact_host', 'domain_and_subdomains'];

/// Why a valid hostname cannot be checked. Never rendered as a no-match.
export type UnsupportedReason =
  | 'ip_literal'
  | 'non_ldh_label'
  | 'no_listed_public_suffix'
  | 'is_public_suffix';

/// Why a source contributed nothing to a check (contract SourceResult).
export type UnavailableReason =
  | 'not_yet_synchronised'
  | 'disabled'
  | 'licence_review_overdue'
  | 'query_failed'
  | 'timeout';

/// Why an active generation is flagged partial (contract Condition).
export type IncompleteReason =
  | 'mass_delisting_unconfirmed'
  | 'mass_addition_unconfirmed'
  | 'resource_cap';

/// 'withheld' (2026-11-25): a suspected mass delisting. The generation carries the
/// last TRUSTED list forward unchanged, applies none of the feed's changes, and
/// is flagged incomplete until its suspicion is confirmed (the removals persist
/// over K counted observations and the JSON corroborates them) or refuted
/// (plan §4.7.2). Identical re-fetches never confirm it.
export type GenerationKind = 'full' | 'removals_only' | 'withheld' | 'rekey';
