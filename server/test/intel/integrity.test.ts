// T538: the nine integrity scenarios the owner required (plan §4.3), on the
// node:sqlite D1 adapter. Interleaving is real: every statement yields to the
// event loop, and hooks pause, crash or interleave jobs at statement
// boundaries. The same properties are re-checked on local D1 in workerd
// (test-workers/intel.spec.ts) and must be re-verified in staging (T551).

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { acquireLease } from '../../src/intel/sync/lease.ts';
import { collectGarbage } from '../../src/intel/sync/gc.ts';
import {
  activateGeneration,
  allocateGeneration,
  validateStaged,
} from '../../src/intel/sync/generation.ts';
import { revertGeneration } from '../../src/intel/sync/revert.ts';
import { rollbackTo } from '../../src/intel/sync/rollback.ts';
import { feed, Harness, hosts, jsonOf, MINUTE } from './support/fixtures.ts';
import { KilledError } from './support/sqlite_d1.ts';

async function answers(h: Harness, hostnames: readonly string[]) {
  const out: Record<string, string[]> = {};
  for (const host of hostnames) {
    out[host] = (await h.checked(host)).matches.map((m) => `${m.matchType}:${m.listedValue}`);
  }
  return out;
}

const unrevertedResidues = (h: Harness) =>
  h.db.peek(
    `SELECT gen_id FROM generations
      WHERE gen_id > COALESCE((SELECT active_gen FROM control), 0) AND status <> 'reverted'`,
  ).length;

describe('1. concurrent sync jobs', () => {
  it('two jobs started together produce exactly one generation, with no interleaved rows', async () => {
    const h = await Harness.create();
    const [a, b] = await Promise.all([
      h.sync(feed(hosts('a', 6)), 'token-a'),
      h.sync(feed(hosts('b', 6)), 'token-b'),
    ]);
    const kinds = [a.kind, b.kind].sort();
    assert.deepEqual(kinds, ['activated', 'skipped_concurrent']);
    const gens = h.db.peek<{ added_gen: number }>('SELECT DISTINCT added_gen FROM indicators');
    assert.equal(gens.length, 1);
    const values = h.db.peek<{ display_value: string }>('SELECT display_value FROM indicators');
    const prefixes = new Set(values.map((v) => v.display_value.split('-')[0]));
    assert.equal(prefixes.size, 1, 'rows from both jobs were mixed');
  });

  it('a job whose lease is taken over mid-staging writes nothing further and loses', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('base', 20)));
    h.leaseTtlMs = MINUTE;

    let stagingBatches = 0;
    let stolen = false;
    let thiefOutcome: Awaited<ReturnType<Harness['sync']>> | undefined;
    h.db.beforeExecute = async (sqls) => {
      if (stolen || !sqls.some((s) => s.includes('INSERT INTO indicators'))) return;
      stagingBatches += 1;
      if (stagingBatches === 2) {
        stolen = true;
        h.now += 2 * MINUTE; // the victim's lease expires
        thiefOutcome = await h.sync(feed([...hosts('base', 20), 'thief.example.com']), 'thief');
      }
    };
    const victim = await h.sync(feed([...hosts('base', 20), ...hosts('victim', 8)]), 'victim');
    h.db.beforeExecute = null;

    assert.equal(thiefOutcome?.kind, 'activated');
    assert.equal(victim.kind, 'lease_lost');
    const now = await answers(h, ['thief.example.com', 'victim-0.example.com', 'victim-7.example.com']);
    assert.equal(now['thief.example.com']?.length, 1);
    assert.equal(now['victim-0.example.com']?.length, 0);
    assert.equal(now['victim-7.example.com']?.length, 0);
    assert.equal(unrevertedResidues(h), 0);
    const victimRows = h.db.peek("SELECT 1 FROM indicators WHERE display_value LIKE 'victim-%'");
    assert.equal(victimRows.length, 0, 'the victim wrote after losing its lease');
  });
});

