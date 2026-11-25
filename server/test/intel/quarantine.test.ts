// T535: quarantine of high-impact listings, human review, and the 72-hour
// escalation (plan §5; constitution item 9; security review S5, S23–S26, S28).
//
// The rule under test, end to end: a new listing of a protected-zone host is
// NEVER a silent no-match, NEVER automatically decided, and NEVER whitelisted.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { decideHold, AUTHORISED_REVIEWERS } from '../../src/intel/review/decisions.ts';
import { escalateOverdueHolds, REVIEW_DEADLINE_MS } from '../../src/intel/review/deadline.ts';
import { highImpactTrigger, PROTECTED_ZONES, WATCHLIST } from '../../src/intel/review/high_impact.ts';
import { isRestrictedZone } from '../../src/url/il_zones.ts';
import { feed, Harness, hosts, HOUR, MINUTE } from './support/fixtures.ts';
import { KilledError } from './support/sqlite_d1.ts';

const OFFICIAL = 'synthetic-portal.gov.il';
const OWNER = 'project-owner';

async function withHold(): Promise<{ h: Harness; holdId: number }> {
  const h = await Harness.create();
  await h.sync(feed(hosts('base', 20)));
  h.now += MINUTE;
  const outcome = await h.sync(feed([...hosts('base', 20), OFFICIAL]));
  assert.equal(outcome.kind === 'activated' && outcome.held, 1);
  const holdId = h.db.peek<{ hold_id: number }>('SELECT hold_id FROM held_listings')[0]?.hold_id;
  assert.ok(holdId !== undefined);
  return { h, holdId };
}

const pending = (body: Awaited<ReturnType<Harness['checked']>>) =>
  body.sources[0]?.conditions?.some((c) => c.code === 'pending_review') === true;

describe('the high-impact set (plan §5.1)', () => {
  it('is exactly gov.il, idf.il and muni.il, each a verified restricted .il zone', () => {
    assert.deepEqual(PROTECTED_ZONES.map((z) => z.zone), ['gov.il', 'idf.il', 'muni.il']);
    for (const zone of PROTECTED_ZONES) {
      assert.ok(isRestrictedZone(zone.zone), zone.zone);
      assert.match(zone.citation, /ISOC-IL.*v1\.11.*§4\.3/);
    }
  });

  it('assumes no unverified .ישראל equivalent', () => {
    assert.ok(!PROTECTED_ZONES.some((z) => z.zone.endsWith('xn--4dbrk0ce')));
    assert.equal(highImpactTrigger('synthetic.xn--hebda8b.xn--4dbrk0ce'), null);
  });

  it('matches the namespace, never a resemblance', () => {
    assert.equal(highImpactTrigger('a.b.gov.il'), 'restricted_zone');
    assert.equal(highImpactTrigger('gov-il.example.com'), null);
    assert.equal(highImpactTrigger('gov.il.evil.example.com'), null);
    assert.equal(highImpactTrigger('synthetic.ac.il'), null);
  });

  it('starts with an empty watchlist; an approved entry covers its own subtree only', () => {
    assert.equal(WATCHLIST.length, 0);
    const list = [{ domain: 'bank.example.com', citationUrl: 'about:x', approvedBy: OWNER, approvedOn: '2026-11-25' }];
    assert.equal(highImpactTrigger('login.bank.example.com', list), 'watchlist');
    assert.equal(highImpactTrigger('bank.example.com.evil.example.net', list), null);
  });
});

