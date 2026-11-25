// Focused M2-L security review, 2026-11-25 (specs/005-threat-intelligence/
// security-review.md §6). Each block is a defect found by reading the
// implementation; each test failed before its fix. SYNTHETIC DATA ONLY.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { keyringEntry } from '../../src/intel/crypto/keyring.ts';
import { decideHold } from '../../src/intel/review/decisions.ts';
import { highImpactTrigger, PROTECTED_ZONES } from '../../src/intel/review/high_impact.ts';
import { acquireLease, renewLease } from '../../src/intel/sync/lease.ts';
import { beginRotation, runRekey } from '../../src/intel/sync/rekey.ts';
import { rollbackTo } from '../../src/intel/sync/rollback.ts';
import { MAX_PUBLISHED_AT_SKEW_MS } from '../../src/intel/sync/run.ts';
import { PSL_RULES } from '../../src/url/data/psl_rules.ts';
import { feed, Harness, HOUR, hosts, jsonOf, keyringOf, MINUTE } from './support/fixtures.ts';

const freeLease = (h: Harness) => h.db.raw.prepare('UPDATE control SET lease_token = NULL').run();

describe('F1: a check with no source is never a vacuous negative', () => {
  it('refuses to answer instead of reporting "checked" with no sources and no matches', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    const result = await h.check('p-1.example.com', []);
    assert.deepEqual(result, { status: 503 });
  });
});

describe('F2: a rollback never erases the audit of a human decision', () => {
  it('keeps the decision, its reviewer and reason after the hold row is reverted', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    const g1 = h.activeGen();
    h.now += MINUTE;
    await h.sync(feed([...hosts('p', 10), 'synthetic-office.gov.il']));
    const holdId = h.db.peek<{ hold_id: number }>('SELECT hold_id FROM held_listings')[0]?.hold_id;
    assert.ok(holdId !== undefined);
    assert.equal(
      await decideHold(h.db, { holdId, decision: 'rejected', reviewer: 'project-owner', reason: 'synthetic: official site', nowMs: h.now }),
      'decided',
    );

    const lease = await acquireLease(h.db, 'operator', h.now, MINUTE);
    assert.ok(lease && g1 !== null);
    assert.equal((await rollbackTo(h.db, lease, g1, h.now)).ok, true);
    assert.equal(h.db.peek('SELECT * FROM held_listings').length, 0);

    const audit = h.db.peek<Record<string, unknown>>('SELECT * FROM hold_decisions');
    assert.equal(audit.length, 1);
    assert.equal(audit[0]?.hold_id, holdId);
    assert.equal(audit[0]?.display_value, 'synthetic-office.gov.il');
    assert.equal(audit[0]?.decision, 'rejected');
    assert.equal(audit[0]?.decided_by, 'project-owner');
    assert.equal(audit[0]?.decision_reason, 'synthetic: official site');
  });

  it('records nothing when the decision is refused', async () => {
    const h = await Harness.create();
    await h.sync(feed([...hosts('p', 10), 'synthetic-office.gov.il']));
    const holdId = h.db.peek<{ hold_id: number }>('SELECT hold_id FROM held_listings')[0]?.hold_id ?? -1;
    const base = { holdId, decision: 'released' as const, reason: null, nowMs: h.now };
    assert.equal(await decideHold(h.db, { ...base, reviewer: 'someone-else' }), 'unauthorised_reviewer');
    assert.equal(await decideHold(h.db, { ...base, reviewer: 'project-owner' }), 'decided');
    assert.equal(await decideHold(h.db, { ...base, reviewer: 'project-owner' }), 'not_open');
    assert.equal(h.db.peek('SELECT * FROM hold_decisions').length, 1);
  });
});

