// Local-first staging evaluation runner (Feature 005: T552, T553, local T555).
//
// WHAT IT MEASURES — INGESTION, NOT DETECTION
// -------------------------------------------
// Feed shape (entries, bytes, duplicates, rejects, timestamps), and the cost
// and correctness of ingesting it: time, CPU, memory, database size, D1 rows
// read and written, activation, lookups (exact host, subdomains, parent and
// sibling isolation, attribution), expiry and staleness, quarantine and human
// review, key rotation with lookups throughout, GC, and fail-closed behaviour
// under faults. Looking a source's own entries up against itself proves
// INGESTION CORRECTNESS ONLY. It says nothing about Israeli phishing recall
// or precision, which only the independent corpus (T522) and the sealed
// holdout (G8) can establish. The report states this.
//
// LOCAL ONLY. Two backends (stores.ts): node:sqlite with ESTIMATED D1 writes,
// or LOCAL D1 (miniflare in workerd) with D1's own MEASURED counters. Neither
// is hosted D1. The free-plan analysis is a projection from local numbers,
// never a hosted verification.
//
// INITIAL VERSUS LONGITUDINAL. One download gives initial measurements only.
// The "incremental sync" phase applies a SIMULATED churn (synthetic example.*
// replacements) to measure cost; it is not a churn measurement. Real change
// between downloads is reported only from --next-feed, labelled with the
// actual interval between the two downloads.
//
// SAFETY
//   - Synthetic mode uses reserved example.* names only. The quarantine probes
//     are synthetic names under gov.il, labelled as such, and never resolved.
//   - Real-feed mode reads a file the gated downloader saved, and runs through
//     the licence gate (`evaluation_sync`).
//   - No network access at all; no listed domain is ever contacted or resolved.
//   - Indicator values are never printed. The report holds counts and
//     timings, and is written to the isolated evaluation directory.
//
// Usage (from server/):
//   node --experimental-strip-types staging/eval/run_eval.ts --synthetic 10000 [--backend local-d1]
//   node --experimental-strip-types staging/eval/run_eval.ts --feed <file> [--next-feed <file>] [--backend local-d1]

import { existsSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { basename, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import { MemoryAlertSink } from '../../src/intel/alerts.ts';
import { PROVISIONAL_CUMULATIVE_LIMITS, PROVISIONAL_DELISTING_CONFIRMATION } from '../../src/intel/sync/delisting.ts';
import { importHmacKey, indicatorKey, type Keyring } from '../../src/intel/crypto/keyring.ts';
import { checkHostname, type IntelCheckResult, type LookupSource } from '../../src/intel/lookup/check.ts';
import {
  licenceEntryFor,
  type LicenceEntry,
  type SourceUse,
} from '../../src/intel/register/licence_register.ts';
import { decideHold } from '../../src/intel/review/decisions.ts';
import { escalateOverdueHolds, REVIEW_DEADLINE_MS } from '../../src/intel/review/deadline.ts';
import { parseDomainList } from '../../src/intel/sources/domain_list.ts';
import type { SourceDescriptor } from '../../src/intel/sources/types.ts';
import { validateHostname } from '../../src/intel/hostname/validate.ts';
import { migrate } from '../../src/intel/store/schema.ts';
import { collectGarbage } from '../../src/intel/sync/gc.ts';
import { acquireLease, releaseLease, renewLease } from '../../src/intel/sync/lease.ts';
import { beginRotation, finishRotation, runRekey } from '../../src/intel/sync/rekey.ts';
import { runSync, type FetchedFeed, type SyncOutcome } from '../../src/intel/sync/run.ts';
import { enclosingWorkTree, evalDir } from './storage.ts';
import { openLocalD1Store, openNodeSqliteStore, type Basis, type EvalStore } from './stores.ts';
import { enterRestrictedEnvironment } from './isolation.ts';

// ---------------------------------------------------------------------------
// Plan figures (Cloudflare docs, read 2026-11-25; staging-approval-packet §9.1).
export const FREE_PLAN = Object.freeze({
  cpuMsPerInvocation: 10,
  rowsWrittenPerDay: 100_000,
  rowsReadPerDay: 5_000_000,
  maxDatabaseBytes: 500 * 1024 * 1024,
});
/// Workers Paid: INCLUDED amounts only. Overage prices were not recorded, so
/// any projection beyond them is reported as "exceeds included", not priced.
export const PAID_PLAN = Object.freeze({
  monthlyMinimumUsd: 5,
  requestsPerMonth: 10_000_000,
  cpuMsPerMonth: 30_000_000,
  d1RowsReadPerMonth: 25_000_000_000,
  d1RowsWrittenPerMonth: 50_000_000,
  d1StorageBytes: 5 * 1024 ** 3,
});

export const SYNTHETIC_LICENCE: LicenceEntry = Object.freeze({
  sourceId: 'synthetic-eval',
  termsUrl: 'about:synthetic',
  verifiedOn: '2026-11-25',
  g4: 'none',
  g6Evaluation: 'none',
  productionApproved: false,
  reviewDueOn: null,
  synthetic: true,
});

/// Synthetic quarantine probes: names under a protected zone, never resolved.
export const QUARANTINE_PROBES = Object.freeze({
  rejected: 'pg-eval-probe-reject.gov.il',
  released: 'pg-eval-probe-release.gov.il',
  undecided: 'pg-eval-probe-undecided.gov.il',
});

/// Evaluation descriptor. Gates are the synthetic defaults until T553 sets
/// them from measurement; limits are deliberately generous so the
/// measurement, not the limit, decides.
export function evalDescriptor(id: string, fetchUrl: string | null): SourceDescriptor {
  return {
    id,
    displayName: id === 'synthetic-eval' ? 'Synthetic evaluation feed' : 'CERT Polska Warning List (evaluation)',
    matchType: 'domain_and_subdomains',
    format: 'domain_list',
    // CERT Polska publishes NO category, so none is invented (owner instruction,
    // 2026-11-25): the real source's category is null.
    defaultCategory: id === 'synthetic-eval' ? 'phishing (synthetic)' : null,
    listingDescription: id === 'synthetic-eval' ? 'This host appears on the synthetic test feed.' : 'This domain appears on the CERT Polska Warning List.',
    fetchUrl,
    staleAfterMs: 30 * 60 * 1000,
    lookupTimeoutMs: 10_000,
    rollbackHorizonGenerations: 3,
    limits: { maxBytes: 64 * 1024 * 1024, maxEntries: 2_000_000, maxLineLength: 300, chunkRows: 500, gcRowsPerRun: 1_000_000 },
    gates: {
      maxRemovalRatio: 0.3,
      maxAdditionRatio: 0.5,
      maxParseErrorRatio: 0.1,
      minEntries: 1,
      maxNewHoldsPerGeneration: 50,
      // PROVISIONAL (owner, round 10); the run's own clock steps 30 minutes.
      delisting: PROVISIONAL_DELISTING_CONFIRMATION,
      cumulative: PROVISIONAL_CUMULATIVE_LIMITS,
    },
  };
}

// ---------------------------------------------------------------------------
// Synthetic feeds: reserved names only (RFC 2606), mixed depth.

export function syntheticHosts(n: number, prefix = 'p'): string[] {
  const zones = ['example.com', 'example.net', 'example.org'];
  return Array.from({ length: n }, (_, i) => {
    const zone = zones[i % zones.length] as string;
    return i % 4 === 0 ? `w${i % 10}.${prefix}${i}.${zone}` : `${prefix}${i}.${zone}`;
  });
}

export function feedOf(lines: readonly string[]): Uint8Array {
  return new TextEncoder().encode(`${lines.join('\n')}\n`);
}

// ---------------------------------------------------------------------------
// Feed inspection: shape only, no values printed.

export interface FeedShape {
  readonly bytes: number;
  readonly lines: number;
  readonly blankLines: number;
  readonly commentLines: number;
  readonly entryLines: number;
  readonly distinctEntries: number;
  readonly duplicateLines: number;
  readonly maxLineLength: number;
  readonly withTab: number;
  readonly hasPublishedAtHeader: boolean;
  readonly validUtf8: boolean;
  readonly outcomes: Record<string, number>;
  readonly labelDepth: Record<string, number>;
  readonly json?: JsonShape;
}

export interface JsonShape {
  readonly topLevel: string;
  readonly records: number;
  readonly fieldTypes: Record<string, string[]>;
  readonly timestampFields: Record<string, { min: string; max: string; count: number }>;
}

export function inspectFeed(bytes: Uint8Array): FeedShape {
  let text = '';
  let validUtf8 = true;
  try {
    text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  } catch {
    validUtf8 = false;
    text = new TextDecoder('utf-8').decode(bytes);
  }
  const json = inspectJson(text);
  const counts = { lines: 0, blank: 0, comment: 0, entry: 0, tab: 0, maxLen: 0 };
  const seen = new Set<string>();
  let duplicates = 0;
  const outcomes: Record<string, number> = {};
  const depth: Record<string, number> = {};
  let publishedAt = false;
  for (const raw of text.split('\n')) {
    const line = raw.endsWith('\r') ? raw.slice(0, -1) : raw;
    counts.lines += 1;
    counts.maxLen = Math.max(counts.maxLen, line.length);
    if (line.trim() === '') {
      counts.blank += 1;
      continue;
    }
    if (line.startsWith('#')) {
      counts.comment += 1;
      if (/^#\s*published-at:/i.test(line)) publishedAt = true;
      continue;
    }
    if (json !== undefined) continue;
    counts.entry += 1;
    if (line.includes('\t')) counts.tab += 1;
    const value = line.split('\t')[0] as string;
    if (seen.has(value)) duplicates += 1;
    else seen.add(value);
    const v = validateHostname(value);
    const key = v.outcome === 'unsupported' ? `unsupported:${v.reason}` : v.outcome;
    outcomes[key] = (outcomes[key] ?? 0) + 1;
    if (v.outcome === 'accepted') {
      const extra = value.split('.').length - v.registrableDomain.split('.').length;
      const bucket = extra >= 3 ? '3+' : String(extra);
      depth[bucket] = (depth[bucket] ?? 0) + 1;
    }
  }
  return {
    bytes: bytes.byteLength,
    lines: counts.lines,
    blankLines: counts.blank,
    commentLines: counts.comment,
    entryLines: counts.entry,
    distinctEntries: seen.size,
    duplicateLines: duplicates,
    maxLineLength: counts.maxLen,
    withTab: counts.tab,
    hasPublishedAtHeader: publishedAt,
    validUtf8,
    outcomes,
    labelDepth: depth,
    ...(json === undefined ? {} : { json }),
  };
}

function inspectJson(text: string): JsonShape | undefined {
  const trimmed = text.trimStart();
  if (!trimmed.startsWith('[') && !trimmed.startsWith('{')) return undefined;
  let parsed: unknown;
  try {
    parsed = JSON.parse(text);
  } catch {
    return undefined;
  }
  const records = Array.isArray(parsed)
    ? parsed
    : Object.values(parsed as Record<string, unknown>).find((v) => Array.isArray(v)) ?? [];
  const fieldTypes: Record<string, Set<string>> = {};
  const stamps: Record<string, { min: number; max: number; count: number }> = {};
  for (const record of records as unknown[]) {
    if (record === null || typeof record !== 'object') continue;
    for (const [key, value] of Object.entries(record)) {
      (fieldTypes[key] ??= new Set()).add(value === null ? 'null' : typeof value);
      const at = typeof value === 'string' && /^\d{4}-\d{2}-\d{2}/.test(value) ? Date.parse(value) : Number.NaN;
      if (Number.isFinite(at)) {
        const s = (stamps[key] ??= { min: at, max: at, count: 0 });
        s.min = Math.min(s.min, at);
        s.max = Math.max(s.max, at);
        s.count += 1;
      }
    }
  }
  return {
    topLevel: Array.isArray(parsed) ? 'array' : 'object',
    records: (records as unknown[]).length,
    fieldTypes: Object.fromEntries(Object.entries(fieldTypes).map(([k, v]) => [k, [...v].sort()])),
    timestampFields: Object.fromEntries(
      Object.entries(stamps).map(([k, s]) => [
        k,
        { min: new Date(s.min).toISOString(), max: new Date(s.max).toISOString(), count: s.count },
      ]),
    ),
  };
}

// ---------------------------------------------------------------------------
// Measurement helpers.

export interface PhaseMetrics {
  readonly phase: string;
  readonly outcome?: string;
  readonly wallMs: number;
  readonly cpuMs: number;
  readonly rssMb: number;
  readonly heapUsedMb: number;
  readonly dbBytes: number;
  readonly statements: number;
  readonly batches: number;
  readonly rowsRead: number;
  readonly rowsWritten: number;
  readonly d1SqlMs: number;
  readonly rowsWrittenByTable?: Record<string, number>;
}

async function measure<T>(store: EvalStore, phase: string, body: () => Promise<T>, outcomeOf?: (t: T) => string) {
  store.take();
  const cpu0 = process.cpuUsage();
  const t0 = performance.now();
  const result = await body();
  const wallMs = performance.now() - t0;
  const cpu = process.cpuUsage(cpu0);
  const counters = store.take();
  const mem = process.memoryUsage();
  const metrics: PhaseMetrics = {
    phase,
    ...(outcomeOf === undefined ? {} : { outcome: outcomeOf(result) }),
    wallMs: round(wallMs),
    cpuMs: round((cpu.user + cpu.system) / 1000),
    rssMb: round(mem.rss / 1048576),
    heapUsedMb: round(mem.heapUsed / 1048576),
    dbBytes: await store.sizeBytes(),
    statements: counters.statements,
    batches: counters.batches,
    rowsRead: counters.rowsRead,
    rowsWritten: counters.rowsWritten,
    d1SqlMs: round(counters.d1SqlMs),
    ...(counters.rowsWrittenByTable === undefined ? {} : { rowsWrittenByTable: counters.rowsWrittenByTable }),
  };
  return { result, metrics };
}

const round = (x: number) => Math.round(x * 100) / 100;
const describeSync = (o: SyncOutcome) =>
  o.kind === 'activated'
    ? `activated gen ${o.generation} (${o.generationKind}${o.incompleteReason ? `, ${o.incompleteReason}` : ''}; +${o.added} -${o.removed} held ${o.held} withheld ${o.withheld} withheldRemovals ${o.withheldRemovals})`
    : o.kind === 'failed'
      ? `failed: ${o.code}`
      : o.kind === 'refused'
        ? `refused: ${o.reason}`
        : o.kind;

/// The source's result in a lookup response, described without the hostname.
function describeLookup(r: IntelCheckResult, value?: string): string {
  if (r.status !== 200) return `http ${r.status}`;
  if (r.body.outcome !== 'checked') return `unsupported: ${r.body.unsupportedReason}`;
  const s = r.body.sources[0];
  const state = s === undefined ? 'no source' : s.state === 'unavailable' ? `unavailable: ${s.unavailableReason}` : s.state;
  const conditions = s?.conditions?.map((c) => c.code).join('+');
  const matched = value === undefined ? r.body.matches.length > 0 : r.body.matches.some((m) => m.listedValue === value);
  return `${state}${conditions ? ` [${conditions}]` : ''}; ${matched ? 'MATCH' : 'no match'}`;
}

// ---------------------------------------------------------------------------
// The evaluation.

export interface EvalOptions {
  readonly mode: 'synthetic' | 'real';
  readonly feedBytes: Uint8Array;
  readonly nextFeedBytes?: Uint8Array;
  /// Real elapsed time between the two downloads, for labelling only.
  readonly nextFeedIntervalMs?: number;
  readonly churn: number;
  readonly lookupSample: number;
  readonly dbPath: string;
  readonly backend?: 'node-sqlite' | 'local-d1';
}

export interface EvalReport {
  readonly kind: 'feed-ingestion-evaluation';
  readonly scope: string;
  readonly mode: 'synthetic' | 'real';
  readonly generatedAt: string;
  readonly runtime: string;
  readonly basis: Basis;
  readonly feed: FeedShape;
  readonly matchingSemantics?: Record<string, number>;
  readonly nextFeed?: FeedShape & {
    readonly addedVsFirst: number;
    readonly removedVsFirst: number;
    readonly intervalMinutes: number | null;
    readonly note: string;
  };
  readonly componentCostsPerEntry: { readonly parseAndValidateUs: number; readonly hmacUs: number; readonly sha256MsForFeed: number };
  readonly phases: PhaseMetrics[];
  readonly ingestionCorrectness: Record<string, number>;
  readonly expiryAndState: Record<string, string>;
  readonly quarantine: Record<string, string>;
  readonly rotation: Record<string, string>;
  readonly faults: Record<string, string>;
  readonly alertsByKind: Record<string, number>;
  readonly freePlanProjection: Record<string, unknown>;
  readonly paidPlanProjection: Record<string, unknown>;
}

async function openStore(options: EvalOptions): Promise<EvalStore> {
  if (options.backend === 'local-d1') {
    const dir = `${options.dbPath}.d1`;
    if (existsSync(dir)) rmSync(dir, { recursive: true, force: true });
    return openLocalD1Store(dir);
  }
  for (const suffix of ['', '-wal', '-shm']) if (existsSync(options.dbPath + suffix)) rmSync(options.dbPath + suffix);
  return openNodeSqliteStore(options.dbPath);
}

/// Every suffix of `host` from itself down to (and including) `registrable`.
function ancestorsOrSelf(host: string, registrable: string): string[] {
  const out: string[] = [];
  let h = host;
  for (;;) {
    out.push(h);
    if (h === registrable || !h.includes('.')) return out;
    h = h.slice(h.indexOf('.') + 1);
  }
}

export async function evaluate(options: EvalOptions): Promise<EvalReport> {
  const real = options.mode === 'real';
  const descriptor = evalDescriptor(real ? 'cert-pl-warning-list' : 'synthetic-eval', real ? 'https://hole.cert.pl/domains/v2/domains.txt' : null);
  const licence = real ? licenceEntryFor('cert-pl-warning-list') : SYNTHETIC_LICENCE;
  const use: SourceUse = real ? 'evaluation_sync' : 'synthetic_test';

  const store = await openStore(options);
  const db = store.db;
  await migrate(db, 1);
  const key1 = await importHmacKey(1, crypto.getRandomValues(new Uint8Array(32)));
  const key2 = await importHmacKey(2, crypto.getRandomValues(new Uint8Array(32)));
  let keyring: Keyring = { entries: [key1] };
  let now = Date.parse('2026-11-25T12:00:00Z');
  const STEP = 31 * 60 * 1000;
  const alerts = new MemoryAlertSink();
  const phases: PhaseMetrics[] = [];

  const sync = (bytes: Uint8Array, declaredLength: number | null = bytes.byteLength, status = 200, ring: Keyring = keyring) =>
    runSync({
      db, descriptor, licence, use, keyring: ring, alerts, now: () => now, leaseTtlMs: 60 * 60 * 1000,
      fetchFeed: async (): Promise<FetchedFeed> => ({ status, bytes, declaredLength }),
    });
  /// Each recorded sync happens one interval after the previous one, and the
  /// lookups after it see a fresh source.
  const record = async (phase: string, bytes: Uint8Array, declared?: number | null) => {
    now += STEP;
    const { result, metrics } = await measure(store, phase, () => sync(bytes, declared === undefined ? bytes.byteLength : declared), describeSync);
    phases.push(metrics);
    return result;
  };
  const source = (): LookupSource => ({ descriptor, db, licence, enabled: true });
  const check = (hostname: string, ring: Keyring = keyring) =>
    checkHostname(hostname, [source()], ring, { requestId: '00000000-0000-4000-8000-000000000000', nowMs: now, use });
  const activeGen = async () => (await store.one<{ g: number | null }>('SELECT active_gen AS g FROM control'))?.g ?? null;

  // Component costs, outside any database.
  const parseCpu0 = process.cpuUsage();
  const parsed = parseDomainList(options.feedBytes, {
    matchType: descriptor.matchType,
    defaultCategory: descriptor.defaultCategory,
    maxLineLength: descriptor.limits.maxLineLength,
    maxEntries: descriptor.limits.maxEntries,
  });
  const parseCpu = process.cpuUsage(parseCpu0);
  const entries = parsed.ok ? parsed.entries.map((e) => e.value) : [];
  const listed = new Set(entries);
  const hmacSample = entries.slice(0, Math.min(entries.length, 5000));
  const hmac0 = process.cpuUsage();
  for (const value of hmacSample) await indicatorKey(key1, 'domain_and_subdomains', value);
  const hmacCpu = process.cpuUsage(hmac0);
  const sha0 = performance.now();
  await crypto.subtle.digest('SHA-256', options.feedBytes);
  const shaMs = performance.now() - sha0;
  const entryLines = parsed.ok ? parsed.entryLines : 1;
  const componentCostsPerEntry = {
    parseAndValidateUs: round((parseCpu.user + parseCpu.system) / Math.max(1, entryLines)),
    hmacUs: round((hmacCpu.user + hmacCpu.system) / Math.max(1, hmacSample.length)),
    sha256MsForFeed: round(shaMs),
  };

  // Matching semantics of the list itself (counts only).
  let matchingSemantics: Record<string, number> | undefined;
  if (entries.length > 0) {
    let underListedAncestor = 0;
    let registrableItself = 0;
    let idn = 0;
    for (const value of entries) {
      const v = validateHostname(value);
      if (v.outcome !== 'accepted') continue;
      if (value === v.registrableDomain) registrableItself += 1;
      if (value.split('.').some((l) => l.startsWith('xn--'))) idn += 1;
      if (ancestorsOrSelf(value, v.registrableDomain).slice(1).some((a) => listed.has(a))) underListedAncestor += 1;
    }
    matchingSemantics = {
      entries: entries.length,
      entriesThatAreARegistrableDomain: registrableItself,
      entriesThatAreSubdomains: entries.length - registrableItself,
      entriesAlreadyCoveredByAListedAncestor: underListedAncestor,
      idnEntries: idn,
    };
  }

  // 1. Initial ingestion.
  const first = await record('initial ingestion', options.feedBytes);
  const refusedEarly = first.kind === 'refused';

  // 2. Unchanged content: heartbeat.
  if (!refusedEarly) await record('unchanged re-sync (heartbeat)', options.feedBytes);

  // 3. Lookups: exact host, subdomain, parent and sibling isolation,
  //    attribution, and per-lookup cost.
  const correctness: Record<string, number> = {};
  const bump = (k: string) => (correctness[k] = (correctness[k] ?? 0) + 1);
  const step = Math.max(1, Math.floor(entries.length / Math.max(1, options.lookupSample)));
  const sample = entries.filter((_, i) => i % step === 0).slice(0, options.lookupSample);
  if (!refusedEarly && entries.length > 0) {
    const gen = await activeGen();
    const { metrics } = await measure(store, `lookups (${sample.length} × 4 cases)`, async () => {
      for (const value of sample) {
        const own = await check(value);
        if (own.status === 200 && own.body.outcome === 'checked') {
          if (own.body.sources[0]?.state === 'checked') bump('sourceStateChecked');
          const m = own.body.matches.find((x) => x.listedValue === value);
          if (m === undefined) bump('listedEntryMISSING');
          else {
            bump('listedEntryMatchesItself');
            const s = own.body.sources[0];
            const attributed =
              m.kind === 'threat_intelligence_match' &&
              m.sourceId === descriptor.id &&
              m.sourceCategory === descriptor.defaultCategory &&
              m.displayDescription === descriptor.listingDescription &&
              m.matchType === 'domain_and_subdomains' &&
              m.generation === gen &&
              m.sourceListedAt === null &&
              typeof m.firstObservedAt === 'string' &&
              s?.sourceId === descriptor.id &&
              s?.displayName === descriptor.displayName;
            bump(attributed ? 'attributionCorrect' : 'attributionWRONG');
          }
        } else bump('listedEntryMISSING');

        const sub = await check(`pg-eval-sub.${value}`);
        if (sub.status === 200 && sub.body.outcome === 'checked' && sub.body.matches.some((m) => m.listedValue === value)) bump('subdomainOfEntryMatches');
        else if (sub.status === 400) bump('subdomainTooLongOrInvalid');
        else bump('subdomainOfEntryMISSING');

        const parent = value.slice(value.indexOf('.') + 1);
        const parentCheck = await check(parent);
        if (parentCheck.status === 200 && parentCheck.body.outcome === 'checked') {
          if (parentCheck.body.matches.some((m) => m.listedValue === value)) bump('parentPROMOTED_violation');
          else bump('parentNotAccusedByChildEntry');
          if (listed.has(parent)) bump('parentListedInOwnRight');
        } else bump('parentNotCheckable');

        const sibling = `pg-eval-sib.${parent}`;
        const sib = await check(sibling);
        if (sib.status === 200 && sib.body.outcome === 'checked') {
          const covered = ancestorsOrSelf(sibling, sib.body.registrableDomain).some((a) => listed.has(a));
          if (sib.body.matches.some((m) => m.listedValue === value)) bump('siblingACCUSED_violation');
          else if (sib.body.matches.length > 0 && covered) bump('siblingMatchesOnlyAListedAncestor');
          else if (sib.body.matches.length > 0) bump('siblingUNEXPECTED_MATCH');
          else bump('siblingNotAccused');
        } else bump('siblingNotCheckable');
      }
    });
    phases.push(metrics);
    correctness.lookupsTimed = sample.length * 4;
    correctness.meanWallMsPerLookup = round(metrics.wallMs / Math.max(1, sample.length * 4));
    correctness.meanCpuMsPerLookup = round(metrics.cpuMs / Math.max(1, sample.length * 4));
    correctness.meanRowsReadPerLookup = round(metrics.rowsRead / Math.max(1, sample.length * 4));
    correctness.rowsWrittenByLookups = metrics.rowsWritten;
  }

  // 4. Expiry, failed syncs and staleness.
  const expiry: Record<string, string> = {};
  const probeValue = sample[0];
  if (!refusedEarly && probeValue !== undefined) {
    const gen = await activeGen();
    now += STEP;
    expiry.http503 = describeSync(await sync(options.feedBytes, options.feedBytes.byteLength, 503)) + ((await activeGen()) === gen ? '; active untouched' : '; ACTIVE CHANGED');
    expiry.fetchThrows = describeSync(
      await runSync({
        db, descriptor, licence, use, keyring, alerts, now: () => now, leaseTtlMs: 60 * 60 * 1000,
        fetchFeed: async () => {
          throw new Error('connection reset');
        },
      }),
    ) + ((await activeGen()) === gen ? '; active untouched' : '; ACTIVE CHANGED');
    expiry.lookupAfterFailedSyncsPastStaleThreshold = describeLookup(await check(probeValue), probeValue);
    now += STEP;
    expiry.recoverySync = describeSync(await sync(options.feedBytes));
    expiry.lookupAfterRecovery = describeLookup(await check(probeValue), probeValue);
  }

  // 5. Incremental synchronisation: SIMULATED churn, for cost.
  let currentLines = entries;
  if (!refusedEarly && entries.length > 0) {
    const k = Math.max(1, Math.round(entries.length * options.churn));
    const removed = entries.slice(0, k);
    currentLines = [...entries.slice(k), ...syntheticHosts(k, 'pg-eval-new')];
    const churned = await record(`incremental sync (SIMULATED −${k} / +${k}, ${round(options.churn * 100)}% churn)`, feedOf(currentLines));
    if (churned.kind === 'activated') {
      let stillMatching = 0;
      for (const value of removed.slice(0, 200)) {
        const r = await check(value);
        if (r.status === 200 && r.body.outcome === 'checked' && r.body.matches.some((m) => m.listedValue === value)) stillMatching += 1;
      }
      correctness.removedEntriesStillMatching = stillMatching;
      expiry.removedEntriesStopMatching = stillMatching === 0 ? 'yes (sampled up to 200)' : `NO: ${stillMatching} still match`;
    }
  }

  // 6. A real successive download, if given: the only real change measured.
  let nextFeed: EvalReport['nextFeed'];
  if (!refusedEarly && options.nextFeedBytes !== undefined) {
    const shape = inspectFeed(options.nextFeedBytes);
    const nextParsed = parseDomainList(options.nextFeedBytes, {
      matchType: descriptor.matchType, defaultCategory: descriptor.defaultCategory,
      maxLineLength: descriptor.limits.maxLineLength, maxEntries: descriptor.limits.maxEntries,
    });
    const a = new Set(entries);
    const b = new Set(nextParsed.ok ? nextParsed.entries.map((e) => e.value) : []);
    nextFeed = {
      ...shape,
      addedVsFirst: [...b].filter((v) => !a.has(v)).length,
      removedVsFirst: [...a].filter((v) => !b.has(v)).length,
      intervalMinutes: options.nextFeedIntervalMs === undefined ? null : round(options.nextFeedIntervalMs / 60000),
      note: 'ONE interval between two real downloads. Not a daily churn rate, and not a freshness measurement.',
    };
    currentLines = [...b];
    await record('real successive download', options.nextFeedBytes);
  }

  // 7. Quarantine and human review, with labelled synthetic probes.
  const quarantine: Record<string, string> = {};
  if (!refusedEarly && currentLines.length > 0) {
    const probes = Object.values(QUARANTINE_PROBES);
    const withProbes = feedOf([...currentLines, ...probes]);
    quarantine.syncWithProbes = describeSync(await record('sync adding 3 synthetic gov.il probes', withProbes));
    quarantine.lookupHeldProbe = describeLookup(await check(QUARANTINE_PROBES.undecided), QUARANTINE_PROBES.undecided);
    quarantine.lookupSubdomainOfHeldProbe = describeLookup(await check(`x.${QUARANTINE_PROBES.undecided}`));
    const holdId = async (value: string) =>
      (await store.one<{ id: number }>(`SELECT hold_id AS id FROM held_listings WHERE display_value = '${value}'`))?.id ?? -1;
    quarantine.unauthorisedReviewer = await decideHold(db, { holdId: await holdId(QUARANTINE_PROBES.rejected), decision: 'rejected', reviewer: 'someone-else', reason: 'x', nowMs: now });
    quarantine.rejectWithoutReason = await decideHold(db, { holdId: await holdId(QUARANTINE_PROBES.rejected), decision: 'rejected', reviewer: 'project-owner', reason: '  ', nowMs: now });
    quarantine.rejectWithReason = await decideHold(db, { holdId: await holdId(QUARANTINE_PROBES.rejected), decision: 'rejected', reviewer: 'project-owner', reason: 'synthetic evaluation probe', nowMs: now });
    quarantine.release = await decideHold(db, { holdId: await holdId(QUARANTINE_PROBES.released), decision: 'released', reviewer: 'project-owner', reason: null, nowMs: now });
    quarantine.lookupReleasedBeforeNextGeneration = describeLookup(await check(QUARANTINE_PROBES.released), QUARANTINE_PROBES.released);
    // A changed feed makes the next generation, which materialises the release.
    const changed = feedOf([...currentLines, ...probes, ...syntheticHosts(1, 'pg-eval-bump')]);
    quarantine.nextGeneration = describeSync(await record('sync after review decisions', changed));
    quarantine.lookupReleasedAfterNextGeneration = describeLookup(await check(QUARANTINE_PROBES.released), QUARANTINE_PROBES.released);
    quarantine.lookupRejected = describeLookup(await check(QUARANTINE_PROBES.rejected), QUARANTINE_PROBES.rejected);
    quarantine.auditRows = String((await store.one<{ n: number }>('SELECT COUNT(*) AS n FROM hold_decisions'))?.n);
    // 72 hours later, with no sync in between: escalation never decides.
    now += REVIEW_DEADLINE_MS + 1;
    quarantine.escalatedAfter72h = String(await escalateOverdueHolds(db, descriptor.id, now, alerts));
    quarantine.lookupUndecidedAfter72hNoSync = describeLookup(await check(QUARANTINE_PROBES.undecided), QUARANTINE_PROBES.undecided);
    // The source withdraws the probes.
    const withdrawn = feedOf([...currentLines, ...syntheticHosts(1, 'pg-eval-bump')]);
    quarantine.sourceWithdrawsProbes = describeSync(await record('sync withdrawing the probes', withdrawn));
    quarantine.lookupUndecidedAfterWithdrawal = describeLookup(await check(QUARANTINE_PROBES.undecided), QUARANTINE_PROBES.undecided);
    currentLines = [...currentLines, ...syntheticHosts(1, 'pg-eval-bump')];
  }

  // 8. Key rotation (local T555): lookups throughout, F5, re-key, GC, finish.
  const rotation: Record<string, string> = {};
  const live = new Set(currentLines);
  const liveSample = sample.filter((v) => live.has(v));
  if (!refusedEarly && liveSample.length > 0) {
    const probes = liveSample.slice(0, 20);
    const allMatch = async (ring: Keyring) => {
      let ok = 0;
      for (const value of probes) {
        const r = await check(value, ring);
        if (r.status === 200 && r.body.outcome === 'checked' && r.body.matches.some((m) => m.listedValue === value)) ok += 1;
      }
      return `${ok}/${probes.length} match`;
    };
    await beginRotation(db, 2);
    keyring = { entries: [key1, key2] };
    rotation.beforeRekeyWithBothKeys = await allMatch(keyring);
    rotation.oldKeyRemovedTooEarly_F5 = describeLookup(await check(probes[0] as string, { entries: [key2] }));
    let during = 0;
    let duringTotal = 0;
    now += STEP;
    const { metrics } = await measure(store, 're-key generation (rotation)', async () => {
      const lease = await acquireLease(db, 'eval-rekey', now, 60 * 60 * 1000);
      if (lease === null) return 'no lease';
      const r = await runRekey(db, lease, keyring, 500, async () => {
        await renewLease(db, lease, now, 60 * 60 * 1000);
        if (duringTotal < 200) {
          const value = probes[duringTotal % probes.length] as string;
          duringTotal += 1;
          const c = await check(value);
          if (c.status === 200 && c.body.outcome === 'checked' && c.body.matches.some((m) => m.listedValue === value)) during += 1;
        }
      }, now);
      await releaseLease(db, lease);
      return r.ok ? `ok (${r.rekeyed} rows)` : r.reason;
    }, (s) => s);
    phases.push(metrics);
    rotation.lookupsDuringRekey = `${during}/${duringTotal} match`;
    rotation.afterRekeyWithBothKeys = await allMatch(keyring);
    rotation.newKeyRemovedAfterRekey_F5 = describeLookup(await check(probes[0] as string, { entries: [key1] }));
    now += STEP;
    const gc = await measure(store, 'garbage collection (old-key rows)', async () => {
      const lease = await acquireLease(db, 'eval-gc', now, 60 * 60 * 1000);
      if (lease === null) return 'no lease';
      const r = await collectGarbage(db, lease, 0, 10_000_000);
      const f = await finishRotation(db, lease);
      await releaseLease(db, lease);
      return `deleted ${r.deletedRows}; finishRotation ${f.ok ? 'ok' : `refused (${f.remainingOldRows} old rows)`}`;
    }, (s) => s);
    phases.push(gc.metrics);
    keyring = { entries: [key2] };
    rotation.afterFinishWithNewKeyOnly = await allMatch(keyring);
  }

  // 9. Faults: each must leave the active generation intact or flagged.
  const faults: Record<string, string> = {};
  if (!refusedEarly && currentLines.length > 0) {
    const good = feedOf(currentLines);
    let gen = await activeGen();
    const untouched = async () => ((await activeGen()) === gen ? '; active untouched' : '; ACTIVE CHANGED');
    now += STEP;
    faults.truncatedWithContentLength = describeSync(await sync(good.slice(0, Math.floor(good.byteLength / 2)), good.byteLength)) + (await untouched());
    const bad = new Uint8Array([...good.slice(0, 100), 0xff, 0xfe, ...good.slice(100)]);
    faults.invalidUtf8 = describeSync(await sync(bad)) + (await untouched());
    const garbage = currentLines.map((v, i) => (i % 5 === 0 ? `NOT A HOST ${i}` : v));
    faults.malformedEntries20pct = describeSync(await sync(feedOf(garbage))) + (await untouched());
    // Dies at the first staged indicator: after allocation, before activation.
    store.dieAt(/^\s*INSERT INTO indicators/);
    try {
      faults.killedMidSync = describeSync(await sync(feedOf([...currentLines, ...syntheticHosts(20, 'pg-eval-kill')])));
    } catch (error) {
      faults.killedMidSync = `process died: ${(error as Error).message}`;
    }
    store.revive();
    faults.killedMidSyncActiveUntouched = String((await activeGen()) === gen);
    faults.lookupWhileDeadJobHoldsLease = describeLookup(await check(currentLines[currentLines.length - 1] as string));
    await store.exec('UPDATE control SET lease_token = NULL'); // the dead job's lease expires
    now += STEP;
    faults.afterKillNextSync = describeSync(await sync(feedOf([...currentLines, ...syntheticHosts(20, 'pg-eval-kill')])));
    gen = await activeGen();
    now += STEP;
    // Truncation WITHOUT a Content-Length, cut mid-file: it must not activate as complete.
    const cut = feedOf(currentLines.slice(0, Math.floor(currentLines.length * 0.6)));
    faults.truncatedNoContentLength = describeSync(await sync(cut, null));
    // The trusted list must STAY in force: entries the cut-off file dropped keep matching,
    // and the source says it is degraded (owner instruction, 2026-11-25).
    const dropped = currentLines.slice(Math.floor(currentLines.length * 0.6));
    const probes = Array.from({ length: Math.min(50, dropped.length) }, (_, i) => dropped[Math.floor((i * dropped.length) / 50)] as string);
    let stillMatching = 0;
    let degraded = 0;
    for (const value of probes) {
      const r = await check(value);
      if (r.status === 200 && r.body.outcome === 'checked') {
        if (r.body.matches.some((m) => m.listedValue === value)) stillMatching += 1;
        if (r.body.sources[0]?.state === 'degraded') degraded += 1;
      }
    }
    faults.truncatedNoContentLengthDroppedEntriesStillMatching = `${stillMatching}/${probes.length}`;
    faults.truncatedNoContentLengthSourceDegraded = `${degraded}/${probes.length}`;
    let recoveries = 0;
    for (; recoveries < 6; recoveries += 1) {
      now += STEP;
      const o = await sync(feedOf([...currentLines, ...syntheticHosts(20, 'pg-eval-kill')]), null);
      const c = await store.one<{ c: string }>('SELECT g.completeness AS c FROM control JOIN generations g ON g.gen_id = control.active_gen');
      if (o.kind !== 'delisting_observed' && c?.c === 'complete') break;
    }
    faults.fetchesToRecoverFromTruncation = String(recoveries + 1);
  }

  // 10. Projections — LOCAL numbers, not a hosted verification.
  const initial = phases.find((p) => p.phase === 'initial ingestion');
  const heartbeat = phases.find((p) => p.phase.startsWith('unchanged'));
  const incremental = phases.find((p) => p.phase.startsWith('incremental'));
  const rekey = phases.find((p) => p.phase.startsWith('re-key'));
  const gcPhase = phases.find((p) => p.phase.startsWith('garbage'));
  const lookupPhase = phases.find((p) => p.phase.startsWith('lookups'));
  const n = parsed.ok ? parsed.entries.length : 0;
  const k = Math.max(1, Math.round(n * options.churn));
  const perEntryCpuUs = componentCostsPerEntry.parseAndValidateUs + componentCostsPerEntry.hmacUs;
  const syncsPerDayAt30Min = 48;
  const perReplacedEntryWrites = incremental === undefined || heartbeat === undefined ? null : (incremental.rowsWritten - heartbeat.rowsWritten) / k;
  const rowsReadPerLookup = lookupPhase === undefined ? null : lookupPhase.rowsRead / Math.max(1, sample.length * 4);
  const freePlanProjection = initial === undefined ? { note: 'no ingestion ran' } : {
    basis: `${store.basis.backend}: rows written ${store.basis.rowsWritten}; rows read ${store.basis.rowsRead}. Hosted D1/workerd NOT measured`,
    entries: n,
    initialIngestionRowsWritten: initial.rowsWritten,
    rowsWrittenPerEntry: round(initial.rowsWritten / Math.max(1, n)),
    initialIngestionRowsRead: initial.rowsRead,
    initialIngestionFitsFreeDailyWrites: initial.rowsWritten <= FREE_PLAN.rowsWrittenPerDay,
    daysOfFreeWriteQuotaForInitialIngestion: round(initial.rowsWritten / FREE_PLAN.rowsWrittenPerDay),
    maxEntriesForOneDayInitialIngestion: Math.floor(FREE_PLAN.rowsWrittenPerDay / Math.max(1e-9, initial.rowsWritten / Math.max(1, n))),
    heartbeatRowsWritten: heartbeat?.rowsWritten ?? null,
    heartbeatRowsRead: heartbeat?.rowsRead ?? null,
    simulatedIncrementalReplacedEntries: k,
    incrementalRowsWritten: incremental?.rowsWritten ?? null,
    incrementalRowsRead: incremental?.rowsRead ?? null,
    rowsWrittenPerReplacedEntry: perReplacedEntryWrites === null ? null : round(perReplacedEntryWrites),
    maxReplacedEntriesPerDayWithinFreeWrites:
      perReplacedEntryWrites === null || heartbeat === undefined
        ? null
        : Math.floor((FREE_PLAN.rowsWrittenPerDay - heartbeat.rowsWritten * syncsPerDayAt30Min) / Math.max(1e-9, perReplacedEntryWrites)),
    changedSyncsPerDayWithinFreeReads:
      incremental === undefined ? null : round(FREE_PLAN.rowsReadPerDay / Math.max(1, incremental.rowsRead)),
    rowsReadPerLookup: rowsReadPerLookup === null ? null : round(rowsReadPerLookup),
    rekeyRowsWritten: rekey?.rowsWritten ?? null,
    gcRowsWritten: gcPhase?.rowsWritten ?? null,
    databaseBytesAfterIngestion: initial.dbBytes,
    databaseFitsFree500Mb: initial.dbBytes <= FREE_PLAN.maxDatabaseBytes,
    nodeCpuMsInitialIngestion: initial.cpuMs,
    nodeCpuMsHeartbeat: heartbeat?.cpuMs ?? null,
    nodeCpuMsIncrementalSync: incremental?.cpuMs ?? null,
    perEntryCpuUsParseValidateHmac: round(perEntryCpuUs),
    entriesParseableIn10MsCpu: Math.floor((FREE_PLAN.cpuMsPerInvocation * 1000) / Math.max(1e-9, componentCostsPerEntry.parseAndValidateUs)),
    hostedCronChangedSyncFeasibleOnFree: (incremental?.cpuMs ?? Infinity) <= FREE_PLAN.cpuMsPerInvocation,
    hostedCronHeartbeatFeasibleOnFree: (heartbeat?.cpuMs ?? Infinity) <= FREE_PLAN.cpuMsPerInvocation,
  };
  const monthly = (perSync: number | undefined | null, perDay = syncsPerDayAt30Min) => (perSync ?? 0) * perDay * 30;
  const paidPlanProjection = initial === undefined ? { note: 'no ingestion ran' } : {
    basis: 'Workers Paid INCLUDED amounts (packet §9.1). Every sync assumed to CHANGE content, 48 a day; overage prices not recorded, so excess is flagged, not priced',
    monthlyRowsWrittenAllChangedSyncs: Math.round(monthly(incremental?.rowsWritten) + initial.rowsWritten),
    withinIncludedRowsWritten: monthly(incremental?.rowsWritten) + initial.rowsWritten <= PAID_PLAN.d1RowsWrittenPerMonth,
    monthlyRowsReadAllChangedSyncs: Math.round(monthly(incremental?.rowsRead)),
    withinIncludedRowsRead: monthly(incremental?.rowsRead) <= PAID_PLAN.d1RowsReadPerMonth,
    monthlySyncCpuMs: Math.round(monthly(incremental?.cpuMs)),
    withinIncludedCpuMs: monthly(incremental?.cpuMs) <= PAID_PLAN.cpuMsPerMonth,
    lookupsPerMonthWithinIncludedReads:
      rowsReadPerLookup === null ? null : Math.floor((PAID_PLAN.d1RowsReadPerMonth - monthly(incremental?.rowsRead)) / Math.max(1e-9, rowsReadPerLookup)),
    databaseWithinIncludedStorage: initial.dbBytes <= PAID_PLAN.d1StorageBytes,
    projectedMonthlyUsd: PAID_PLAN.monthlyMinimumUsd,
  };

  const alertsByKind: Record<string, number> = {};
  for (const a of alerts.alerts) alertsByKind[a.kind] = (alertsByKind[a.kind] ?? 0) + 1;

  await store.close();
  return {
    kind: 'feed-ingestion-evaluation',
    scope: 'INGESTION CORRECTNESS AND COST ONLY. Not detection effectiveness: a source checked against its own entries says nothing about Israeli phishing recall (T522, G8).',
    mode: options.mode,
    generatedAt: new Date().toISOString(),
    runtime: `node ${process.version}; backend ${store.basis.backend}; NOT hosted D1 or workerd`,
    basis: store.basis,
    feed: inspectFeed(options.feedBytes),
    ...(matchingSemantics === undefined ? {} : { matchingSemantics }),
    ...(nextFeed === undefined ? {} : { nextFeed }),
    componentCostsPerEntry,
    phases,
    ingestionCorrectness: correctness,
    expiryAndState: expiry,
    quarantine,
    rotation,
    faults,
    alertsByKind,
    freePlanProjection,
    paidPlanProjection,
  };
}

// ---------------------------------------------------------------------------
// CLI.

function argValue(args: string[], name: string): string | undefined {
  const i = args.indexOf(name);
  return i === -1 ? undefined : args[i + 1];
}

function readFeedFile(path: string): Uint8Array {
  const full = resolve(path);
  if (enclosingWorkTree(full) !== null) throw new Error('refusing a feed file inside a git work tree');
  return readFileSync(full);
}

/// The download time recorded by the downloader, if its metadata exists.
function downloadedAt(path: string): number | null {
  try {
    return (JSON.parse(readFileSync(`${path}.meta.json`, 'utf8')) as { at: number }).at;
  } catch {
    return statSync(path).mtimeMs;
  }
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  // Drop every inherited variable not on the allow-list before anything else runs (isolation.ts).
  enterRestrictedEnvironment();
  const args = process.argv.slice(2);
  const synthetic = argValue(args, '--synthetic');
  const feedPath = argValue(args, '--feed');
  const nextPath = argValue(args, '--next-feed');
  const churn = Number(argValue(args, '--churn') ?? '0.01');
  const lookupSample = Number(argValue(args, '--lookups') ?? '500');
  const backend = (argValue(args, '--backend') ?? 'node-sqlite') as 'node-sqlite' | 'local-d1';
  const mode = synthetic !== undefined ? 'synthetic' : 'real';
  if ((synthetic === undefined && feedPath === undefined) || !['node-sqlite', 'local-d1'].includes(backend)) {
    console.error('usage: run_eval.ts --synthetic <n> | --feed <file> [--next-feed <file>] [--churn 0.01] [--lookups 500] [--backend node-sqlite|local-d1]');
    process.exit(64);
  }
  const dir = evalDir(mode === 'synthetic' ? 'synthetic-eval' : 'cert-pl-warning-list');
  const label = `${mode === 'synthetic' ? `synthetic-${synthetic}` : `real-${basename(feedPath as string).replace(/\W+/g, '_')}`}-${backend}`;
  const interval =
    feedPath !== undefined && nextPath !== undefined
      ? (downloadedAt(resolve(nextPath)) ?? 0) - (downloadedAt(resolve(feedPath)) ?? 0)
      : undefined;
  const report = await evaluate({
    mode,
    feedBytes: mode === 'synthetic' ? feedOf(syntheticHosts(Number(synthetic))) : readFeedFile(feedPath as string),
    ...(nextPath === undefined ? {} : { nextFeedBytes: readFeedFile(nextPath) }),
    ...(interval === undefined ? {} : { nextFeedIntervalMs: interval }),
    churn,
    lookupSample,
    dbPath: join(dir, `${label}.eval.sqlite`),
    backend,
  });
  const out = join(dir, `${label}.report.json`);
  writeFileSync(out, JSON.stringify(report, null, 2));
  console.log(JSON.stringify({ report: out }, null, 2));
}