describe('a held listing is uncertainty, never a no-match (I9)', () => {
  it('is withheld from matching and reports pending_review, disclosing nothing else', async () => {
    const { h } = await withHold();
    for (const host of [OFFICIAL, `login.${OFFICIAL}`]) {
      const body = await h.checked(host);
      assert.equal(body.matches.length, 0);
      assert.equal(body.sources[0]?.state, 'degraded');
      assert.deepEqual(body.sources[0]?.conditions, [{ code: 'pending_review' }]);
      // Nothing about the held listing itself — its category, its id — leaks.
      const text = JSON.stringify(body);
      assert.ok(!text.includes('phishing (synthetic)'));
      assert.ok(!/hold/i.test(text));
    }
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'hold_created' && a.listedValue === OFFICIAL));
  });

  it('does not affect other hosts in the zone', async () => {
    const { h } = await withHold();
    const body = await h.checked('other-office.gov.il');
    assert.equal(pending(body), false);
    assert.equal(body.sources[0]?.state, 'checked');
  });

  it('applies at bootstrap too', async () => {
    const h = await Harness.create();
    const outcome = await h.sync(feed([...hosts('base', 5), OFFICIAL]));
    assert.equal(outcome.kind === 'activated' && outcome.held, 1);
    assert.equal(pending(await h.checked(OFFICIAL)), true);
  });
});

describe('human review', () => {
  it('only the owner may decide', async () => {
    const { h, holdId } = await withHold();
    assert.deepEqual(AUTHORISED_REVIEWERS, [OWNER]);
    const result = await decideHold(h.db, { holdId, decision: 'released', reviewer: 'someone-else', reason: null, nowMs: h.now });
    assert.equal(result, 'unauthorised_reviewer');
    assert.equal(pending(await h.checked(OFFICIAL)), true);
  });

  it('a rejection needs a recorded reason, and keeps the value excluded', async () => {
    const { h, holdId } = await withHold();
    assert.equal(await decideHold(h.db, { holdId, decision: 'rejected', reviewer: OWNER, reason: '  ', nowMs: h.now }), 'reason_required');
    assert.equal(
      await decideHold(h.db, { holdId, decision: 'rejected', reviewer: OWNER, reason: 'feed error: synthetic test', nowMs: h.now }),
      'decided',
    );
    const row = h.db.peek<{ decided_by: string; decision_reason: string }>('SELECT decided_by, decision_reason FROM held_listings')[0];
    assert.deepEqual({ ...row }, { decided_by: OWNER, decision_reason: 'feed error: synthetic test' });
    h.now += MINUTE;
    await h.sync(feed([...hosts('base', 20), OFFICIAL, 'unrelated.example.com']));
    const body = await h.checked(OFFICIAL);
    assert.equal(body.matches.length, 0);
    assert.equal(pending(body), false);
  });

  it('a release STILL reports pending_review until the next generation activates (T514 I1)', async () => {
    const { h, holdId } = await withHold();
    assert.equal(await decideHold(h.db, { holdId, decision: 'released', reviewer: OWNER, reason: null, nowMs: h.now }), 'decided');
    const between = await h.checked(OFFICIAL);
    assert.equal(between.matches.length, 0);
    assert.equal(pending(between), true, 'silent no-match between release and activation');

    h.now += MINUTE;
    const next = await h.sync(feed([...hosts('base', 20), OFFICIAL, 'another.example.com']));
    assert.equal(next.kind === 'activated' && next.materialised, 1);
    const after = await h.checked(OFFICIAL);
    assert.equal(after.matches.length, 1);
    assert.equal(after.matches[0]?.listedValue, OFFICIAL);
    assert.equal(pending(after), false);
    // first observed when the source first listed it, not when released
    const firstSeen = h.db.peek<{ first_observed_gen: number }>(
      'SELECT first_observed_gen FROM observations WHERE display_value = ?',
      OFFICIAL,
    )[0]?.first_observed_gen;
    const heldGen = h.db.peek<{ held_gen: number }>('SELECT held_gen FROM held_listings')[0]?.held_gen;
    assert.equal(firstSeen, heldGen);
  });

  it('a released listing is shown like any other match: no whitelisting of official sites', async () => {
    const { h, holdId } = await withHold();
    await decideHold(h.db, { holdId, decision: 'released', reviewer: OWNER, reason: 'compromise confirmed', nowMs: h.now });
    h.now += MINUTE;
    await h.sync(feed([...hosts('base', 20), OFFICIAL, 'x.example.com']));
    const body = await h.checked(`deep.path-host.${OFFICIAL}`);
    assert.equal(body.matches[0]?.kind, 'threat_intelligence_match');
  });

  it('the source withdrawing the value closes the hold; re-listing is a new hold', async () => {
    const { h } = await withHold();
    h.now += MINUTE;
    await h.sync(feed(hosts('base', 20)));
    assert.equal(pending(await h.checked(OFFICIAL)), false);
    h.now += MINUTE;
    await h.sync(feed([...hosts('base', 20), OFFICIAL]));
    assert.equal(h.db.peek('SELECT 1 FROM held_listings').length, 2);
    assert.equal(pending(await h.checked(OFFICIAL)), true);
  });

  it('a staged withdrawal is invisible until activation, and a crash reverts it (T514 I2)', async () => {
    const { h } = await withHold();
    h.db.beforeExecute = (sqls) => {
      if (sqls.some((s) => s.includes('withdrawn_gen = ?') && s.startsWith('UPDATE held_listings'))) {
        h.db.kill();
      }
    };
    await assert.rejects(h.sync(feed(hosts('base', 20))), KilledError);
    h.db.beforeExecute = null;
    h.db.revive();
    assert.equal(pending(await h.checked(OFFICIAL)), true);
    h.now += 10 * MINUTE;
    await h.sync(feed([...hosts('base', 20), OFFICIAL]));
    assert.equal(pending(await h.checked(OFFICIAL)), true);
    assert.equal(h.db.peek('SELECT 1 FROM held_listings WHERE withdrawn_gen IS NOT NULL').length, 0);
  });
});

