// Synthetic fixtures for Feature 005 tests. SYNTHETIC DATA ONLY: no real feed
// is read, and every source here is registered as `synthetic`, which the
// licence gate refuses for any real use.
//
// Hostnames use reserved names (example.com, RFC 2606) wherever the test does
// not depend on a real namespace. Where it does — the protected `gov.il` zone —
// the labels are obviously synthetic ("synthetic-…").

import { MemoryAlertSink } from '../../../src/intel/alerts.ts';
import { importHmacKey, type Keyring } from '../../../src/intel/crypto/keyring.ts';
import { checkHostname, type IntelCheckResponse, type LookupSource } from '../../../src/intel/lookup/check.ts';
import type { LicenceEntry } from '../../../src/intel/register/licence_register.ts';
import type { WatchlistEntry } from '../../../src/intel/review/high_impact.ts';
import type { SourceDescriptor } from '../../../src/intel/sources/types.ts';
import { migrate } from '../../../src/intel/store/schema.ts';
import { PROVISIONAL_DELISTING_CONFIRMATION, type CorroborationSnapshot } from '../../../src/intel/sync/delisting.ts';
import { runSync, type FetchedFeed, type SyncOutcome } from '../../../src/intel/sync/run.ts';
import { SqliteD1 } from './sqlite_d1.ts';

export const SYNTHETIC_DESCRIPTOR: SourceDescriptor = Object.freeze({
  id: 'synthetic-feed',
  displayName: 'Synthetic feed',
  matchType: 'domain_and_subdomains',
  format: 'domain_list',
  defaultCategory: 'phishing (synthetic)',
  listingDescription: 'This host appears on the synthetic test feed.',
  fetchUrl: null,
  staleAfterMs: 30 * 60 * 1000,
  lookupTimeoutMs: 1000,
  rollbackHorizonGenerations: 3,
  limits: Object.freeze({ maxBytes: 1_000_000, maxEntries: 10_000, maxLineLength: 300, chunkRows: 4, gcRowsPerRun: 1000 }),
  gates: Object.freeze({
    maxRemovalRatio: 0.3,
    maxAdditionRatio: 0.5,
    maxParseErrorRatio: 0.1,
    minEntries: 1,
    maxNewHoldsPerGeneration: 5,
    // The provisional policy, with test-clock spacing (tests step in minutes).
    delisting: Object.freeze({
      ...PROVISIONAL_DELISTING_CONFIRMATION,
      minObservationIntervalMs: 60_000,
      // Raised from the provisional 10% so the small synthetic lists can
      // exercise the automatic path; the 60% case still needs an operator.
      maxAutoConfirmRemovalRatio: 0.5,
      // Higher still: the synthetic mass additions are most of a ten-entry list.
      maxAutoConfirmAdditionRatio: 0.9,
    }),
    // Loose, so the small synthetic lists are not tripped by the window; the
    // window tests set their own.
    cumulative: { windowMs: 24 * 60 * 60_000, maxRemovalRatio: 0.9, maxAdditionRatio: 0.9 },
  }),
});

export const SYNTHETIC_LICENCE: LicenceEntry = Object.freeze({
  sourceId: 'synthetic-feed',
  termsUrl: 'about:synthetic',
  verifiedOn: '2026-11-25',
  g4: 'none',
  g6Evaluation: 'none',
  productionApproved: false,
  reviewDueOn: null,
  synthetic: true,
});

export const T0 = Date.parse('2026-11-25T08:00:00Z');
export const MINUTE = 60_000;
export const HOUR = 60 * MINUTE;

export async function keyringOf(...versions: number[]): Promise<Keyring> {
  const entries = await Promise.all(
    versions.map((v) => importHmacKey(v, new Uint8Array(32).fill(v))),
  );
  return { entries };
}

export function feed(lines: readonly string[], publishedAt?: string): FetchedFeed {
  const header = publishedAt === undefined ? [] : [`# published-at: ${publishedAt}`];
  const bytes = new TextEncoder().encode([...header, ...lines].join('\n'));
  return { status: 200, bytes, declaredLength: bytes.byteLength };
}

