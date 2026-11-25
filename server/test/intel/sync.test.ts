// T533/T534: synchronisation on synthetic feeds — bootstrap, heartbeat,
// structural gates, parse errors, replay, mass changes and confirmation.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { feed, Harness, hosts, jsonOf, MINUTE, T0 } from './support/fixtures.ts';

describe('bootstrap and steady state', () => {
  it('activates the first generation and serves a match from it', async () => {
    const h = await Harness.create();
    const outcome = await h.sync(feed(['phish-a.example.com', 'phish-b.example.com']));
    assert.equal(outcome.kind, 'activated');
    const body = await h.checked('login.phish-a.example.com');
    assert.equal(body.matches.length, 1);
    assert.equal(body.matches[0]?.listedValue, 'phish-a.example.com');
    assert.equal(body.matches[0]?.matchType, 'domain_and_subdomains');
    assert.equal(body.sources[0]?.state, 'checked');
  });

  it('marks bootstrap observations, so latency metrics can exclude them', async () => {
    const h = await Harness.create();
    const base = hosts('base', 10);
    await h.sync(feed(base));
    h.now += 10 * MINUTE;
    await h.sync(feed([...base, 'phish-late.example.com']));
    const rows = h.db.peek<{ display_value: string; present_at_bootstrap: number; first_observed_at: number }>(
      'SELECT display_value, present_at_bootstrap, first_observed_at FROM observations',
    );
    const late = rows.find((r) => r.display_value === 'phish-late.example.com');
    assert.equal(rows.filter((r) => r.present_at_bootstrap === 1).length, 10);
    assert.equal(late?.present_at_bootstrap, 0);
    assert.equal(late?.first_observed_at, h.now);
  });

  it('treats unchanged content as a heartbeat and creates no generation', async () => {
    const h = await Harness.create();
    await h.sync(feed(['phish-a.example.com']));
    h.now += 5 * MINUTE;
    assert.equal((await h.sync(feed(['phish-a.example.com']))).kind, 'heartbeat');
    assert.equal(h.db.peek('SELECT gen_id FROM generations').length, 1);
  });

  it('removes entries the source no longer lists', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    await h.sync(feed(hosts('p', 9)));
    const body = await h.checked('p-9.example.com');
    assert.equal(body.matches.length, 0);
  });
});

describe('structural gates leave the active generation untouched', () => {
  const cases: [string, () => ReturnType<typeof feed>, string][] = [
    ['HTTP error', () => ({ ...feed(['x.example.com']), status: 503 }), 'http_status'],
    [
      'truncated download',
      () => {
        const f = feed(['x.example.com', 'y.example.com']);
        return { ...f, declaredLength: f.bytes.byteLength + 100 };
      },
      'length_mismatch',
    ],
    ['over-long line', () => feed([`${'a'.repeat(400)}.example.com`]), 'line_too_long'],
    ['invalid UTF-8', () => ({ status: 200, bytes: new Uint8Array([0xff, 0xfe, 0x41]), declaredLength: 3 }), 'not_utf8'],
  ];
  for (const [name, make, code] of cases) {
    it(`${name} → failed (${code})`, async () => {
      const h = await Harness.create();
      await h.sync(feed(['phish-a.example.com']));
      const before = h.activeGen();
      const outcome = await h.sync(make());
      assert.deepEqual(outcome, { kind: 'failed', code });
      assert.equal(h.activeGen(), before);
      assert.equal((await h.checked('phish-a.example.com')).matches.length, 1);
      assert.ok(h.alerts.alerts.some((a) => a.kind === 'sync_failed' && a.code === code));
    });
  }

  it('a fetch that throws → fetch_failed, active untouched', async () => {
    const h = await Harness.create();
    await h.sync(feed(['phish-a.example.com']));
    const outcome = await h.sync(async () => {
      throw new Error('network down');
    });
    assert.equal(outcome.kind, 'fetch_failed');
    assert.equal((await h.checked('phish-a.example.com')).matches.length, 1);
  });
});

describe('entry validation: rejection, not repair (S6, S8)', () => {
  it('rejects public suffixes, non-canonical and IP entries individually', async () => {
    const h = await Harness.create();
    const lines = [
      ...hosts('ok', 40),
      'co.il', // public suffix: would accuse every tenant
      'github.io', // private-section public suffix
    ];
    const outcome = await h.sync(feed(lines));
    assert.equal(outcome.kind, 'activated');
    const values = h.db.peek<{ display_value: string }>('SELECT display_value FROM indicators');
    assert.ok(!values.some((v) => v.display_value === 'co.il' || v.display_value === 'github.io'));
    assert.equal((await h.checked('anyone.github.io')).matches.length, 0);
  });

  it('fails the fetch when rejected entries exceed ε', async () => {
    const h = await Harness.create();
    const outcome = await h.sync(feed(['ok.example.com', 'UPPER.example.com', '192.0.2.1', 'bad host.example.com']));
    assert.deepEqual(outcome, { kind: 'failed', code: 'parse_error_rate' });
    assert.equal(h.activeGen(), null);
  });
});