describe('the 72-hour review deadline', () => {
  it('escalates once, with source-side information only, and NEVER decides', async () => {
    const { h, holdId } = await withHold();
    assert.equal(REVIEW_DEADLINE_MS, 72 * HOUR);
    assert.equal(await escalateOverdueHolds(h.db, h.descriptor.id, h.now + 71 * HOUR, h.alerts), 0);
    const at = h.now + 73 * HOUR;
    assert.equal(await escalateOverdueHolds(h.db, h.descriptor.id, at, h.alerts), 1);
    assert.equal(await escalateOverdueHolds(h.db, h.descriptor.id, at + HOUR, h.alerts), 0, 'escalated twice');

    const row = h.db.peek<{ decision: string | null; escalated_at: number }>('SELECT decision, escalated_at FROM held_listings')[0];
    assert.equal(row?.decision, null);
    assert.equal(row?.escalated_at, at);
    h.now = at + 30 * 24 * HOUR;
    const body = await h.checked(OFFICIAL);
    assert.ok(pending(body), 'an overdue hold lapsed into "not listed"');

    const alert = h.alerts.alerts.find((a) => a.kind === 'hold_review_overdue');
    assert.deepEqual(Object.keys(alert ?? {}).sort(), ['ageMs', 'heldAt', 'holdId', 'kind', 'listedValue', 'sourceId']);
    assert.equal(alert?.kind === 'hold_review_overdue' && alert.holdId, holdId);
  });
});

describe('hold flooding (S25)', () => {
  it('more new holds than the limit in one generation is a mass addition', async () => {
    const h = await Harness.create();
    await h.sync(feed(hosts('base', 100)));
    const official = Array.from({ length: 6 }, (_, i) => `synthetic-${i}.gov.il`);
    const outcome = await h.sync(feed([...hosts('base', 100), ...official]));
    assert.equal(outcome.kind === 'activated' && outcome.incompleteReason, 'mass_addition_unconfirmed');
    const body = await h.checked('synthetic-0.gov.il');
    assert.deepEqual(body.sources[0]?.conditions, [{ code: 'incomplete', reason: 'mass_addition_unconfirmed' }]);
  });
});