describe('2. interrupted and partially completed updates', () => {
  it('a crash at EVERY statement boundary leaves readers unchanged, and the next run recovers', async () => {
    const before = hosts('keep', 12);
    const after = [...hosts('keep', 11), ...hosts('add', 4)];
    const probe = ['keep-11.example.com', 'keep-0.example.com', 'add-0.example.com', 'add-3.example.com'];

    // Count the statements of an uninterrupted run.
    const counter = await Harness.create();
    await counter.sync(feed(before));
    let total = 0;
    counter.db.beforeExecute = () => {
      total += 1;
    };
    await counter.sync(feed(after));
    assert.ok(total > 10, `expected a multi-statement run, saw ${total}`);

    for (let killAt = 1; killAt <= total; killAt += 1) {
      const h = await Harness.create();
      await h.sync(feed(before));
      const baseline = await answers(h, probe);
      let seen = 0;
      h.db.beforeExecute = () => {
        seen += 1;
        if (seen === killAt) h.db.kill();
      };
      // Death at the very last statement (the lease release) is swallowed by
      // design — a dead job cannot release — so the run may also resolve.
      const outcome = await h.sync(feed(after)).catch((error: unknown) => {
        assert.ok(error instanceof KilledError, `kill at ${killAt}: ${String(error)}`);
        return null;
      });
      if (outcome !== null) assert.equal(outcome.kind, 'activated', `kill at ${killAt}`);
      h.db.beforeExecute = null;
      h.db.revive();

      // Activation is one batch: killed before it, nothing changed; killed
      // after it, the new generation is entirely active. Never a mixture.
      const observed = await answers(h, probe);
      const fullyNew = observed['add-0.example.com']?.length === 1;
      if (!fullyNew) assert.deepEqual(observed, baseline, `readers changed after kill at ${killAt}`);
      else assert.equal(observed['keep-11.example.com']?.length, 0);

      h.now += 10 * MINUTE; // the dead job's lease expires
      const resumed = await h.sync(feed(after));
      assert.ok(['activated', 'heartbeat'].includes(resumed.kind), `resume after ${killAt}: ${resumed.kind}`);
      assert.equal(unrevertedResidues(h), 0);
      const final = await answers(h, probe);
      assert.equal(final['add-3.example.com']?.length, 1);
      assert.equal(final['keep-11.example.com']?.length, 0);
    }
  });
});

describe('3. idempotent retries', () => {
  it('re-fetching identical content creates no new generation', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    await h.sync(feed(hosts('p', 5)));
    await h.sync(feed(hosts('p', 5)));
    assert.equal(h.db.peek('SELECT 1 FROM generations').length, 1);
  });

  it('retrying activation after a lost response succeeds without side effects', async () => {
    const h = await Harness.create();
    const lease = await acquireLease(h.db, 'retry', h.now, MINUTE);
    assert.ok(lease);
    const alloc = await allocateGeneration(
      h.db,
      lease,
      {
        kind: 'full', completeness: 'complete', incompleteReason: null, keyVersion: 1,
        contentSha256: 'x', sourcePublishedAt: null, fetchedAt: h.now,
        entryCount: 0, addedCount: 0, removedCount: 0, heldCount: 0,
      },
      h.now,
    );
    assert.ok(alloc);
    assert.ok(await validateStaged(h.db, lease, alloc.genId, { added: 0, removed: 0, held: 0, materialised: 0, withdrawn: 0 }));
    const options = { confirmsContent: true, keyVersion: 1, fetchedAt: h.now };
    assert.equal(await activateGeneration(h.db, lease, alloc, options, h.now), true);
    assert.equal(await activateGeneration(h.db, lease, alloc, options, h.now), true, 'retry');
    assert.equal(h.db.peek("SELECT 1 FROM generations WHERE status = 'active'").length, 1);
  });

  it('reverting the same generation twice gives the same state', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    h.leaseTtlMs = MINUTE;
    let killed = false;
    h.db.beforeExecute = (sqls) => {
      if (!killed && sqls.some((s) => s.includes('INSERT INTO indicators'))) {
        killed = true;
        h.db.kill();
      }
    };
    await assert.rejects(h.sync(feed([...hosts('p', 10), ...hosts('q', 3)])));
    h.db.beforeExecute = null;
    h.db.revive();
    h.now += 5 * MINUTE;
    const lease = await acquireLease(h.db, 'reverter', h.now, MINUTE);
    assert.ok(lease);
    const residue = h.db.peek<{ gen_id: number }>("SELECT gen_id FROM generations WHERE status = 'staging'")[0];
    assert.ok(residue);
    await revertGeneration(h.db, lease, residue.gen_id, h.now);
    const once = h.db.peek('SELECT * FROM indicators ORDER BY key_hmac, added_gen');
    await revertGeneration(h.db, lease, residue.gen_id, h.now);
    assert.deepEqual(h.db.peek('SELECT * FROM indicators ORDER BY key_hmac, added_gen'), once);
  });
});

