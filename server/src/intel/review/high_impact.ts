// T535: the high-impact set for quarantine (plan §5.1; G2a decisions of
// 2026-11-25).
//
// A NEW listing whose value falls in this set is withheld as a pending hold
// for human review instead of activating as a match. It is NEVER dropped and
// NEVER whitelisted: while held, affected lookups report `pending_review`
// (constitution v2.3.0 constraint item 9).
//
// MEMBERSHIP IS A NAMESPACE FACT, NEVER A RESEMBLANCE
// ---------------------------------------------------
// The rule asks "is the listed value's public suffix a protected zone?" or "is
// it inside an approved watchlist domain's own subtree?". `gov-il.com` and
// `gov.il.evil.example` are outside both, by construction: lookalikes are
// exactly what the feeds exist to report.
//
// WHAT IS DELIBERATELY ABSENT
// ---------------------------
// - The .ישראל equivalents (ממשל, צהל, ישוב): their binding rules text could
//   not be verified on 2026-11-25, and the owner directed that none be
//   assumed. Added only with a citation to the binding definition (T557).
// - ac.il, k12.il, net.il: restricted, but not the government, defence or
//   municipal bodies the owner approved.
// - The provisional brand registry (T443): never ownership evidence
//   (constitution item 10, FR-25.18). This module must not import it; a static
//   test enforces that.

export interface ProtectedZone {
  readonly zone: string;
  readonly citation: string;
}

const ISOC_IL_V1_11 =
  'ISOC-IL, Rules for the Allocation of Domain Names Under the .IL ccTLD, v1.11 (September 2026), §4.3';

export const PROTECTED_ZONES: readonly ProtectedZone[] = Object.freeze([
  Object.freeze({ zone: 'gov.il', citation: `${ISOC_IL_V1_11}: governmental entities` }),
  Object.freeze({ zone: 'idf.il', citation: `${ISOC_IL_V1_11}: Israel Defense Forces entities` }),
  Object.freeze({ zone: 'muni.il', citation: `${ISOC_IL_V1_11}: municipal and local authorities` }),
]);

export interface WatchlistEntry {
  /// A registrable domain.
  readonly domain: string;
  /// The organisation's own published statement of this domain.
  readonly citationUrl: string;
  readonly approvedBy: string;
  readonly approvedOn: string;
}

/// Owner-curated; EMPTY at start. Each entry needs a citation and a dated
/// owner approval. Provisional registry records may not populate it.
export const WATCHLIST: readonly WatchlistEntry[] = Object.freeze([]);

export type HoldTrigger = 'restricted_zone' | 'watchlist';

export function highImpactTrigger(
  value: string,
  watchlist: readonly WatchlistEntry[] = WATCHLIST,
): HoldTrigger | null {
  // Subtree membership, not "is the public suffix equal to the zone": a
  // future PSL entry beneath a protected zone (a private `x.gov.il` rule,
  // say) must not move that subtree out of review (security review F6).
  if (PROTECTED_ZONES.some((zone) => value === zone.zone || value.endsWith(`.${zone.zone}`))) {
    return 'restricted_zone';
  }
  if (watchlist.some((entry) => value === entry.domain || value.endsWith(`.${entry.domain}`))) {
    return 'watchlist';
  }
  return null;
}