describe('F3: an unconfirmed mass delisting is never absorbed into a "complete" list', () => {
  it('keeps the trusted list while the feed keeps shrinking it, then applies it once confirmed', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    h.now += MINUTE;
    const truncated = await h.sync(feed(hosts('p', 6))); // 40% removed > R (30%)
    assert.equal(truncated.kind === 'activated' && truncated.incompleteReason, 'mass_delisting_unconfirmed');
    assert.equal(truncated.kind === 'activated' && truncated.generationKind, 'withheld');
    assert.equal(truncated.kind === 'activated' && truncated.removed, 0, 'no removal is applied');
    assert.equal(truncated.kind === 'activated' && truncated.withheldRemovals, 4);
    // The last TRUSTED list is still in force: the "removed" hosts still match.
    assert.equal((await h.checked('p-8.example.com')).matches.length, 1);

    // A slightly different list is judged against the retained trusted list:
    // the suspected removals persist, so it counts as one observation and
    // nothing from it is applied, additions included.
    h.now += MINUTE;
    const next = feed([...hosts('p', 6), 'new-0.example.com']);
    const outcome = await h.sync(next);
    assert.equal(outcome.kind === 'delisting_observed' && outcome.reason, 'counted');
    const body = await h.checked('p-8.example.com');
    assert.equal(body.matches.length, 1, 'a withheld removal keeps matching');
    assert.equal(body.sources[0]?.state, 'degraded', 'and the source says it is degraded');
    assert.deepEqual(body.sources[0]?.conditions, [{ code: 'incomplete', reason: 'mass_delisting_unconfirmed' }]);
    assert.equal((await h.checked('new-0.example.com')).matches.length, 0, 'nothing from a suspect feed is added');

    // Re-fetching the same content NEVER confirms it (owner, round 9).
    for (let i = 0; i < 4; i += 1) {
      h.now += MINUTE;
      const o = await h.sync(next);
      assert.equal(o.kind === 'delisting_observed' && o.reason, 'identical_content');
    }
    assert.equal((await h.checked('p-8.example.com')).matches.length, 1, 'a frozen repeat changes nothing');
    assert.equal(h.corroborationRequests, 0, 'and never spends a JSON download');

    // Removals that persist across K different feeds, corroborated by the JSON,
    // apply; so do the additions the feeds carried meanwhile.
    h.corroboration = () =>
      Promise.resolve(jsonOf([...hosts('p', 6), 'new-0.example.com'], { publishedAt: h.now - MINUTE, fetchedAt: h.now }));
    for (let i = 0; i < 3; i += 1) {
      h.now += MINUTE;
      await h.sync(feed([...hosts('p', 6), 'new-0.example.com', `churn-${i}.example.com`]));
    }
    assert.equal((await h.checked('p-8.example.com')).matches.length, 0);
    assert.equal((await h.checked('new-0.example.com')).matches.length, 1);
    assert.equal((await h.checked('p-8.example.com')).sources[0]?.state, 'checked');
  });

  it('a feed that both adds and removes en masse is withheld as a delisting', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    h.now += MINUTE;
    const swapped = await h.sync(feed([...hosts('p', 5), ...hosts('q', 9)]));
    assert.equal(swapped.kind === 'activated' && swapped.incompleteReason, 'mass_delisting_unconfirmed');
    assert.equal((await h.checked('p-9.example.com')).matches.length, 1);
    assert.equal((await h.checked('q-0.example.com')).matches.length, 0);
    h.now += MINUTE;
    await h.sync(feed([...hosts('p', 5), 'q-0.example.com']));
    assert.equal((await h.checked('p-9.example.com')).sources[0]?.state, 'degraded');
    assert.equal((await h.checked('p-9.example.com')).matches.length, 1);
  });

  it('a transient truncation recovers on the first good fetch, with nothing lost', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    h.now += MINUTE;
    await h.sync(feed(hosts('p', 4))); // a cut-off download: withheld
    assert.equal((await h.checked('p-9.example.com')).sources[0]?.state, 'degraded');
    h.now += MINUTE;
    const good = await h.sync(feed([...hosts('p', 10), 'new-0.example.com']));
    assert.equal(good.kind === 'activated' && good.generationKind, 'full');
    const body = await h.checked('p-9.example.com');
    assert.equal(body.matches.length, 1);
    assert.equal(body.sources[0]?.state, 'checked');
    assert.equal((await h.checked('new-0.example.com')).matches.length, 1);
  });

  it('a legitimate delisting below R is applied at once, without any flag', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    h.now += MINUTE;
    const small = await h.sync(feed(hosts('p', 8))); // 20% removed < R
    assert.equal(small.kind === 'activated' && small.removed, 2);
    assert.equal(small.kind === 'activated' && small.generationKind, 'full');
    const body = await h.checked('p-9.example.com');
    assert.equal(body.matches.length, 0);
    assert.equal(body.sources[0]?.state, 'checked');
  });

  it('raises an alert that names the withheld removals', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 10)));
    h.now += MINUTE;
    await h.sync(feed(hosts('p', 5)));
    const alert = h.alerts.alerts.find((a) => a.kind === 'mass_change_withheld');
    assert.ok(alert && alert.kind === 'mass_change_withheld');
    assert.equal(alert.reason, 'mass_delisting_unconfirmed');
    assert.equal(alert.withheldRemovals, 5);
    assert.equal(alert.removals, 0);
  });
});

