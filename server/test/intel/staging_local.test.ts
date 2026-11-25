// Local-first staging (owner decisions S-I = L and S-E = local-only,
// 2026-11-25): guards on the local test Worker, the gated downloader, the
// isolated storage and the evaluation runner. SYNTHETIC DATA ONLY; nothing
// here makes a network request.

import assert from 'node:assert/strict';
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import { ALLOWED_URLS, MIN_INTERVAL_MS, preflight } from '../../staging/eval/download_cert_pl.ts';
import { MeteringD1, rowsWritten } from '../../staging/eval/metering_d1.ts';
import { evalDescriptor, evaluate, feedOf, inspectFeed, QUARANTINE_PROBES, SYNTHETIC_LICENCE, syntheticHosts } from '../../staging/eval/run_eval.ts';
import { CONFIGURED_REVIEWER, parseCommand, runReview, type HoldRow } from '../../staging/eval/review_cli.ts';
import { MIN_SCHEDULE_INTERVAL_MS, operationalRecord } from '../../staging/eval/scheduled_sync.ts';
import { enclosingWorkTree, evalDir, StorageRefusedError } from '../../staging/eval/storage.ts';
import { openLocalD1Store, openNodeSqliteStore } from '../../staging/eval/stores.ts';
import { MemoryAlertSink } from '../../src/intel/alerts.ts';
import { importHmacKey } from '../../src/intel/crypto/keyring.ts';
import { migrate } from '../../src/intel/store/schema.ts';
import { runSync } from '../../src/intel/sync/run.ts';

const SERVER = fileURLToPath(new URL('../../', import.meta.url));
const read = (rel: string) => readFileSync(join(SERVER, rel), 'utf8');
const code = (rel: string) => read(rel).replace(/\/\/.*$/gm, '');
const scratch = () => mkdtempSync(join(tmpdir(), 'pg-eval-test-'));
const NOW = Date.parse('2026-11-25T12:00:00Z');

