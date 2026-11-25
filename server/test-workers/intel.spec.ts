// Feature 005 inside workerd, against REAL local D1 (miniflare).
//
// The Node suite (test/intel/) proves the logic on a node:sqlite adapter that
// models D1. This file checks the assumptions that adapter makes, on the
// actual runtime and storage engine (plan A1, A2, A11, A13, A14):
//   - the server hostname rules give the contract's answers under workerd's
//     own `URL` plus the tr46 check — A13, S30;
//   - a D1 batch is all-or-nothing — A1;
//   - AUTOINCREMENT ids are never reused — A2;
//   - a split reader batch sees one generation — A11;
//   - sync → lookup → rollback → sync behaves as in Node.
// LOCAL evidence only: staging re-verifies every assumption (T551).
// SYNTHETIC data only.

import { env } from 'cloudflare:workers';
import { beforeEach, describe, expect, it } from 'vitest';

import contract from '../../specs/005-threat-intelligence/contracts/hostname-vectors.v2.json';
import { importHmacKey, type Keyring } from '../src/intel/crypto/keyring.ts';
import { referenceDomainToAscii } from '../src/intel/hostname/idna_reference.ts';
import { validateHostname } from '../src/intel/hostname/validate.ts';
import { checkHostname, type LookupSource } from '../src/intel/lookup/check.ts';
import type { LicenceEntry } from '../src/intel/register/licence_register.ts';
import { decideHold } from '../src/intel/review/decisions.ts';
import localWorker from '../staging/local_worker.ts';
import type { SourceDescriptor } from '../src/intel/sources/types.ts';
import type { SqlDatabase } from '../src/intel/store/db.ts';
import { migrate } from '../src/intel/store/schema.ts';
import { acquireLease } from '../src/intel/sync/lease.ts';
import { rollbackTo } from '../src/intel/sync/rollback.ts';
import { PROVISIONAL_DELISTING_CONFIRMATION } from '../src/intel/sync/delisting.ts';
import { runSync, type FetchedFeed } from '../src/intel/sync/run.ts';

const db = (env as unknown as { INTEL_TEST_DB: SqlDatabase }).INTEL_TEST_DB;

const DESCRIPTOR: SourceDescriptor = {
  id: 'synthetic-feed',
  displayName: 'Synthetic feed',
  matchType: 'domain_and_subdomains',
  format: 'domain_list',
  defaultCategory: 'phishing (synthetic)',
  listingDescription: 'This host appears on the synthetic test feed.',
  fetchUrl: null,
  staleAfterMs: 30 * 60_000,
  lookupTimeoutMs: 5_000,
  rollbackHorizonGenerations: 3,
  limits: { maxBytes: 1_000_000, maxEntries: 10_000, maxLineLength: 300, chunkRows: 4, gcRowsPerRun: 1000 },
  gates: {
    maxRemovalRatio: 0.3,
    maxAdditionRatio: 0.5,
    maxParseErrorRatio: 0.1,
    minEntries: 1,
    maxNewHoldsPerGeneration: 5,
    delisting: { ...PROVISIONAL_DELISTING_CONFIRMATION, minObservationIntervalMs: 60_000 },
    // Loose: the synthetic lists are tiny (the real values are provisional).
    cumulative: { windowMs: 24 * 60 * 60_000, maxRemovalRatio: 0.9, maxAdditionRatio: 0.9 },
  },
};
const LICENCE: LicenceEntry = {
  sourceId: 'synthetic-feed', termsUrl: 'about:synthetic', verifiedOn: '2026-11-25', g4: 'none',
  g6Evaluation: 'none', productionApproved: false, reviewDueOn: null, synthetic: true,
};
const T0 = Date.parse('2026-11-25T08:00:00Z');
const TABLES = ['hold_decisions', 'hold_keys', 'held_listings', 'observations', 'indicators', 'generations', 'rejected_content', 'control'];

let keyring: Keyring;
let now = T0;