describe('4. generation identifiers are never reused (I7, A2)', () => {
  it('after the highest generation row is deleted, the next id is still greater', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    await h.sync(feed(hosts('p', 6)));
    const highest = h.db.peek<{ m: number }>('SELECT MAX(gen_id) AS m FROM generations')[0]?.m ?? 0;
    h.db.raw.prepare('DELETE FROM generations WHERE gen_id = ?').run(highest);
    h.db.raw.prepare('UPDATE control SET active_gen = ?').run(highest - 1);
    h.now += MINUTE;
    const next = await h.sync(feed(hosts('p', 7)));
    assert.equal(next.kind, 'activated');
    if (next.kind === 'activated') assert.ok(next.generation > highest);
  });
});

describe('5. rollback followed by another sync', () => {
  it('readers are correct immediately, residues are reverted, and rolled-back content is refused', async () => {
    const h = await Harness.create();
    const base = hosts('base', 20);
    const g1 = await h.sync(feed(base));
    const contentB = feed([...base, 'bad-b.example.com']);
    const contentC = feed([...base, 'bad-b.example.com', 'bad-c.example.com']);
    await h.sync(contentB);
    await h.sync(contentC);
    assert.equal(g1.kind, 'activated');
    if (g1.kind !== 'activated') return;

    const lease = await acquireLease(h.db, 'operator', h.now, MINUTE);
    assert.ok(lease);
    const result = await rollbackTo(h.db, lease, g1.generation, h.now);
    assert.deepEqual(result, { ok: true, reverted: 2 });
    h.db.raw.prepare('UPDATE control SET lease_token = NULL').run();

    const rolled = await answers(h, ['bad-b.example.com', 'bad-c.example.com', 'base-0.example.com']);
    assert.equal(rolled['bad-b.example.com']?.length, 0);
    assert.equal(rolled['bad-c.example.com']?.length, 0);
    assert.equal(rolled['base-0.example.com']?.length, 1);

    h.now += MINUTE;
    const next = await h.sync(feed([...base, 'fresh-d.example.com']));
    assert.equal(next.kind, 'activated');
    const after = await answers(h, ['bad-b.example.com', 'bad-c.example.com', 'fresh-d.example.com']);
    assert.deepEqual(after['bad-b.example.com'], []);
    assert.deepEqual(after['bad-c.example.com'], []);
    assert.equal(after['fresh-d.example.com']?.length, 1);

    h.now += MINUTE;
    assert.equal((await h.sync(contentC)).kind, 'rejected_content');
    assert.equal(unrevertedResidues(h), 0);
  });

  it('refuses a target that is not an ancestor', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    const lease = await acquireLease(h.db, 'operator', h.now, MINUTE);
    assert.ok(lease);
    assert.deepEqual(await rollbackTo(h.db, lease, 999, h.now), { ok: false, reason: 'not_an_ancestor' });
  });
});

