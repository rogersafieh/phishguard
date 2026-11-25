// T537: one FR-25 check, from the submitted `hostname` field to the response
// body (contract intel-check-url.openapi.yaml). Not wired to any route before
// M4 (T570).
//
// READ-ONLY AND QUIET (plan I8, FR-25.10, AC-05-8/9): this path issues SELECT
// statements only, keeps the hostname in memory for the duration of the call,
// and never logs, caches or records it. It imports neither the sync code nor
// the alert sink (test/intel/boundaries.test.ts).
//
// NEVER A MISLEADING NEGATIVE
// ---------------------------
// - an unsupported hostname is `outcome: unsupported`, never a no-match;
// - a source that cannot be consulted is `unavailable` with its reason;
// - a consulted source that is stale, incomplete or has a pending hold is
//   `degraded` and lists EVERY applicable condition;
// - a match from a degraded source is still shown (D4).
// The response carries no risk level, score, "verified", "malicious" or "safe".

import { candidatesFor } from '../hostname/candidates.ts';
import { validateHostname } from '../hostname/validate.ts';
import { indicatorKey, type Keyring } from '../crypto/keyring.ts';
import { licenceDecision, type LicenceEntry, type SourceUse } from '../register/licence_register.ts';
import type { SourceDescriptor } from '../sources/types.ts';
import type { SqlDatabase } from '../store/db.ts';
import type { IncompleteReason, MatchType, UnavailableReason, UnsupportedReason } from '../types.ts';
import { readSnapshot } from './query.ts';

export const INTEL_POLICY_VERSION = 'intel-check-1';

export interface LookupSource {
  readonly descriptor: SourceDescriptor;
  readonly db: SqlDatabase;
  readonly licence: LicenceEntry | undefined;
  readonly enabled: boolean;
}

export type Condition =
  | { readonly code: 'stale'; readonly ageSeconds: number; readonly thresholdSeconds: number }
  | { readonly code: 'incomplete'; readonly reason: IncompleteReason }
  | { readonly code: 'pending_review' };

export interface SourceResult {
  readonly sourceId: string;
  readonly displayName: string;
  readonly state: 'checked' | 'degraded' | 'unavailable';
  readonly conditions?: readonly Condition[];
  readonly unavailableReason?: UnavailableReason;
  readonly generation?: number;
  readonly snapshotFetchedAt?: string;
  readonly sourcePublishedAt?: string | null;
}

export interface ThreatIntelligenceMatch {
  readonly kind: 'threat_intelligence_match';
  readonly sourceId: string;
  /// The source's own category, verbatim; null when the source publishes none.
  readonly sourceCategory: string | null;
  /// PhishGuard's OWN wording for the listing, never the source's.
  readonly displayDescription: string;
  readonly matchType: MatchType;
  readonly listedValue: string;
  readonly sourceListedAt: string | null;
  readonly firstObservedAt: string;
  readonly generation: number;
}

export type IntelCheckResponse =
  | {
      readonly requestId: string;
      readonly policyVersion: typeof INTEL_POLICY_VERSION;
      readonly checkedAt: string;
      readonly hostname: string;
      readonly outcome: 'checked';
      readonly registrableDomain: string;
      readonly sources: readonly SourceResult[];
      readonly matches: readonly ThreatIntelligenceMatch[];
    }
  | {
      readonly requestId: string;
      readonly policyVersion: typeof INTEL_POLICY_VERSION;
      readonly checkedAt: string;
      readonly hostname: string;
      readonly outcome: 'unsupported';
      readonly unsupportedReason: UnsupportedReason;
    };

/// 503: no source is configured at all. An empty `sources` list would be a
/// "checked" answer that consulted nothing — a vacuous negative (security
/// review F1) — so the check refuses to answer instead.
export type IntelCheckResult =
  | { readonly status: 400 }
  | { readonly status: 503 }
  | { readonly status: 200; readonly body: IntelCheckResponse };

export interface CheckOptions {
  readonly requestId: string;
  readonly nowMs: number;
  readonly use: SourceUse;
}

const iso = (ms: number) => new Date(ms).toISOString();