/// A synthetic JSON listing for corroboration (plan §4.7.2): `active` entries
/// carry no DeleteDate; `deleted` entries carry the given DeleteDate. Anything
/// not named is ABSENT from the JSON.
export function jsonOf(
  active: readonly string[],
  options: {
    readonly publishedAt: number | null;
    readonly fetchedAt: number;
    readonly deleted?: ReadonlyMap<string, number>;
    readonly tag?: string;
    /// The InsertDate every record carries (default: a day before T0).
    readonly insertedAt?: number;
  },
): CorroborationSnapshot {
  const records = new Map<string, { insertedAt: number | null; deletedAt: number | null }>();
  const insertedAt = options.insertedAt ?? T0 - 24 * HOUR;
  for (const value of active) records.set(value, { insertedAt, deletedAt: null });
  for (const [value, at] of options.deleted ?? []) records.set(value, { insertedAt, deletedAt: at });
  return {
    fetchedAt: options.fetchedAt,
    publishedAt: options.publishedAt,
    contentSha256: options.tag ?? `synthetic-json-${options.publishedAt}-${records.size}`,
    records,
  };
}

/// `n` synthetic hostnames, `prefix-0.example.com` … `prefix-(n-1).example.com`.
export function hosts(prefix: string, n: number): string[] {
  return Array.from({ length: n }, (_, i) => `${prefix}-${i}.example.com`);
}

export class Harness {
  readonly db = new SqliteD1();
  readonly alerts = new MemoryAlertSink();
  now = T0;
  descriptor: SourceDescriptor = SYNTHETIC_DESCRIPTOR;
  licence: LicenceEntry = SYNTHETIC_LICENCE;
  watchlist: readonly WatchlistEntry[] = [];
  leaseTtlMs = 5 * MINUTE;
  /// The JSON a corroboration request receives (null: unavailable).
  corroboration: CorroborationSnapshot | null | (() => Promise<CorroborationSnapshot | null>) = null;
  corroborationRequests = 0;

  keyring: Keyring;

  private constructor(keyring: Keyring) {
    this.keyring = keyring;
  }

  static async create(): Promise<Harness> {
    const harness = new Harness(await keyringOf(1));
    await migrate(harness.db, 1);
    return harness;
  }

  sync(fetched: FetchedFeed | (() => Promise<FetchedFeed>), token?: string): Promise<SyncOutcome> {
    return runSync({
      db: this.db,
      descriptor: this.descriptor,
      licence: this.licence,
      use: 'synthetic_test',
      fetchFeed: typeof fetched === 'function' ? fetched : async () => fetched,
      keyring: this.keyring,
      now: () => this.now,
      leaseTtlMs: this.leaseTtlMs,
      alerts: this.alerts,
      watchlist: this.watchlist,
      corroboration: async () => {
        this.corroborationRequests += 1;
        return typeof this.corroboration === 'function' ? this.corroboration() : this.corroboration;
      },
      ...(token === undefined ? {} : { newToken: () => token }),
    });
  }

  source(overrides: Partial<LookupSource> = {}): LookupSource {
    return { descriptor: this.descriptor, db: this.db, licence: this.licence, enabled: true, ...overrides };
  }

  async check(hostname: unknown, sources?: readonly LookupSource[]) {
    return checkHostname(hostname, sources ?? [this.source()], this.keyring, {
      requestId: '00000000-0000-4000-8000-000000000000',
      nowMs: this.now,
      use: 'synthetic_test',
    });
  }

  /// A checked response, or a thrown error if the outcome was anything else.
  async checked(hostname: string): Promise<Extract<IntelCheckResponse, { outcome: 'checked' }>> {
    const result = await this.check(hostname);
    if (result.status !== 200 || result.body.outcome !== 'checked') {
      throw new Error(`expected a checked response for ${hostname}`);
    }
    return result.body;
  }

  activeGen(): number | null {
    return this.db.peek<{ active_gen: number | null }>('SELECT active_gen FROM control')[0]?.active_gen ?? null;
  }
}
