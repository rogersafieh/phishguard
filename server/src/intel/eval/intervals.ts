// G7 statistics (Feature 005, rounds 9 and 10).
//
// For INDEPENDENT observations, every acceptance claim uses the ONE-SIDED
// EXACT (Clopper–Pearson) bound at 95% (alpha = 0.05). Each claim is one-sided:
//   - false positives and any "must be low" claim need an UPPER bound;
//   - coverage and any "must be at least" claim need a LOWER bound.
// A two-sided 95% interval puts alpha/2 in each tail, so its one-sided bound
// is only 97.5% confident; the earlier Wilson figures were two-sided and
// approximate, and are superseded (g7-proposal.md §2).
//
// Dependence (round 10 correction). Items from one campaign, or one operator's
// domains, are not independent, and the exact bound then does not hold.
//   - CAMPAIGN LEVEL: with the campaign as the unit, campaigns treated as
//     independent, the exact bound applies to campaign counts
//     (campaignLowerBound). This is the only dependence-aware figure here that
//     is an exact Clopper–Pearson bound, and only under that assumption.
//   - DESIGN-EFFECT ADJUSTED: the exact formula evaluated on an effective sample
//     n / DEFF, DEFF = 1 + (m - 1) * rho, rounded conservatively. This is an
//     APPROXIMATION. It is NOT an exact Clopper–Pearson interval and must never
//     be reported as one (approx* names). rho is an ASSUMPTION; report a
//     sensitivity range (sensitivityRows), never a single value.
//
// Pure functions, no I/O. The binomial tail is summed in log space, so it is
// stable for n in the tens of thousands.

export const ALPHA = 0.05;

/**
 * P(X <= x) for X ~ Binomial(n, p). The terms follow the recurrence
 * pmf(k+1) = pmf(k) * (n-k)/(k+1) * p/(1-p), kept in log space, so the sum is
 * O(x) and stable for n in the hundreds of thousands.
 */
export function binomCdf(x: number, n: number, p: number): number {
  if (x < 0) return 0;
  if (x >= n) return 1;
  if (p <= 0) return 1;
  if (p >= 1) return 0;
  const logRatio = Math.log(p) - Math.log1p(-p);
  let logTerm = n * Math.log1p(-p); // k = 0
  let sum = Math.exp(logTerm);
  for (let k = 0; k < x; k++) {
    logTerm += Math.log((n - k) / (k + 1)) + logRatio;
    sum += Math.exp(logTerm);
  }
  return Math.min(1, sum);
}

function checkCounts(x: number, n: number): void {
  if (!Number.isInteger(x) || !Number.isInteger(n) || n <= 0 || x < 0 || x > n) {
    throw new RangeError(`invalid counts x=${x} n=${n}`);
  }
}

function checkAlpha(alpha: number): void {
  if (!(alpha > 0 && alpha < 0.5)) throw new RangeError(`invalid alpha ${alpha}`);
}

/**
 * One-sided exact upper confidence bound for a proportion: the largest p
 * for which observing x or fewer events still has probability >= alpha.
 * x = 0 has the closed form 1 - alpha^(1/n).
 */
export function upperBound(x: number, n: number, alpha = ALPHA): number {
  checkCounts(x, n);
  checkAlpha(alpha);
  if (x === n) return 1;
  if (x === 0) return 1 - Math.pow(alpha, 1 / n);
  let lo = x / n;
  let hi = 1;
  for (let i = 0; i < 100; i++) {
    const mid = (lo + hi) / 2;
    // P(X <= x | mid) falls as mid rises; the bound is where it equals alpha.
    if (binomCdf(x, n, mid) > alpha) lo = mid;
    else hi = mid;
  }
  return (lo + hi) / 2;
}

/**
 * One-sided exact lower confidence bound: the smallest p for which observing
 * x or more events still has probability >= alpha. x = 0 gives 0.
 */
export function lowerBound(x: number, n: number, alpha = ALPHA): number {
  checkCounts(x, n);
  checkAlpha(alpha);
  if (x === 0) return 0;
  if (x === n) return Math.pow(alpha, 1 / n);
  let lo = 0;
  let hi = x / n;
  for (let i = 0; i < 100; i++) {
    const mid = (lo + hi) / 2;
    // P(X >= x | mid) = 1 - cdf(x-1) rises with mid.
    if (1 - binomCdf(x - 1, n, mid) < alpha) lo = mid;
    else hi = mid;
  }
  return (lo + hi) / 2;
}