export async function checkHostname(
  hostnameField: unknown,
  sources: readonly LookupSource[],
  keyring: Keyring,
  options: CheckOptions,
): Promise<IntelCheckResult> {
  const validation = validateHostname(hostnameField);
  if (validation.outcome === 'bad_request') return { status: 400 };

  const base = {
    requestId: options.requestId,
    policyVersion: INTEL_POLICY_VERSION,
    checkedAt: iso(options.nowMs),
  } as const;

  if (validation.outcome === 'unsupported') {
    return {
      status: 200,
      body: {
        ...base,
        hostname: hostnameField as string,
        outcome: 'unsupported',
        unsupportedReason: validation.reason,
      },
    };
  }

  if (sources.length === 0) return { status: 503 };

  const candidates = candidatesFor(validation.hostname, validation.registrableDomain);
  const keys: string[] = [];
  for (const entry of keyring.entries) {
    for (const candidate of candidates) {
      keys.push(await indicatorKey(entry, candidate.matchType, candidate.value));
    }
  }

  const perSource = await Promise.all(sources.map((source) => checkSource(source, keys, keyring, options)));
  return {
    status: 200,
    body: {
      ...base,
      hostname: validation.hostname,
      outcome: 'checked',
      registrableDomain: validation.registrableDomain,
      sources: perSource.map((r) => r.result),
      matches: perSource.flatMap((r) => r.matches),
    },
  };
}

interface PerSource {
  readonly result: SourceResult;
  readonly matches: readonly ThreatIntelligenceMatch[];
}

const TIMED_OUT = Symbol('timeout');

async function checkSource(
  source: LookupSource,
  keys: readonly string[],
  keyring: Keyring,
  options: CheckOptions,
): Promise<PerSource> {
  const { descriptor } = source;
  const unavailable = (reason: UnavailableReason): PerSource => ({
    result: {
      sourceId: descriptor.id,
      displayName: descriptor.displayName,
      state: 'unavailable',
      unavailableReason: reason,
    },
    matches: [],
  });

  if (!source.enabled) return unavailable('disabled');
  const licence = licenceDecision(source.licence, options.use, options.nowMs);
  if (!licence.allowed) {
    return unavailable(licence.reason === 'review_overdue' ? 'licence_review_overdue' : 'disabled');
  }

  let timer: ReturnType<typeof setTimeout> | undefined;
  let snapshot;
  try {
    snapshot = await Promise.race([
      readSnapshot(source.db, keys),
      new Promise<typeof TIMED_OUT>((resolve) => {
        timer = setTimeout(() => resolve(TIMED_OUT), descriptor.lookupTimeoutMs);
      }),
    ]);
  } catch {
    return unavailable('query_failed');
  } finally {
    if (timer !== undefined) clearTimeout(timer);
  }
  if (snapshot === TIMED_OUT) return unavailable('timeout');
  if (snapshot.activeGen === null || snapshot.fetchedAt === null) return unavailable('not_yet_synchronised');
  // The keys were computed under the keyring; if it lacks the version the
  // store's visible rows are keyed with, no candidate could ever match and
  // every answer would be a silent no-match (security review F5).
  if (!keyring.entries.some((entry) => entry.version === snapshot.keyVersion)) {
    return unavailable('query_failed');
  }
  const generation = snapshot.activeGen;

  const conditions: Condition[] = [];
  const confirmedAt = snapshot.lastSuccessAt ?? snapshot.fetchedAt;
  const age = options.nowMs - confirmedAt;
  if (age > descriptor.staleAfterMs) {
    conditions.push({
      code: 'stale',
      ageSeconds: Math.floor(age / 1000),
      thresholdSeconds: Math.floor(descriptor.staleAfterMs / 1000),
    });
  }
  if (snapshot.completeness === 'incomplete') {
    conditions.push({ code: 'incomplete', reason: snapshot.incompleteReason ?? 'resource_cap' });
  }
  if (snapshot.pendingHolds > 0) conditions.push({ code: 'pending_review' });

  // An active indicator always has its observation (written in the same
  // activation transaction). If one is somehow missing, the source is
  // reported unavailable rather than a time being invented.
  if (snapshot.matches.some((m) => m.firstObservedAt === null)) return unavailable('query_failed');

  return {
    result: {
      sourceId: descriptor.id,
      displayName: descriptor.displayName,
      state: conditions.length === 0 ? 'checked' : 'degraded',
      ...(conditions.length > 0 ? { conditions } : {}),
      generation,
      snapshotFetchedAt: iso(snapshot.fetchedAt),
      sourcePublishedAt: snapshot.sourcePublishedAt === null ? null : iso(snapshot.sourcePublishedAt),
    },
    matches: snapshot.matches.map((m) => ({
      kind: 'threat_intelligence_match',
      sourceId: descriptor.id,
      sourceCategory: m.sourceCategory,
      displayDescription: descriptor.listingDescription,
      matchType: m.matchType,
      listedValue: m.listedValue,
      sourceListedAt: m.sourceListedAt === null ? null : iso(m.sourceListedAt),
      firstObservedAt: iso(m.firstObservedAt as number),
      generation,
    })),
  };
}