describe('the local-only test Worker (S-E)', () => {
  const toml = read('staging/env/wrangler.toml');

  it('has its own config: no routes, no workers.dev, no account, a placeholder D1 id', () => {
    assert.match(toml, /^name = "phishguard-intel-local"$/m);
    assert.match(toml, /^main = "\.\.\/local_worker\.ts"$/m);
    assert.match(toml, /^workers_dev = false$/m);
    assert.doesNotMatch(toml, /^\s*(routes?|route)\s*=/m);
    assert.doesNotMatch(toml, /^\s*\[\[routes\]\]/m);
    assert.doesNotMatch(toml, /account_id/);
    assert.match(toml, /database_id = "00000000-0000-0000-0000-000000000000"/);
  });

  it('binds to the IPv4 loopback only: the dev server and its inspector', () => {
    // The Worker's own host check is a second line. The boundary is the
    // socket: measured 2026-11-25, every listener was on 127.0.0.1 and a
    // connection to the machine's LAN address was refused (local-staging §1).
    const dev = toml.slice(toml.indexOf('[dev]'), toml.indexOf('[vars]'));
    assert.match(dev, /^ip = "127\.0\.0\.1"$/m);
    assert.match(dev, /^inspector_ip = "127\.0\.0\.1"$/m);
    assert.doesNotMatch(toml, /0\.0\.0\.0|"\*"|"::"|\[::\]/);
  });

  it('the production config never references it, or any intel or staging code', () => {
    const production = read('wrangler.toml');
    assert.doesNotMatch(production, /staging|intel/i);
    assert.match(production, /^main = "src\/index\.ts"$/m);
  });

  it('answers only localhost, logs nothing, fetches nothing, and has no review route', () => {
    const worker = code('staging/local_worker.ts');
    assert.match(worker, /LOCAL_HOSTS\.has\(url\.hostname\)/);
    assert.doesNotMatch(worker, /console\./);
    // The handler is named `fetch`; no outbound fetch() call may exist.
    assert.doesNotMatch(worker, /(?<!async )\bfetch\s*\(/);
    assert.doesNotMatch(worker, /\/review|\/admin|decideHold|rollbackTo/);
    assert.doesNotMatch(worker, /cert-pl|hole\.cert\.pl/);
  });
});

describe('the gated CERT Polska downloader (T552)', () => {
  it('needs BOTH the licence gate and the owner marker; the gate lapses after the review date', () => {
    const marker = 'REAL-FEED EVALUATION AUTHORISED BY OWNER ON 2026-11-25\n';
    assert.deepEqual(preflight('txt', NOW, { tasksMarkdown: 'no marker here\n', dir: scratch() }), { ok: false, reason: 'no_owner_authorisation' });
    const ok = preflight('txt', NOW, { tasksMarkdown: marker, dir: scratch() });
    assert.equal(ok.ok, true);
    assert.deepEqual(
      preflight('txt', Date.parse('2027-02-24T00:00:00Z'), { tasksMarkdown: marker, dir: scratch() }),
      { ok: false, reason: 'licence', detail: 'review_overdue' },
    );
  });

  it('enforces 30 minutes between downloads, of any format', () => {
    const dir = scratch();
    writeFileSync(join(dir, 'last-download.json'), JSON.stringify({ at: NOW - 10 * 60 * 1000 }));
    const marker = 'REAL-FEED EVALUATION AUTHORISED BY OWNER ON 2026-11-25\n';
    const r = preflight('json', NOW, { tasksMarkdown: marker, dir });
    assert.equal(r.ok === false && r.reason, 'too_soon');
  });

  it('the real tasks.md records exactly one real-feed authorisation, dated 2026-11-25 (round 7)', () => {
    const tasks = readFileSync(join(SERVER, '../specs/005-threat-intelligence/tasks.md'), 'utf8');
    const markers = tasks.match(/^REAL-FEED EVALUATION AUTHORISED BY OWNER ON \d{4}-\d{2}-\d{2}\s*$/gm) ?? [];
    assert.deepEqual(markers.map((m) => m.trim()), ['REAL-FEED EVALUATION AUTHORISED BY OWNER ON 2026-11-25']);
  });

  it('refuses an unknown format before anything else', () => {
    assert.deepEqual(preflight('rpz', NOW, { tasksMarkdown: '', dir: scratch() }), { ok: false, reason: 'unknown_format' });
  });

  it('allows only the documented v2 list URLs, follows no redirect, and waits 30 minutes', () => {
    assert.deepEqual(Object.values(ALLOWED_URLS), [
      'https://hole.cert.pl/domains/v2/domains.txt',
      'https://hole.cert.pl/domains/v2/domains.json',
      'https://hole.cert.pl/domains/v2/domains.csv',
    ]);
    const source = code('staging/eval/download_cert_pl.ts');
    assert.match(source, /redirect: 'manual'/);
    assert.equal(MIN_INTERVAL_MS, 30 * 60 * 1000);
    assert.equal((source.match(/\bfetch\s*\(/g) ?? []).length, 1, 'exactly one request site');
  });
});

describe('isolated evaluation storage', () => {
  it('refuses any directory inside a git work tree, and accepts one outside', () => {
    assert.ok(enclosingWorkTree(SERVER) !== null, 'the test runs inside the repository');
    assert.throws(() => evalDir('cert-pl-warning-list', join(SERVER, '..', 'eval-data')), StorageRefusedError);
    const outside = scratch();
    assert.ok(evalDir('synthetic-eval', outside).startsWith(outside));
  });
});

describe('the evaluation runner', () => {
  it('makes no network request and resolves no domain', () => {
    for (const rel of ['staging/eval/run_eval.ts', 'staging/eval/metering_d1.ts', 'staging/eval/storage.ts', 'staging/eval/stores.ts', 'staging/eval/review_cli.ts']) {
      assert.doesNotMatch(code(rel), /\bfetch\s*\(|node:dns|node:net|node:http|lookup\(/, rel);
    }
    // The scheduler's only network path is the gated downloader.
    assert.doesNotMatch(code('staging/eval/scheduled_sync.ts'), /\bfetch\s*\(|node:dns|node:net|node:http/);
  });

  it('local D1 is local: remote bindings off, an explicit env file (not an empty list), never inside the repository', async () => {
    const stores = code('staging/eval/stores.ts');
    assert.match(stores, /remoteBindings: false/);
    // An EMPTY envFiles list does not stop wrangler's .dev.vars lookup (found 2026-11-25).
    assert.doesNotMatch(stores, /envFiles: \[\]/);
    assert.match(stores, /envFiles: \[options\.envFile \?\? STAGING_ENV_FILE\]/);
    await assert.rejects(openLocalD1Store(join(SERVER, '.eval-d1')), /inside a git work tree/);
  });

  it('a real feed runs only through the licence gate (evaluation_sync), and is labelled as ingestion only', async () => {
    const report = await evaluate({
      mode: 'real',
      feedBytes: feedOf(syntheticHosts(50)),
      churn: 0.02,
      lookupSample: 5,
      dbPath: join(scratch(), 'real.sqlite'),
    });
    assert.match(report.phases[0]?.outcome ?? '', /^activated gen 1/);
    assert.equal(report.ingestionCorrectness.attributionCorrect, 5);
    assert.match(report.scope, /Not detection effectiveness/);
    assert.match(report.phases.find((p) => p.phase.startsWith('incremental'))?.phase ?? '', /SIMULATED/);
  });

  it('on a synthetic feed: ingests correctly, meters writes, and fails closed under every fault', async () => {
    const report = await evaluate({
      mode: 'synthetic',
      feedBytes: feedOf(syntheticHosts(600)),
      churn: 0.02,
      lookupSample: 60,
      dbPath: join(scratch(), 'synthetic.sqlite'),
    });
    const c = report.ingestionCorrectness;
    assert.equal(c.listedEntryMatchesItself, 60);
    assert.equal(c.subdomainOfEntryMatches, 60);
    assert.equal(c.listedEntryMISSING, undefined);
    assert.equal(c.subdomainOfEntryMISSING, undefined);
    assert.equal(c.parentPROMOTED_violation, undefined, 'a listed subdomain never accuses its parent');
    assert.equal(c.removedEntriesStillMatching, 0);
    assert.equal(c.attributionCorrect, 60);
    assert.equal(c.siblingACCUSED_violation, undefined, 'a listed subdomain never accuses a sibling');
    assert.equal(c.rowsWrittenByLookups, 0, 'the lookup path writes nothing');

    const e = report.expiryAndState;
    assert.equal(e.http503, 'failed: http_status; active untouched');
    assert.equal(e.fetchThrows, 'fetch_failed; active untouched');
    assert.equal(e.lookupAfterFailedSyncsPastStaleThreshold, 'degraded [stale]; MATCH', 'stale, shown with the match (D4)');
    assert.equal(e.lookupAfterRecovery, 'checked; MATCH');

    const q = report.quarantine;
    assert.match(q.syncWithProbes ?? '', /held 3/);
    assert.equal(q.lookupHeldProbe, 'degraded [pending_review]; no match', 'pending, never a plain no-match');
    assert.equal(q.unauthorisedReviewer, 'unauthorised_reviewer');
    assert.equal(q.rejectWithoutReason, 'reason_required');
    assert.equal(q.lookupReleasedAfterNextGeneration, 'checked; MATCH');
    assert.equal(q.lookupRejected, 'checked; no match');
    assert.equal(q.auditRows, '2');
    assert.equal(q.escalatedAfter72h, '1');
    assert.equal(q.lookupUndecidedAfter72hNoSync, 'degraded [stale+pending_review]; no match', 'escalation never decides');

    const r = report.rotation;
    assert.equal(r.beforeRekeyWithBothKeys, '20/20 match');
    assert.match(r.lookupsDuringRekey ?? '', /^(\d+)\/\1 match$/);
    assert.equal(r.oldKeyRemovedTooEarly_F5, 'unavailable: query_failed; no match');
    assert.equal(r.afterFinishWithNewKeyOnly, '20/20 match');

    assert.match(report.faults.truncatedWithContentLength ?? '', /failed: length_mismatch; active untouched/);
    assert.match(report.faults.invalidUtf8 ?? '', /failed: not_utf8; active untouched/);
    assert.match(report.faults.malformedEntries20pct ?? '', /failed: parse_error_rate; active untouched/);
    assert.match(report.faults.killedMidSync ?? '', /process died/);
    assert.equal(report.faults.killedMidSyncActiveUntouched, 'true');
    assert.match(report.faults.afterKillNextSync ?? '', /^activated/);
    assert.match(report.faults.truncatedNoContentLength ?? '', /mass_delisting_unconfirmed/, 'a cut-off list is never complete');
    // A cut-off list withholds EVERYTHING: the trusted list stays in force (2026-11-25).
    assert.match(report.faults.truncatedNoContentLength ?? '', /withheld, mass_delisting_unconfirmed; \+0 -0 /);
    assert.match(report.faults.truncatedNoContentLengthDroppedEntriesStillMatching ?? '', /^(\d+)\/\1$/, 'every entry the cut-off file dropped still matches');
    assert.match(report.faults.truncatedNoContentLengthSourceDegraded ?? '', /^(\d+)\/\1$/);
    assert.equal(report.faults.fetchesToRecoverFromTruncation, '1', 'the first good fetch recovers; nothing was lost');

    const p = report.freePlanProjection as Record<string, number | boolean>;
    assert.equal(p.entries, 600);
    assert.ok((p.rowsWrittenPerEntry as number) >= 7, 'index writes are counted');
    assert.equal(report.feed.distinctEntries, 600);
    assert.equal(report.feed.duplicateLines, 0);
  });

  it('inspects shape without values: duplicates, rejects and depth', () => {
    const shape = inspectFeed(feedOf(['a.example.com', 'a.example.com', 'co.il', 'NOT A HOST', 'x.y.z.example.org', '# comment']));
    assert.equal(shape.entryLines, 5);
    assert.equal(shape.duplicateLines, 1);
    assert.equal(shape.commentLines, 1);
    assert.equal(shape.outcomes.accepted, 3);
    assert.equal(shape.outcomes['unsupported:is_public_suffix'], 1);
    assert.equal(shape.outcomes.bad_request, 1);
    assert.deepEqual(shape.labelDepth, { '1': 2, '3+': 1 });
    assert.doesNotMatch(JSON.stringify(shape), /example/);
  });
});

describe('write metering follows the documented D1 index rule', () => {
  it('an indicator insert counts the row plus its five indexes; a removal two', async () => {
    const db = new MeteringD1(':memory:');
    await migrate(db, 1);
    db.takeMeter();
    await db
      .prepare(
        `INSERT INTO indicators (key_hmac, key_version, match_type, display_value, source_category, added_gen)
         VALUES ('k', 1, 'domain_and_subdomains', 'a.example.com', 'c', 1)`,
      )
      .run();
    assert.equal(rowsWritten(db.takeMeter()), 6);
    await db.prepare("UPDATE indicators SET removed_gen = 2 WHERE key_hmac = 'k'").run();
    assert.equal(rowsWritten(db.takeMeter()), 2);
    await db.prepare("INSERT OR IGNORE INTO observations (match_type, display_value, first_observed_gen, first_observed_at, present_at_bootstrap) VALUES ('d', 'a', 1, 1, 1)").run();
    assert.equal(rowsWritten(db.takeMeter()), 2);
    db.close();
  });
});

describe('the operator-only review CLI (T556, local)', () => {
  it('takes the reviewer from configuration, never from the command line', () => {
    assert.equal(CONFIGURED_REVIEWER, 'project-owner');
    assert.equal(parseCommand(['release', '1', '--reviewer', 'mallory']).kind, 'usage');
    assert.equal(parseCommand(['release', 'x']).kind, 'usage');
    assert.deepEqual(parseCommand(['reject', '3', '--reason', 'r']), { kind: 'reject', holdId: 3, reason: 'r' });
    const cli = code('staging/eval/review_cli.ts');
    assert.doesNotMatch(cli, /createServer|listen\(|addEventListener\('fetch'/);
  });

  it('lists holds defanged, requires a reason to reject, and records the audit row', async () => {
    const store = openNodeSqliteStore(join(scratch(), 'review.sqlite'));
    await migrate(store.db, 1);
    const keyring = { entries: [await importHmacKey(1, new Uint8Array(32).fill(3))] };
    const outcome = await runSync({
      db: store.db,
      descriptor: evalDescriptor('synthetic-eval', null),
      licence: SYNTHETIC_LICENCE,
      use: 'synthetic_test',
      keyring,
      now: () => NOW,
      leaseTtlMs: 60_000,
      fetchFeed: async () => ({ status: 200, bytes: feedOf([...syntheticHosts(20), QUARANTINE_PROBES.undecided]), declaredLength: null }),
    });
    assert.equal(outcome.kind === 'activated' && outcome.held, 1);
    const opts = { sourceId: 'synthetic-eval', nowMs: NOW, alerts: new MemoryAlertSink() };
    const holds = (await runReview(store.db, { kind: 'list' }, opts)) as HoldRow[];
    assert.equal(holds.length, 1);
    assert.equal(holds[0]?.value, 'pg-eval-probe-undecided[.]gov[.]il');
    assert.equal(holds[0]?.decision, 'pending');
    const id = holds[0]?.holdId as number;
    assert.deepEqual(await runReview(store.db, { kind: 'reject', holdId: id, reason: ' ' }, opts), { holdId: id, result: 'reason_required' });
    assert.deepEqual(await runReview(store.db, { kind: 'reject', holdId: id, reason: 'probe' }, opts), { holdId: id, result: 'decided' });
    assert.deepEqual(await runReview(store.db, { kind: 'release', holdId: id }, opts), { holdId: id, result: 'not_open' }, 'a decision is final');
    assert.equal((await store.one<{ n: number }>("SELECT COUNT(*) AS n FROM hold_decisions WHERE decided_by = 'project-owner'"))?.n, 1);
    await store.close();
  });
});

describe('the local scheduled sync (T558, local)', () => {
  it('never schedules faster than evaluationUseLimits, and logs operational facts only', () => {
    assert.equal(MIN_SCHEDULE_INTERVAL_MS, 30 * 60 * 1000);
    const line = operationalRecord({
      at: 'x', sourceId: 's', generation: 2, added: 1, rowsWritten: 9,
      hostname: 'leak.example.com', listedValue: 'leak.example.com', requestId: 'r', file: 'C:/x',
    });
    assert.deepEqual(Object.keys(line).sort(), ['added', 'at', 'generation', 'rowsWritten', 'sourceId']);
    const scheduler = code('staging/eval/scheduled_sync.ts');
    assert.match(scheduler, /download\('txt'\)/, 'every download goes through the gated downloader');
    assert.match(scheduler, /use: 'evaluation_sync'/);
  });

  it('the production config still has no cron', () => {
    assert.doesNotMatch(read('wrangler.toml'), /^\s*(crons\s*=|\[triggers\])/m);
  });
});