const hosts = (prefix: string, n: number) => Array.from({ length: n }, (_, i) => `${prefix}-${i}.example.com`);
function feed(lines: readonly string[]): FetchedFeed {
  const bytes = new TextEncoder().encode(lines.join('\n'));
  return { status: 200, bytes, declaredLength: bytes.byteLength };
}
const sync = (lines: readonly string[]) =>
  runSync({
    db, descriptor: DESCRIPTOR, licence: LICENCE, use: 'synthetic_test',
    fetchFeed: async () => feed(lines), keyring, now: () => now, leaseTtlMs: 5 * 60_000,
  });
const source: () => LookupSource = () => ({ descriptor: DESCRIPTOR, db, licence: LICENCE, enabled: true });
async function matches(host: string): Promise<string[]> {
  const result = await checkHostname(host, [source()], keyring, {
    requestId: '00000000-0000-4000-8000-000000000000', nowMs: now, use: 'synthetic_test',
  });
  if (result.status !== 200 || result.body.outcome !== 'checked') throw new Error('expected checked');
  return result.body.matches.map((m) => m.listedValue);
}

beforeEach(async () => {
  await db.batch(TABLES.map((t) => db.prepare(`DROP TABLE IF EXISTS ${t}`)));
  await migrate(db, 1);
  keyring = { entries: [await importHmacKey(1, new Uint8Array(32).fill(1))] };
  now = T0;
});

describe('A13: the hostname contract under workerd', () => {
  it('server rules give every recorded answer', () => {
    const vectors = [
      ...contract.clientVectors.flatMap((v) =>
        'server' in v && v.server !== undefined && 'hostname' in v.client
          ? [{ id: v.id, hostname: v.client.hostname as string, server: v.server }]
          : [],
      ),
      ...contract.serverOnlyVectors,
    ];
    expect(vectors.length).toBeGreaterThan(80);
    const mismatches: string[] = [];
    for (const vector of vectors) {
      const actual = validateHostname(vector.hostname) as { outcome: string; reason?: string; hostname?: string; registrableDomain?: string };
      const expected = vector.server as typeof actual;
      for (const field of ['outcome', 'reason', 'hostname', 'registrableDomain'] as const) {
        if (actual[field] !== expected[field]) {
          mismatches.push(`${vector.id}.${field}: workerd=${String(actual[field])} contract=${String(expected[field])}`);
        }
      }
    }
    // Recorded 2026-11-25: workerd's own URL accepts `xn--zz.com`. Since the
    // tr46 check (S30), the SERVER RULES no longer depend on that: every
    // vector gives the contract's answer here exactly as in Node.
    expect(mismatches).toEqual([]);
  });

  it("records where workerd's own URL is more permissive than the URL Standard (for T551)", () => {
    // Not a pass/fail statement about workerd: an exact record of its local
    // behaviour, so staging can compare production workerd against it. The
    // server is protected either way (previous test).
    const runtime = (h: string) => {
      try {
        return new URL(`https://${h}/`).hostname;
      } catch {
        return null;
      }
    };
    // Values the URL Standard rejects (tr46 says so) that workerd's URL
    // nonetheless returns unchanged as a canonical host.
    const lenient = contract.serverOnlyVectors
      .filter((v) => runtime(v.hostname) === v.hostname && referenceDomainToAscii(v.hostname) !== v.hostname)
      .map((v) => v.id);
    const idnaDiffs = contract.idnaReferenceVectors
      .filter((v) => runtime(v.domain) !== v.ada)
      .map((v) => `${v.id}: workerd=${runtime(v.domain)} ada=${v.ada}`);
    expect({ lenient, idnaDiffs }).toEqual(WORKERD_1_20260815_1_URL_BEHAVIOUR);
  });
});

