// LOCAL-ONLY test Worker for Feature 005 intelligence lookups (owner decision
// S-E, 2026-11-25: "a separate local-only test Worker for intelligence
// lookups").
//
// - Its own config (staging/env/wrangler.toml), never the production
//   wrangler.toml, and no route there. The production router still registers
//   no intel route (test/intel/boundaries.test.ts).
// - It answers ONLY requests addressed to localhost. Anything else, which
//   includes any hosted deployment, gets a 404 with no body, so a mistaken
//   deploy would expose nothing.
// - SYNTHETIC source only. The real CERT Polska source isn't wired here; real
//   feeds are evaluated offline by staging/eval/run_eval.ts, behind the
//   licence gate.
// - No review or administration route.
// - Nothing user-derived is logged. This file contains no console call.
//
// Run (from server/): npx wrangler dev -c staging/env/wrangler.toml --env-file staging/env/staging.env --local
//   POST http://localhost:8788/local/intel/check   {"hostname":"x.example.com"}
//   POST http://localhost:8788/local/intel/sync-synthetic?n=1000
//   GET  http://localhost:8788/local/intel/status

import { importHmacKey, type Keyring } from '../src/intel/crypto/keyring.ts';
import { checkHostname, type LookupSource } from '../src/intel/lookup/check.ts';
import type { LicenceEntry } from '../src/intel/register/licence_register.ts';
import type { SourceDescriptor } from '../src/intel/sources/types.ts';
import type { SqlDatabase } from '../src/intel/store/db.ts';
import { migrate } from '../src/intel/store/schema.ts';
import { PROVISIONAL_DELISTING_CONFIRMATION } from '../src/intel/sync/delisting.ts';
import { runSync } from '../src/intel/sync/run.ts';

export interface LocalEnv {
  readonly INTEL_LOCAL_DB: SqlDatabase;
  /// 64 hex characters. A synthetic, local-only key (staging/env/wrangler.toml).
  readonly INTEL_LOCAL_HMAC_KEY_HEX: string;
}

export const LOCAL_HOSTS: ReadonlySet<string> = new Set(['localhost', '127.0.0.1', '[::1]']);

export const LOCAL_DESCRIPTOR: SourceDescriptor = Object.freeze({
  id: 'synthetic-local',
  displayName: 'Synthetic local feed',
  matchType: 'domain_and_subdomains',
  format: 'domain_list',
  defaultCategory: 'phishing (synthetic)',
  listingDescription: 'This host appears on the synthetic test feed.',
  fetchUrl: null,
  staleAfterMs: 30 * 60 * 1000,
  lookupTimeoutMs: 5000,
  rollbackHorizonGenerations: 3,
  limits: Object.freeze({ maxBytes: 8_000_000, maxEntries: 200_000, maxLineLength: 300, chunkRows: 50, gcRowsPerRun: 10_000 }),
  gates: Object.freeze({
    maxRemovalRatio: 0.3,
    maxAdditionRatio: 0.5,
    maxParseErrorRatio: 0.1,
    minEntries: 1,
    maxNewHoldsPerGeneration: 5,
    delisting: Object.freeze({ ...PROVISIONAL_DELISTING_CONFIRMATION, minObservationIntervalMs: 60_000 }),
    // Loose: the synthetic lists are tiny (the real values are provisional).
    cumulative: { windowMs: 24 * 60 * 60_000, maxRemovalRatio: 0.9, maxAdditionRatio: 0.9 },
  }),
});

const LOCAL_LICENCE: LicenceEntry = Object.freeze({
  sourceId: 'synthetic-local',
  termsUrl: 'about:synthetic',
  verifiedOn: '2026-11-25',
  g4: 'none',
  g6Evaluation: 'none',
  productionApproved: false,
  reviewDueOn: null,
  synthetic: true,
});

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

async function keyringOf(env: LocalEnv): Promise<Keyring> {
  const hex = env.INTEL_LOCAL_HMAC_KEY_HEX;
  if (!/^[0-9a-f]{64}$/.test(hex)) throw new Error('INTEL_LOCAL_HMAC_KEY_HEX must be 64 hex characters');
  const bytes = new Uint8Array(32).map((_, i) => Number.parseInt(hex.slice(i * 2, i * 2 + 2), 16));
  return { entries: [await importHmacKey(1, bytes)] };
}

/// Reserved names only (RFC 2606).
export function syntheticFeed(n: number): Uint8Array {
  const lines = Array.from({ length: n }, (_, i) => `p${i}.example.${['com', 'net', 'org'][i % 3]}`);
  return new TextEncoder().encode(lines.join('\n'));
}

async function syncSynthetic(env: LocalEnv, n: number) {
  await migrate(env.INTEL_LOCAL_DB, 1);
  const bytes = syntheticFeed(n);
  return runSync({
    db: env.INTEL_LOCAL_DB,
    descriptor: LOCAL_DESCRIPTOR,
    licence: LOCAL_LICENCE,
    use: 'synthetic_test',
    fetchFeed: async () => ({ status: 200, bytes, declaredLength: bytes.byteLength }),
    keyring: await keyringOf(env),
    now: () => Date.now(),
    leaseTtlMs: 5 * 60 * 1000,
  });
}

export default {
  async fetch(request: Request, env: LocalEnv): Promise<Response> {
    const url = new URL(request.url);
    if (!LOCAL_HOSTS.has(url.hostname)) return new Response(null, { status: 404 });

    if (url.pathname === '/local/intel/check' && request.method === 'POST') {
      let body: unknown;
      try {
        body = await request.json();
      } catch {
        return json({ error: 'bad_request' }, 400);
      }
      const hostname = (body as { hostname?: unknown } | null)?.hostname;
      await migrate(env.INTEL_LOCAL_DB, 1);
      const source: LookupSource = { descriptor: LOCAL_DESCRIPTOR, db: env.INTEL_LOCAL_DB, licence: LOCAL_LICENCE, enabled: true };
      const result = await checkHostname(hostname, [source], await keyringOf(env), {
        requestId: crypto.randomUUID(),
        nowMs: Date.now(),
        use: 'synthetic_test',
      });
      return result.status === 200 ? json(result.body) : json({ error: result.status === 400 ? 'bad_request' : 'unavailable' }, result.status);
    }

    if (url.pathname === '/local/intel/sync-synthetic' && request.method === 'POST') {
      const n = Math.min(Number(url.searchParams.get('n') ?? '1000') || 1000, LOCAL_DESCRIPTOR.limits.maxEntries);
      return json(await syncSynthetic(env, n));
    }

    if (url.pathname === '/local/intel/status' && request.method === 'GET') {
      await migrate(env.INTEL_LOCAL_DB, 1);
      const row = await env.INTEL_LOCAL_DB
        .prepare('SELECT active_gen, last_success_at, key_version FROM control WHERE singleton = 1')
        .first();
      return json({ source: LOCAL_DESCRIPTOR.id, control: row });
    }

    return new Response(null, { status: 404 });
  },

  /// Local scheduler (wrangler dev --test-scheduled; GET /__scheduled): a
  /// synthetic sync only.
  async scheduled(_event: unknown, env: LocalEnv): Promise<void> {
    await syncSynthetic(env, 1000);
  },
};