describe('F4: a feed cannot freeze its own source with a future timestamp', () => {
  it('refuses a published-at beyond the allowed clock skew, so later genuine feeds still apply', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3), new Date(h.now - HOUR).toISOString()));
    h.now += MINUTE;
    const future = new Date(h.now + MAX_PUBLISHED_AT_SKEW_MS + MINUTE).toISOString();
    assert.deepEqual(await h.sync(feed([...hosts('p', 3), 'x.example.com'], future)), {
      kind: 'failed',
      code: 'published_at_in_future',
    });
    h.now += MINUTE;
    const genuine = await h.sync(feed([...hosts('p', 3), 'y.example.com'], new Date(h.now).toISOString()));
    assert.equal(genuine.kind, 'activated');
  });

  it('accepts a timestamp within the skew', async () => {
    const h = await Harness.create();
    const near = new Date(h.now + MAX_PUBLISHED_AT_SKEW_MS - MINUTE).toISOString();
    assert.equal((await h.sync(feed(hosts('p', 3), near))).kind, 'activated');
  });
});

describe('F5: a keyring that cannot read the store makes the source unavailable', () => {
  it('a missing key for the active rows is unavailable, never a no-match', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('p', 3)));
    assert.equal(await beginRotation(h.db, 2), true);
    h.keyring = await keyringOf(2); // the old key removed before the re-key ran
    const body = await h.checked('p-1.example.com');
    assert.equal(body.matches.length, 0);
    assert.deepEqual(
      body.sources.map((s) => [s.state, s.unavailableReason]),
      [['unavailable', 'query_failed']],
    );
  });

  it('a rollback past a re-key restores the store key version, so the guard still holds', async () => {
    const h = await Harness.create();
    const g1 = await h.sync(feed(hosts('p', 3)));
    assert.equal(await beginRotation(h.db, 2), true);
    h.keyring = await keyringOf(1, 2);
    const rekeyLease = await acquireLease(h.db, 'rekey', h.now, MINUTE);
    assert.ok(rekeyLease);
    assert.equal((await runRekey(h.db, rekeyLease, h.keyring, 4, () => renewLease(h.db, rekeyLease, h.now, MINUTE), h.now)).ok, true);
    freeLease(h);

    const lease = await acquireLease(h.db, 'operator', h.now, MINUTE);
    assert.ok(lease && g1.kind === 'activated');
    assert.equal((await rollbackTo(h.db, lease, g1.generation, h.now)).ok, true);
    freeLease(h);
    assert.equal(h.db.peek<{ key_version: number }>('SELECT key_version FROM control')[0]?.key_version, 1);

    const newOnly = keyringEntry(h.keyring, 2);
    assert.ok(newOnly);
    h.keyring = { entries: [newOnly] };
    assert.equal((await h.checked('p-1.example.com')).sources[0]?.state, 'unavailable');
    h.keyring = await keyringOf(1, 2);
    assert.equal((await h.checked('p-1.example.com')).matches.length, 1);
  });
});

describe('F6: quarantine membership does not depend on future PSL entries', () => {
  it('holds anything in a protected subtree', () => {
    for (const { zone } of PROTECTED_ZONES) {
      assert.equal(highImpactTrigger(`a.b.synthetic.${zone}`, []), 'restricted_zone');
      assert.equal(highImpactTrigger(`synthetic-${zone.replace('.', '-')}.example.com`, []), null);
    }
  });

  it('the vendored PSL has no rule below a protected zone (re-checked at every PSL update)', () => {
    const rules = PSL_RULES.split('\n').map((r) => r.replace(/^[!]|^\*\./, ''));
    for (const { zone } of PROTECTED_ZONES) {
      assert.deepEqual(rules.filter((r) => r.endsWith(`.${zone}`)), [], zone);
    }
  });
});