describe('6. readers querying during activation', () => {
  it('every answer is entirely the old or entirely the new generation, and says which', async () => {
    const h = await Harness.create();
    const base = hosts('base', 20);
    const g1 = await h.sync(feed(base));
    assert.equal(g1.kind, 'activated');
    if (g1.kind !== 'activated') return;

    const observations: { generation: number | undefined; newMatch: number; goneMatch: number }[] = [];
    let reading = false;
    h.db.beforeExecute = async () => {
      if (reading) return;
      reading = true;
      const body = await h.checked('new-0.example.com');
      const gone = await h.checked('base-19.example.com');
      observations.push({
        generation: body.sources[0]?.generation,
        newMatch: body.matches.length,
        goneMatch: gone.sources[0]?.generation === body.sources[0]?.generation ? gone.matches.length : -1,
      });
      reading = false;
    };
    const g2 = await h.sync(feed([...hosts('base', 19), 'new-0.example.com']));
    h.db.beforeExecute = null;
    assert.equal(g2.kind, 'activated');
    if (g2.kind !== 'activated') return;

    assert.ok(observations.length > 5);
    for (const o of observations) {
      if (o.generation === g1.generation) assert.equal(o.newMatch, 0);
      else {
        assert.equal(o.generation, g2.generation);
        assert.equal(o.newMatch, 1);
      }
      if (o.goneMatch !== -1) assert.equal(o.goneMatch, o.generation === g1.generation ? 1 : 0);
    }
    assert.ok(observations.some((o) => o.generation === g1.generation));
    assert.ok(observations.some((o) => o.generation === g2.generation));
  });
});

describe('7. expiry and legitimate mass delisting', () => {
  it('a mass delisting is withheld, then K consistent syncs confirm it, apply it and clear the flag', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    const shrunk = feed(hosts('p', 5));
    const first = await h.sync(shrunk);
    assert.equal(first.kind === 'activated' && first.incompleteReason, 'mass_delisting_unconfirmed');
    assert.equal((await h.checked('p-7.example.com')).matches.length, 1, 'the trusted list stays in force until confirmed');
    // Persistence over K different feeds, then JSON corroboration (plan §4.7.2).
    h.corroboration = () => Promise.resolve(jsonOf(hosts('p', 5), { publishedAt: h.now - MINUTE, fetchedAt: h.now }));
    let confirmed = await h.sync(shrunk);
    for (let i = 0; i < 3; i += 1) {
      h.now += MINUTE;
      confirmed = await h.sync(feed([...hosts('p', 5), `churn-${i}.example.com`]));
    }
    assert.equal(confirmed.kind, 'activated');
    assert.equal((await h.checked('p-7.example.com')).matches.length, 0, 'applied once confirmed');
    const body = await h.checked('p-1.example.com');
    assert.equal(body.sources[0]?.state, 'checked');
  });
});

describe('8. bounded retention', () => {
  it('rows stay bounded across many syncs, and targets beyond the horizon are refused', async () => {
    const h = await Harness.create();
    let current = hosts('w0', 10);
    const firstGen = await h.sync(feed(current));
    for (let week = 1; week <= 12; week += 1) {
      // A day apart: rotating 20% hourly would (rightly) trip the rolling-window limit.
      h.now += 25 * 60 * MINUTE;
      // Rotate two of ten entries each time (20%: under both gates).
      current = [...current.slice(2), ...hosts(`w${week}`, 2)];
      const outcome = await h.sync(feed(current));
      assert.equal(outcome.kind === 'activated' && outcome.generationKind, 'full', `week ${week}`);
      const lease = await acquireLease(h.db, `gc-${week}`, h.now, MINUTE);
      assert.ok(lease);
      await collectGarbage(h.db, lease, h.descriptor.rollbackHorizonGenerations, h.descriptor.limits.gcRowsPerRun);
      h.db.raw.prepare('UPDATE control SET lease_token = NULL').run();
    }
    const rows = h.db.peek<{ n: number }>('SELECT COUNT(*) AS n FROM indicators')[0]?.n ?? 0;
    // Visible (10) plus the rows removed within the horizon of 3 generations.
    assert.equal(rows, 10 + 3 * 2, `indicator rows: ${rows}`);

    assert.equal(firstGen.kind, 'activated');
    if (firstGen.kind !== 'activated') return;
    const lease = await acquireLease(h.db, 'operator', h.now, MINUTE);
    assert.ok(lease);
    assert.deepEqual(await rollbackTo(h.db, lease, firstGen.generation, h.now), { ok: false, reason: 'not_retained' });
  });
});