/** Smallest n at which zero events prove an upper bound <= limit. */
export function samplesForZeroFailures(limit: number, alpha = ALPHA): number {
  checkAlpha(alpha);
  if (!(limit > 0 && limit < 1)) throw new RangeError(`invalid limit ${limit}`);
  let n = Math.max(1, Math.floor(Math.log(alpha) / Math.log1p(-limit)) - 2);
  while (upperBound(0, n, alpha) > limit) n++;
  return n;
}

/** Largest number of failures that still proves upper bound <= limit at n. */
export function maxFailuresForUpperLimit(n: number, limit: number, alpha = ALPHA): number {
  let x = -1;
  while (x + 1 <= n && upperBound(x + 1, n, alpha) <= limit) x++;
  return x;
}

/** Smallest number of hits at n that proves lower bound >= floor. -1 if none. */
export function minHitsForLowerFloor(n: number, floor: number, alpha = ALPHA): number {
  for (let x = 0; x <= n; x++) if (lowerBound(x, n, alpha) >= floor) return x;
  return -1;
}

/** Design effect for clusters of mean size m with intra-cluster correlation rho. */
export function designEffect(meanClusterSize: number, rho: number): number {
  if (!(meanClusterSize >= 1) || !(rho >= 0 && rho <= 1)) throw new RangeError('invalid design effect inputs');
  return 1 + (meanClusterSize - 1) * rho;
}

export interface DependenceAdjusted {
  readonly nEff: number;
  readonly xEff: number;
  readonly deff: number;
}

/**
 * Effective counts under clustering. Conservative: nEff is rounded DOWN;
 * for an upper-bound claim (events are bad) xEff is rounded UP, for a
 * lower-bound claim (events are good) xEff is rounded DOWN.
 */
export function adjustForClusters(
  x: number,
  n: number,
  deff: number,
  direction: 'upper' | 'lower',
): DependenceAdjusted {
  checkCounts(x, n);
  if (!(deff >= 1)) throw new RangeError(`invalid deff ${deff}`);
  const nEff = Math.max(1, Math.floor(n / deff));
  const raw = (x / n) * nEff;
  const xEff = Math.min(nEff, direction === 'upper' ? Math.ceil(raw) : Math.floor(raw));
  return { nEff, xEff, deff };
}

/**
 * APPROXIMATE upper bound under clustering: the exact formula on n / DEFF.
 * Not an exact Clopper–Pearson interval.
 */
export function approxUpperBoundDesignEffect(x: number, n: number, deff: number, alpha = ALPHA): number {
  const a = adjustForClusters(x, n, deff, 'upper');
  return upperBound(a.xEff, a.nEff, alpha);
}

/**
 * APPROXIMATE lower bound under clustering: the exact formula on n / DEFF.
 * Not an exact Clopper–Pearson interval.
 */
export function approxLowerBoundDesignEffect(x: number, n: number, deff: number, alpha = ALPHA): number {
  const a = adjustForClusters(x, n, deff, 'lower');
  return lowerBound(a.xEff, a.nEff, alpha);
}

/**
 * Campaign-level exact lower bound: `covered` of `campaigns` campaigns were
 * covered (a campaign counts once, however many items it has). Exact
 * Clopper–Pearson ONLY IF campaigns are independent of one another.
 */
export function campaignLowerBound(covered: number, campaigns: number, alpha = ALPHA): number {
  return lowerBound(covered, campaigns, alpha);
}

/** Hits needed at n for the APPROXIMATE design-effect lower bound to reach `floor`. -1 if none. */
export function hitsNeededUnderDesignEffect(n: number, floor: number, deff: number, alpha = ALPHA): number {
  for (let x = 0; x <= n; x++) if (approxLowerBoundDesignEffect(x, n, deff, alpha) >= floor) return x;
  return -1;
}

export interface SensitivityRow {
  readonly meanCampaignSize: number;
  readonly rho: number;
  readonly deff: number;
  readonly effectiveN: number;
  /// Per floor, the hits needed (APPROXIMATE, design-effect adjusted).
  readonly hitsNeeded: readonly number[];
}

/** A sensitivity table over assumed campaign sizes and correlations. */
export function sensitivityRows(
  n: number,
  floors: readonly number[],
  meanCampaignSizes: readonly number[],
  rhos: readonly number[],
  alpha = ALPHA,
): SensitivityRow[] {
  const rows: SensitivityRow[] = [];
  for (const m of meanCampaignSizes) {
    for (const rho of rhos) {
      const deff = designEffect(m, rho);
      rows.push({
        meanCampaignSize: m,
        rho,
        deff,
        effectiveN: Math.max(1, Math.floor(n / deff)),
        hitsNeeded: floors.map((floor) => hitsNeededUnderDesignEffect(n, floor, deff, alpha)),
      });
    }
  }
  return rows;
}
