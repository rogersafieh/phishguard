// T537: the read-only lookup — states, conditions, granularity, privacy.
//
// Owner requirement (2026-11-25): failed or unavailable sources never produce
// misleading negative findings, and user-derived paths, parameters, tokens and
// message contents cannot reach FR-25.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { IntelCheckResponseSchema } from '../../src/intel/lookup/response_schema.ts';
import { KEYS_PER_STATEMENT } from '../../src/intel/lookup/query.ts';
import { feed, Harness, hosts, HOUR, MINUTE, SYNTHETIC_DESCRIPTOR } from './support/fixtures.ts';
import type { SqliteD1 } from './support/sqlite_d1.ts';

const assertContract = (body: unknown) => {
  const parsed = IntelCheckResponseSchema.safeParse(body);
  assert.ok(parsed.success, parsed.success ? '' : JSON.stringify(parsed.error.issues));
};

describe('every response honours the contract (AC-05-10)', () => {
  it('never carries a risk level, score, or the words verified / malicious / safe', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    for (const host of ['p-1.example.com', 'clean.example.com', '192.0.2.1', 'co.il', 'localhost']) {
      const result = await h.check(host);
      assert.equal(result.status, 200);
      if (result.status !== 200) continue;
      assertContract(result.body);
      const text = JSON.stringify(result.body).toLowerCase();
      for (const word of ['risklevel', 'score', 'verified', 'malicious', '"safe']) {
        assert.ok(!text.includes(word), `${host}: ${word}`);
      }
    }
  });
});

describe('unsupported is never a no-match (FR-25.6)', () => {
  const cases: [string, string][] = [
    ['192.0.2.10', 'ip_literal'],
    ['a_b.example.com', 'non_ldh_label'],
    ['intranet.corp', 'no_listed_public_suffix'],
    ['github.io', 'is_public_suffix'],
  ];
  for (const [host, reason] of cases) {
    it(`${host} → outcome unsupported (${reason}), with no sources and no matches`, async () => {
      const h = await Harness.create();
      await h.sync(feed(hosts('p', 3)));
      const result = await h.check(host);
      assert.equal(result.status, 200);
      if (result.status !== 200) return;
      assert.equal(result.body.outcome, 'unsupported');
      assert.ok(!('sources' in result.body) && !('matches' in result.body));
      if (result.body.outcome === 'unsupported') assert.equal(result.body.unsupportedReason, reason);
    });
  }
});

describe('user-derived content cannot reach the store (AC-05-3, S20)', () => {
  const smuggled = [
    'example.com/reset?token=8f3a91c2',
    'example.com?otp=123456',
    'example.com#session=abc',
    'user:pass@example.com',
    'example.com:8443',
    'https://example.com/login',
    'שלום, החבילה שלך ממתינה https://example.com/pay',
    'ex%61mple.com',
    ' example.com',
  ];
  for (const value of smuggled) {
    it(`refuses ${JSON.stringify(value)} with 400 and issues ZERO database statements`, async () => {
      const h = await Harness.create();
      await h.sync(feed(hosts('p', 3)));
      const before = h.db.executed.length;
      const result = await h.check(value);
      assert.deepEqual(result, { status: 400 });
      assert.equal(h.db.executed.length, before);
    });
  }
});

describe('the lookup is read-only and quiet (I8, AC-05-8, AC-05-9)', () => {
  it('issues SELECT statements only', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    const before = h.db.executed.length;
    await h.check('a.b.p-2.example.com');
    await h.check('nothing.example.com');
    const issued = h.db.executed.slice(before);
    assert.ok(issued.length > 0);
    for (const sql of issued) assert.match(sql, /^\s*SELECT\b/i);
  });

  it('leaves no trace of a planted hostname in any table, and logs nothing', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 5)));
    const canary = 'canary-7f3e9a.private-name.example.com';
    const original = { log: console.log, warn: console.warn, error: console.error, info: console.info, debug: console.debug };
    const logged: unknown[] = [];
    for (const k of Object.keys(original) as (keyof typeof original)[]) console[k] = (...a: unknown[]) => logged.push(a);
    try {
      await h.check(canary);
    } finally {
      Object.assign(console, original);
    }
    assert.deepEqual(logged, []);
    const tables = h.db.peek<{ name: string }>("SELECT name FROM sqlite_master WHERE type = 'table'");
    for (const { name } of tables) {
      const dump = JSON.stringify(h.db.peek(`SELECT * FROM ${name}`));
      assert.ok(!dump.includes('canary-7f3e9a'), `canary found in ${name}`);
    }
    assert.ok(!h.db.executed.join('\n').includes('canary'), 'canary bound as plaintext SQL');
  });
});