// workerd 1.20260815.1 (local toolchain), recorded 2026-11-25. Its URL
// performs NO validation of `xn--` labels: every malformed A-label below is
// returned as a canonical host. Separately, it is STRICTER than ada 3.4.4 on
// three Bidi cases (it agrees with tr46 there). Neither changes a server
// answer, because validateHostname requires runtime URL AND tr46 to agree.
const WORKERD_1_20260815_1_URL_BEHAVIOUR = {
  lenient: [
    'invalid-punycode',
    'xn-empty',
    'xn-decodes-to-ascii',
    'xn-overflow',
    'xn-invalid-in-subdomain',
    'xn-invalid-in-tld',
    'xn-encodes-disallowed',
    'xn-encodes-uppercase',
    'xn-encodes-nfd',
    'xn-encodes-combining-first',
    'xn-encodes-zwnj-no-context',
    'xn-encodes-bidi-violation',
    'xn-encodes-private-use',
    'xn-encodes-unassigned',
    'xn-encodes-full-stop-variant',
    'xn-encodes-soft-hyphen',
    'xn-encodes-bidi-override',
    'xn-encodes-ltr-label-with-hebrew',
    'xn-encodes-rtl-label-starting-hyphen',
  ],
  idnaDiffs: [
    'invalid-a-label: workerd=xn--zz.com ada=null',
    'bidi-rtl-label-starting-digit: workerd=null ada=xn--1-0hc.co.il',
    'bidi-rtl-label-starting-hyphen: workerd=null ada=xn----0hc.co.il',
    'bidi-ltr-label-ending-rtl: workerd=null ada=xn--a-0hc.com',
  ],
};

describe('D1 assumptions', () => {
  it('A1: a batch is all-or-nothing', async () => {
    await expect(
      db.batch([
        db.prepare("INSERT INTO rejected_content (content_sha256, reason, at) VALUES ('a', 'test', 1)"),
        db.prepare("INSERT INTO rejected_content (content_sha256, reason, at) VALUES ('a', 'dup', 2)"),
      ]),
    ).rejects.toThrow();
    const rows = await db.prepare('SELECT COUNT(*) AS n FROM rejected_content').first<{ n: number }>();
    expect(rows?.n).toBe(0);
  });

  it('A2: AUTOINCREMENT never reuses a generation id', async () => {
    await sync(hosts('p', 5));
    now += 60_000;
    await sync(hosts('p', 6));
    const max = (await db.prepare('SELECT MAX(gen_id) AS m FROM generations').first<{ m: number }>())?.m ?? 0;
    await db.batch([
      db.prepare('DELETE FROM generations WHERE gen_id = ?').bind(max),
      db.prepare('UPDATE control SET active_gen = ?').bind(max - 1),
    ]);
    now += 60_000;
    const next = await sync(hosts('p', 7));
    expect(next.kind).toBe('activated');
    if (next.kind === 'activated') expect(next.generation).toBeGreaterThan(max);
  });

  it('A11: a deep hostname split across statements reads one generation', async () => {
    await sync(['l47.l48.l49.example.com']);
    const deep = `${Array.from({ length: 50 }, (_, i) => `l${i}`).join('.')}.example.com`;
    expect(await matches(deep)).toEqual(['l47.l48.l49.example.com']);
  });
});

describe('sync, lookup and rollback on D1', () => {
  it('activates, matches within scope only, rolls back, and refuses rolled-back content', async () => {
    const base = hosts('base', 20);
    const g1 = await sync(base);
    expect(g1.kind).toBe('activated');
    now += 60_000;
    await sync([...base, 'bad.example.com']);
    expect(await matches('x.bad.example.com')).toEqual(['bad.example.com']);
    expect(await matches('example.com')).toEqual([]);

    const lease = await acquireLease(db, 'operator', now, 60_000);
    expect(lease).not.toBeNull();
    if (lease === null || g1.kind !== 'activated') return;
    const rolled = await rollbackTo(db, lease, g1.generation, now);
    expect(rolled.ok).toBe(true);
    await db.prepare('UPDATE control SET lease_token = NULL').run();
    expect(await matches('bad.example.com')).toEqual([]);

    now += 60_000;
    expect((await sync([...base, 'bad.example.com'])).kind).toBe('rejected_content');
  });

  it('quarantines a protected-zone listing as pending_review, never a no-match', async () => {
    await sync(hosts('base', 20));
    now += 60_000;
    await sync([...hosts('base', 20), 'synthetic-portal.gov.il']);
    const result = await checkHostname('synthetic-portal.gov.il', [source()], keyring, {
      requestId: '00000000-0000-4000-8000-000000000000', nowMs: now, use: 'synthetic_test',
    });
    if (result.status !== 200 || result.body.outcome !== 'checked') throw new Error('expected checked');
    expect(result.body.matches).toEqual([]);
    expect(result.body.sources[0]?.conditions).toEqual([{ code: 'pending_review' }]);
  });
});