describe('replay protection (S3)', () => {
  it('refuses content older than the active generation, and records it', async () => {
    const h = await Harness.create();
    // Our clock is after the source's own timestamp (F4 refuses a future one).
    h.now = Date.parse('2026-11-25T10:30:00Z');
    await h.sync(feed(['phish-a.example.com'], '2026-11-25T10:00:00Z'));
    const replay = feed(['phish-a.example.com', 'phish-old.example.com'], '2026-11-25T09:00:00Z');
    assert.deepEqual(await h.sync(replay), { kind: 'failed', code: 'replay' });
    assert.equal((await h.sync(replay)).kind, 'rejected_content');
  });
});

describe('mass changes are withheld until confirmed (§4.7, S4)', () => {
  it('a sudden mass addition applies removals only, flags incomplete, then is confirmed by persistence and the JSON', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('base', 10)));
    h.now += MINUTE;
    const poisoned = [...hosts('base', 9), ...hosts('new', 8)];
    const first = await h.sync(feed(poisoned));
    assert.equal(first.kind, 'activated');
    if (first.kind !== 'activated') return;
    assert.equal(first.generationKind, 'removals_only');
    assert.equal(first.incompleteReason, 'mass_addition_unconfirmed');
    assert.equal(first.removed, 1);
    assert.equal(first.withheld, 8);

    // Withheld additions are NOT silent: the source reports incomplete.
    const during = await h.checked('new-0.example.com');
    assert.equal(during.matches.length, 0);
    assert.equal(during.sources[0]?.state, 'degraded');
    assert.deepEqual(during.sources[0]?.conditions, [{ code: 'incomplete', reason: 'mass_addition_unconfirmed' }]);
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'mass_change_withheld'));

    // The same file again proves nothing (owner, round 11): it never counts.
    h.now += MINUTE;
    const repeat = await h.sync(feed(poisoned));
    assert.equal(repeat.kind === 'delisting_observed' && repeat.reason, 'identical_content');
    assert.equal((await h.checked('new-0.example.com')).matches.length, 0);

    // The additions persist across three DIFFERENT later feeds, then the JSON
    // shows them active and newly inserted (plan §4.7.3): only then they apply.
    h.corroboration = jsonOf([...hosts('base', 9), ...hosts('new', 8)], {
      publishedAt: T0 + 7 * MINUTE,
      fetchedAt: T0 + 8 * MINUTE,
      insertedAt: T0 + MINUTE,
    });
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      await h.sync(feed([...poisoned, `churn-${i}.example.com`]));
    }
    const after = await h.checked('new-0.example.com');
    assert.equal(after.matches.length, 1);
    assert.equal(after.sources[0]?.state, 'checked');
  });

  it('a legitimate mass delisting is withheld at first, flagged incomplete, then honoured once confirmed', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    const shrunk = feed(hosts('p', 6));
    const outcome = await h.sync(shrunk);
    assert.equal(outcome.kind, 'activated');
    if (outcome.kind === 'activated') {
      assert.equal(outcome.generationKind, 'withheld');
      assert.equal(outcome.incompleteReason, 'mass_delisting_unconfirmed');
      assert.equal(outcome.removed, 0);
      assert.equal(outcome.withheldRemovals, 4);
    }
    // Still matching, and reported as degraded: never a silent loss.
    const during = await h.checked('p-8.example.com');
    assert.equal(during.matches.length, 1);
    assert.equal(during.sources[0]?.state, 'degraded');
    // The same file again proves nothing (owner, round 9): it never counts.
    h.now += 2 * MINUTE;
    const repeat = await h.sync(shrunk);
    assert.equal(repeat.kind === 'delisting_observed' && repeat.reason, 'identical_content');
    // The removals persist across three DIFFERENT later feeds, then the JSON
    // corroborates them (plan §4.7.2): only then is the delisting applied.
    h.corroboration = jsonOf(hosts('p', 6), { publishedAt: T0 + 7 * MINUTE, fetchedAt: T0 + 8 * MINUTE });
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      await h.sync(feed([...hosts('p', 6), `churn-${i}.example.com`]));
    }
    const after = await h.checked('p-8.example.com');
    assert.equal(after.matches.length, 0);
    assert.equal(after.sources[0]?.state, 'checked');
  });
});