describe('source states and conditions (spec §6)', () => {
  it('not yet synchronised → unavailable, never a no-match', async () => {
    const h = await Harness.create();
    const body = await h.checked('anything.example.com');
    assert.deepEqual(body.sources[0], {
      sourceId: 'synthetic-feed',
      displayName: 'Synthetic feed',
      state: 'unavailable',
      unavailableReason: 'not_yet_synchronised',
    });
    assertContract(body);
  });

  it('disabled → unavailable (disabled)', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    const result = await h.check('p-1.example.com', [h.source({ enabled: false })]);
    assert.equal(result.status === 200 && result.body.outcome === 'checked' && result.body.sources[0]?.unavailableReason, 'disabled');
  });

  it('a real source without final licence approval is never consulted', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    const result = await h.check('p-1.example.com', [
      h.source({ licence: { ...h.licence, synthetic: false, g4: 'final', productionApproved: true, reviewDueOn: '2026-11-01' } }),
    ]);
    if (result.status !== 200 || result.body.outcome !== 'checked') throw new Error('expected checked');
    // used as 'synthetic_test', a non-synthetic entry is refused outright
    assert.equal(result.body.sources[0]?.state, 'unavailable');
    assert.equal(result.body.matches.length, 0);
  });

  it('a query failure → unavailable (query_failed), other sources unaffected (S16)', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    const broken: SqliteD1 = (await Harness.create()).db;
    broken.raw.exec('DROP TABLE indicators');
    const result = await h.check('p-1.example.com', [
      h.source(),
      h.source({ db: broken, descriptor: { ...SYNTHETIC_DESCRIPTOR, id: 'second', displayName: 'Second' } }),
    ]);
    if (result.status !== 200 || result.body.outcome !== 'checked') throw new Error('expected checked');
    assert.equal(result.body.sources[0]?.state, 'checked');
    assert.equal(result.body.sources[1]?.unavailableReason, 'query_failed');
    assert.equal(result.body.matches.length, 1);
    assertContract(result.body);
  });

  it('a slow source → unavailable (timeout)', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    h.db.beforeExecute = () => new Promise((resolve) => setTimeout(resolve, 50));
    const result = await h.check('p-1.example.com', [
      h.source({ descriptor: { ...SYNTHETIC_DESCRIPTOR, lookupTimeoutMs: 5 } }),
    ]);
    h.db.beforeExecute = null;
    assert.equal(result.status === 200 && result.body.outcome === 'checked' && result.body.sources[0]?.unavailableReason, 'timeout');
  });

  it('stale, incomplete and pending_review are reported TOGETHER (scenario 9)', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('base', 10)));
    h.now += MINUTE;
    // mass addition including a protected-zone host → removals_only, incomplete
    // (the hold is withheld with the rest, so create a hold first)
    await h.sync(feed([...hosts('base', 10), 'synthetic-office.gov.il']));
    h.now += MINUTE;
    await h.sync(feed([...hosts('base', 10), 'synthetic-office.gov.il', ...hosts('flood', 9)]));
    h.now += 2 * HOUR; // and then the source stops updating
    const body = await h.checked('synthetic-office.gov.il');
    assert.equal(body.sources[0]?.state, 'degraded');
    const codes = body.sources[0]?.conditions?.map((c) => c.code).sort();
    assert.deepEqual(codes, ['incomplete', 'pending_review', 'stale']);
    const stale = body.sources[0]?.conditions?.find((c) => c.code === 'stale');
    assert.deepEqual(stale, { code: 'stale', ageSeconds: 7200, thresholdSeconds: 1800 });
    assertContract(body);
  });

  it('a match from a stale source is still shown, with its condition (D4)', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    h.now += 3 * HOUR;
    const body = await h.checked('p-2.example.com');
    assert.equal(body.matches.length, 1);
    assert.equal(body.sources[0]?.conditions?.[0]?.code, 'stale');
  });

  it('reports the source listing time and our first observation separately', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3), '2026-11-25T07:30:00Z'));
    const body = await h.checked('p-0.example.com');
    assert.equal(body.matches[0]?.sourceListedAt, null);
    assert.equal(body.matches[0]?.firstObservedAt, new Date(h.now).toISOString());
    assert.equal(body.sources[0]?.sourcePublishedAt, '2026-11-25T07:30:00.000Z');
  });
});

describe('granularity (spec §5, S7)', () => {
  it('domain_and_subdomains: the domain and below; never a parent or sibling', async () => {
    const h = await Harness.create();
    await h.sync(feed(['b.evil.example.com']));
    const hit = async (host: string) => (await h.checked(host)).matches.length;
    assert.equal(await hit('b.evil.example.com'), 1);
    assert.equal(await hit('a.b.evil.example.com'), 1);
    assert.equal(await hit('evil.example.com'), 0);
    assert.equal(await hit('c.evil.example.com'), 0);
    assert.equal(await hit('example.com'), 0);
  });

  it('exact_host: that host only', async () => {
    const h = await Harness.create();
    h.descriptor = { ...SYNTHETIC_DESCRIPTOR, matchType: 'exact_host' };
    await h.sync(feed(['b.evil.example.com', 'x.github.io']));
    const hit = async (host: string) => (await h.checked(host)).matches.length;
    assert.equal(await hit('b.evil.example.com'), 1);
    assert.equal(await hit('a.b.evil.example.com'), 0);
    assert.equal(await hit('evil.example.com'), 0);
    assert.equal(await hit('x.github.io'), 1);
    assert.equal(await hit('y.github.io'), 0);
  });

  it('a very deep hostname is checked against every ancestor in one consistent batch', async () => {
    const h = await Harness.create();
    // An ancestor near the TOP of the deep host, so it lands in a later chunk.
    await h.sync(feed(['l47.l48.l49.example.com']));
    const labels = Array.from({ length: 50 }, (_, i) => `l${i}`).join('.');
    const deep = `${labels}.example.com`;
    assert.ok(deep.length <= 253);
    const keys = 50 + 2 + 1; // exact + every ancestor down to example.com
    assert.ok(keys > KEYS_PER_STATEMENT, 'the test must exceed one statement');
    const body = await h.checked(deep);
    assert.equal(body.matches.length, 1);
    assert.equal(body.matches[0]?.listedValue, 'l47.l48.l49.example.com');
    // …and a descendant of the deep host still matches through the same ancestor.
    assert.equal((await h.checked(`x.${deep}`)).matches.length, 1);
  });
});