describe('the local-only test Worker on local D1 (S-E)', () => {
  const localEnv = () => ({ INTEL_LOCAL_DB: db, INTEL_LOCAL_HMAC_KEY_HEX: '01'.repeat(32) });

  it('syncs synthetic data and answers lookups on localhost only', async () => {
    const synced = await localWorker.fetch(
      new Request('http://localhost:8788/local/intel/sync-synthetic?n=300', { method: 'POST' }),
      localEnv(),
    );
    expect(((await synced.json()) as { kind: string }).kind).toBe('activated');
    const check = (host: string) =>
      localWorker.fetch(
        new Request(`http://${host}/local/intel/check`, { method: 'POST', body: JSON.stringify({ hostname: 'a.p7.example.net' }) }),
        localEnv(),
      );
    const local = (await (await check('localhost:8788')).json()) as { outcome: string; matches: { listedValue: string }[] };
    expect(local.outcome).toBe('checked');
    expect(local.matches.map((m) => m.listedValue)).toEqual(['p7.example.net']);
    for (const host of ['phishguard-intel-local.example.workers.dev', 'example.com']) {
      const response = await check(host);
      expect(response.status).toBe(404);
      expect(await response.text()).toBe('');
    }
  });

  it('local D1 reports rows_written for an indicator insert (calibrates the eval metering, locally)', async () => {
    const result = await db
      .prepare(
        `INSERT INTO indicators (key_hmac, key_version, match_type, display_value, source_category, added_gen)
         VALUES ('k', 1, 'domain_and_subdomains', 'a.example.com', 'c', 1)`,
      )
      .run();
    const meta = result.meta as unknown as { rows_written?: number };
    // The eval metering counts 6 (the row plus five indexes). Record local
    // D1's own figure; hosted D1 is measured only if a hosted step is approved.
    expect(meta.rows_written).toBe(LOCAL_D1_ROWS_WRITTEN_PER_INDICATOR_INSERT);
  });
});

// Local D1 (miniflare 5.20260815.0-alpha), recorded 2026-11-25.
const LOCAL_D1_ROWS_WRITTEN_PER_INDICATOR_INSERT = 6;

describe('security review fixes on D1 (F2, F3)', () => {
  it('F2: a decision and its audit row commit together, and the audit survives a rollback', async () => {
    await sync(hosts('base', 20));
    const g1 = (await db.prepare('SELECT active_gen AS g FROM control').first<{ g: number }>())?.g ?? 0;
    now += 60_000;
    await sync([...hosts('base', 20), 'synthetic-portal.gov.il']);
    const holdId = (await db.prepare('SELECT hold_id FROM held_listings').first<{ hold_id: number }>())?.hold_id ?? -1;
    expect(
      await decideHold(db, { holdId, decision: 'rejected', reviewer: 'project-owner', reason: 'synthetic', nowMs: now }),
    ).toBe('decided');
    const lease = await acquireLease(db, 'operator', now, 60_000);
    if (lease === null) throw new Error('lease');
    expect((await rollbackTo(db, lease, g1, now)).ok).toBe(true);
    expect((await db.prepare('SELECT COUNT(*) AS n FROM held_listings').first<{ n: number }>())?.n).toBe(0);
    const audit = await db.prepare('SELECT decision, decided_by, decision_reason FROM hold_decisions').all();
    expect(audit.results).toEqual([{ decision: 'rejected', decided_by: 'project-owner', decision_reason: 'synthetic' }]);
  });

  it('F3: an unconfirmed mass delisting stays flagged when the next fetch differs', async () => {
    await sync(hosts('p', 10));
    now += 60_000;
    await sync(hosts('p', 6));
    now += 60_000;
    await sync([...hosts('p', 6), 'new-0.example.com']);
    const result = await checkHostname('p-8.example.com', [source()], keyring, {
      requestId: '00000000-0000-4000-8000-000000000000', nowMs: now, use: 'synthetic_test',
    });
    if (result.status !== 200 || result.body.outcome !== 'checked') throw new Error('expected checked');
    expect(result.body.sources[0]?.state).toBe('degraded');
    expect(result.body.sources[0]?.conditions).toEqual([{ code: 'incomplete', reason: 'mass_delisting_unconfirmed' }]);
  });
});
