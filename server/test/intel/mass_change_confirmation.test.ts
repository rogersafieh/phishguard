// Round 11 (owner, 2026-11-25): (1) several smaller steps must not slip past the
// ceiling, and (2) a withheld mass ADDITION is confirmed by persistence plus JSON
// corroboration, not by receiving an identical complete file (plan §4.7.3).
// SYNTHETIC data only.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { AUTHORISED_REVIEWERS } from '../../src/intel/review/decisions.ts';
import type { ActivationGates } from '../../src/intel/sources/types.ts';
import { evaluateAdditionCorroboration, type AdditionCorroborationInput } from '../../src/intel/sync/addition.ts';
import {
  assessAdditionObservation,
  PROVISIONAL_CUMULATIVE_LIMITS,
  PROVISIONAL_DELISTING_CONFIRMATION as POLICY,
  type ObservationInput,
} from '../../src/intel/sync/delisting.ts';
import { decideGeneration } from '../../src/intel/sync/gates.ts';
import type { FeedDiff } from '../../src/intel/sync/diff.ts';
import { acceptSuspectedDelisting } from '../../src/intel/sync/suspicion.ts';
import { feed, Harness, HOUR, hosts, jsonOf, MINUTE, SYNTHETIC_DESCRIPTOR, SYNTHETIC_LICENCE, T0 } from './support/fixtures.ts';

const T = POLICY.corroboration;
const DAY = 24 * HOUR;

function withGates(h: Harness, patch: Partial<ActivationGates>): void {
  const gates = SYNTHETIC_DESCRIPTOR.gates;
  assert.ok(gates !== null);
  h.descriptor = { ...SYNTHETIC_DESCRIPTOR, gates: { ...gates, ...patch } };
}

/// The provisional policy with test-clock spacing and the PROVISIONAL ceilings.
const PROVISIONAL_POLICY = { ...POLICY, minObservationIntervalMs: 60_000 };

const suspicionRows = (h: Harness) =>
  h.db.peek<{ suspicion_id: number; direction: string; trigger_kind: string; status: string; closed_reason: string | null; prior_changed: number }>(
    'SELECT suspicion_id, direction, trigger_kind, status, closed_reason, prior_changed FROM delisting_suspicions ORDER BY suspicion_id',
  );

const openId = (h: Harness) =>
  h.db.peek<{ suspicion_id: number }>("SELECT suspicion_id FROM delisting_suspicions WHERE status = 'open'")[0]?.suspicion_id ?? -1;

// ── Pure: the window gate ────────────────────────────────────────────────

const none: FeedDiff = { additions: [], removals: [], newHolds: [], materialisations: [], withdrawals: [], unchanged: 0 };
const removals = (n: number): FeedDiff['removals'] =>
  Array.from({ length: n }, (_, i) => ({ matchType: 'exact_host' as const, value: `r-${i}.example.com`, category: null }));

describe('the rolling-window gate (pure)', () => {
  const gates: ActivationGates = {
    ...(SYNTHETIC_DESCRIPTOR.gates as ActivationGates),
    maxRemovalRatio: 0.3,
    maxAdditionRatio: 0.5,
    cumulative: { windowMs: DAY, maxRemovalRatio: 0.1, maxAdditionRatio: 0.1 },
  };

  it('is the sum over the window, not one feed, that trips it', () => {
    const decision = decideGeneration({ ...none, removals: removals(4) }, 92, gates, { removed: 8, added: 0, baseline: 100 });
    assert.deepEqual(decision, { kind: 'withheld', reason: 'mass_delisting_unconfirmed', trigger: 'cumulative' });
  });

  it('a single large feed is still reported as a single feed', () => {
    const decision = decideGeneration({ ...none, removals: removals(40) }, 100, gates, { removed: 0, added: 0, baseline: 100 });
    assert.deepEqual(decision, { kind: 'withheld', reason: 'mass_delisting_unconfirmed', trigger: 'single_feed' });
  });

  it('a window that is already full does not withhold a feed that removes nothing', () => {
    assert.deepEqual(decideGeneration(none, 90, gates, { removed: 20, added: 20, baseline: 100 }), { kind: 'full' });
  });

  it('removals never offset additions (gross counts)', () => {
    const decision = decideGeneration({ ...none, removals: removals(4) }, 100, gates, { removed: 8, added: 50, baseline: 100 });
    assert.equal(decision.kind, 'withheld');
  });

  it('without a window (the first load) only the single-feed gates apply', () => {
    assert.deepEqual(decideGeneration({ ...none, removals: removals(5) }, 100, gates, null), { kind: 'full' });
  });
});

// ── End to end: cumulative removals ───────────────────────────────────────

describe('several smaller removals cannot bypass the ceiling', () => {
  const base = hosts('e', 100);

  it('three 4% steps inside a day are withheld at the third, and above the ceiling need an operator', async () => {
    const h = await Harness.create();
    withGates(h, {
      cumulative: { windowMs: DAY, maxRemovalRatio: 0.1, maxAdditionRatio: 0.9 },
      delisting: PROVISIONAL_POLICY,
    });
    await h.sync(feed(base));
    const steps: string[][] = [base.slice(4), base.slice(8), base.slice(12)];
    const outcomes = [];
    for (const lines of steps) {
      h.now += 30 * MINUTE;
      outcomes.push(await h.sync(feed(lines)));
    }
    assert.equal(outcomes[0]?.kind === 'activated' && outcomes[0].generationKind, 'full');
    assert.equal(outcomes[1]?.kind === 'activated' && outcomes[1].generationKind, 'full');
    const third = outcomes[2];
    assert.equal(third?.kind === 'activated' && third.generationKind, 'withheld', '(4+4+4)/100 > 10%');
    assert.equal(third?.kind === 'activated' && third.withheldRemovals, 4);
    assert.equal((await h.checked('e-8.example.com')).matches.length, 1, 'the last trusted generation stays in force');
    assert.deepEqual(suspicionRows(h).map((r) => [r.direction, r.trigger_kind, r.prior_changed]), [['removal', 'cumulative', 8]]);
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'delisting_suspicion' && a.event === 'opened' && a.trigger === 'cumulative'));

    // The JSON agrees and the removals persist across three different feeds, but
    // (4 + the 8 already applied) / 100 is above the 10% ceiling: an operator.
    const kept = steps[2] ?? [];
    h.corroboration = () => Promise.resolve(jsonOf(kept, { publishedAt: h.now - MINUTE, fetchedAt: h.now }));
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      o = await h.sync(feed([...kept, ...hosts(`c${i}`, 1)]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.requiresOperator, true);
    assert.equal(h.corroborationRequests, 0, 'no JSON can settle it');
    assert.equal((await h.checked('e-8.example.com')).matches.length, 1);

    // Recovery, then the removals apply on the next persisting feed.
    const accepted = await acceptSuspectedDelisting(
      h.db,
      { suspicionId: openId(h), reviewer: 'project-owner', reason: 'source notice, checked by hand', nowMs: h.now },
      AUTHORISED_REVIEWERS,
    );
    assert.equal(accepted, 'accepted');
    h.now += 2 * MINUTE;
    const applied = await h.sync(feed([...kept, 'c-final.example.com']));
    assert.equal(applied.kind === 'activated' && applied.generationKind, 'full');
    assert.equal((await h.checked('e-8.example.com')).matches.length, 0);

    // The confirmed generation is not counted against the window afterwards, so
    // an ordinary one-entry removal is not withheld again.
    h.now += 30 * MINUTE;
    const next = await h.sync(feed([...kept.slice(1), 'c-final.example.com']));
    assert.equal(next.kind === 'activated' && next.generationKind, 'full');
  });

  it('the same steps a day apart are ordinary churn: the window has moved on', async () => {
    const h = await Harness.create();
    withGates(h, { cumulative: { windowMs: DAY, maxRemovalRatio: 0.1, maxAdditionRatio: 0.9 }, delisting: PROVISIONAL_POLICY });
    await h.sync(feed(base));
    for (let i = 1; i <= 5; i += 1) {
      h.now += DAY + HOUR;
      const o = await h.sync(feed(base.slice(4 * i)));
      assert.equal(o.kind === 'activated' && o.generationKind, 'full', `step ${i}`);
    }
    assert.equal(suspicionRows(h).length, 0);
  });

  it('the first load is not part of the window', async () => {
    const h = await Harness.create();
    withGates(h, { cumulative: { windowMs: DAY, maxRemovalRatio: 0.1, maxAdditionRatio: 0.1 }, delisting: PROVISIONAL_POLICY });
    await h.sync(feed(base));
    h.now += MINUTE;
    const o = await h.sync(feed([...base.slice(2), 'new-a.example.com', 'new-b.example.com']));
    assert.equal(o.kind === 'activated' && o.generationKind, 'full');
  });

  it('the provisional window values are pinned', () => {
    assert.deepEqual(PROVISIONAL_CUMULATIVE_LIMITS, { windowMs: DAY, maxRemovalRatio: 0.1, maxAdditionRatio: 0.1 });
  });
});

// ── End to end: cumulative additions ──────────────────────────────────────

describe('several smaller additions cannot bypass the gate either', () => {
  it('three 4% steps inside a day withhold the third addition', async () => {
    const h = await Harness.create();
    withGates(h, { cumulative: { windowMs: DAY, maxRemovalRatio: 0.9, maxAdditionRatio: 0.1 }, delisting: PROVISIONAL_POLICY });
    const base = hosts('e', 100);
    await h.sync(feed(base));
    let current = base;
    const outcomes = [];
    for (let i = 0; i < 3; i += 1) {
      h.now += 30 * MINUTE;
      current = [...current, ...hosts(`a${i}`, 4)];
      outcomes.push(await h.sync(feed(current)));
    }
    assert.equal(outcomes[1]?.kind === 'activated' && outcomes[1].generationKind, 'full');
    const third = outcomes[2];
    assert.equal(third?.kind === 'activated' && third.generationKind, 'removals_only');
    assert.equal(third?.kind === 'activated' && third.incompleteReason, 'mass_addition_unconfirmed');
    assert.equal((await h.checked('a2-0.example.com')).matches.length, 0, 'withheld, and reported incomplete');
    assert.deepEqual(suspicionRows(h).map((r) => [r.direction, r.trigger_kind]), [['addition', 'cumulative']]);
  });
});

// ── Pure: additions ──────────────────────────────────────────────────────

function observation(overrides: Partial<ObservationInput> = {}): ObservationInput {
  return {
    suspected: hosts('s', 100),
    feed: new Set(hosts('s', 100)),
    otherRemovals: 0,
    trustedEntryCount: 200,
    fetchedAt: T0 + HOUR,
    publishedAt: null,
    contentSha256: 'feed-new',
    seenShas: new Set(['feed-old']),
    lastCountedAt: T0,
    lastCountedPublishedAt: null,
    maxRemovalRatio: 0.5,
    config: POLICY,
    ...overrides,
  };
}

describe('one observation of a suspected addition (pure)', () => {
  it('counts when the additions are still present, the content is new and spaced', () => {
    const a = assessAdditionObservation(observation());
    assert.equal(a.reason, 'counted');
    assert.equal(a.persisting, 100);
  });
  it('never counts a repeat of content already seen', () => {
    assert.equal(assessAdditionObservation(observation({ contentSha256: 'feed-old' })).reason, 'identical_content');
  });
  it('is refuted when the additions have vanished (the denominator is the suspected set)', () => {
    const a = assessAdditionObservation(observation({ feed: new Set(hosts('s', 98)) }));
    assert.equal(a.reason, 'refuted');
    assert.equal(a.persisting, 98);
    assert.equal(a.reappeared, 2);
  });
  it('tolerates the share the provisional threshold allows', () => {
    const a = assessAdditionObservation(observation({ suspected: hosts('s', 200), feed: new Set(hosts('s', 199)) }));
    assert.equal(a.reason, 'counted', '199 of 200 = 99.5% ≥ 99%');
  });
  it('refuses a further mass of additions outside the suspected set', () => {
    assert.equal(assessAdditionObservation(observation({ otherRemovals: 150 })).reason, 'additional_mass_addition');
  });
  it('waits for the spacing, and for a newer published-at', () => {
    assert.equal(assessAdditionObservation(observation({ fetchedAt: T0 + 10 * MINUTE })).reason, 'too_soon');
    assert.equal(
      assessAdditionObservation(observation({ publishedAt: T0, lastCountedPublishedAt: T0 })).reason,
      'not_newer',
    );
  });
});

function additionInput(overrides: Partial<AdditionCorroborationInput> = {}): AdditionCorroborationInput {
  const suspected = hosts('s', 100);
  const stable = hosts('t', 200);
  return {
    json: jsonOf([...suspected, ...stable], { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 + 30 * MINUTE }),
    suspected,
    stable,
    openedAt: T0 + HOUR,
    trustedFetchedAt: T0,
    observedAt: T0 + 2 * HOUR,
    previousJsonSha: null,
    previousJsonPublishedAt: null,
    thresholds: T,
    ...overrides,
  };
}

describe('JSON corroboration of suspected additions (pure)', () => {
  it('corroborates additions that are active, newly inserted and in a complete JSON', () => {
    const r = evaluateAdditionCorroboration(additionInput());
    assert.equal(r.status, 'corroborated');
    assert.equal(r.counts.present, 100);
  });
  it('is incomplete without a usable JSON, with the same timing rules as removals', () => {
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: null })).reason, 'json_unavailable');
    const j = (overrides: object) =>
      jsonOf(hosts('s', 100).concat(hosts('t', 200)), { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 + 30 * MINUTE, ...overrides });
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: j({ publishedAt: null }) })).reason, 'json_undated');
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: j({ publishedAt: T0 }) })).reason, 'json_predates_suspicion');
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: j({ publishedAt: T0 + 2 * HOUR - 10 * HOUR, fetchedAt: T0 + 2 * HOUR }) })).reason, 'json_predates_suspicion');
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: j({ fetchedAt: T0 + 2 * HOUR + T.maxJsonAgeMs + HOUR }) })).reason, 'json_stale');
  });
  it('a frozen JSON (same content, not newer) is not corroboration', () => {
    const json = additionInput().json;
    assert.ok(json !== null);
    const r = evaluateAdditionCorroboration(additionInput({ previousJsonSha: json.contentSha256, previousJsonPublishedAt: json.publishedAt }));
    assert.equal(r.reason, 'json_frozen');
  });
  it('CONTRADICTS when the JSON lacks, or has deleted, more than 1% of the suspected additions', () => {
    const suspected = hosts('s', 100);
    const stable = hosts('t', 200);
    const missing = jsonOf([...suspected.slice(0, 90), ...stable], { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 + 30 * MINUTE });
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: missing })).status, 'contradicted');
    const deleted = jsonOf([...suspected.slice(0, 90), ...stable], {
      publishedAt: T0 + 2 * HOUR,
      fetchedAt: T0 + 2 * HOUR + MINUTE,
      insertedAt: T0 + 30 * MINUTE,
      deleted: new Map(suspected.slice(90).map((v) => [v, T0 + HOUR] as const)),
    });
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: deleted })).status, 'contradicted');
  });
  it('one missing entry in 100 is within the tolerated 1%', () => {
    const suspected = hosts('s', 100);
    const stable = hosts('t', 200);
    const json = jsonOf([...suspected.slice(0, 99), ...stable], { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 + 30 * MINUTE });
    assert.equal(evaluateAdditionCorroboration(additionInput({ json })).status, 'corroborated', '99 of 100 is exactly the 99% threshold');
  });
  it('InsertDates that do not fit a NEW entry corroborate nothing', () => {
    const old = jsonOf([...hosts('s', 100), ...hosts('t', 200)], { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 - DAY });
    const r = evaluateAdditionCorroboration(additionInput({ json: old }));
    assert.equal(r.reason, 'insufficient_corroboration');
    assert.equal(r.counts.inconsistentDates, 100);
    const future = jsonOf([...hosts('s', 100), ...hosts('t', 200)], { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 + 3 * DAY });
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: future })).counts.inconsistentDates, 100);
  });
  it('an incomplete JSON (it lacks the stable entries) cannot vouch', () => {
    const half = jsonOf([...hosts('s', 100), ...hosts('t', 100)], { publishedAt: T0 + 2 * HOUR, fetchedAt: T0 + 2 * HOUR + MINUTE, insertedAt: T0 + 30 * MINUTE });
    assert.equal(evaluateAdditionCorroboration(additionInput({ json: half })).reason, 'json_incomplete');
  });
});

// ── End to end: a withheld mass addition ─────────────────────────────────

const BASE = hosts('base', 20);
const POISON = hosts('inj', 14); // 70% of the trusted list: above A (50%)

/// A source with a mass addition withheld: the suspicion is open.
async function openedAddition(poison: readonly string[] = POISON): Promise<Harness> {
  const h = await Harness.create();
  await h.sync(feed(BASE));
  h.now += MINUTE;
  const first = await h.sync(feed([...BASE, ...poison]));
  assert.equal(first.kind === 'activated' && first.generationKind, 'removals_only');
  assert.equal(suspicionRows(h)[0]?.direction, 'addition');
  return h;
}

/// A JSON that shows the additions as new, in a complete listing.
const jsonShowing = (h: Harness, listed: readonly string[], overrides: object = {}) =>
  jsonOf(listed, { publishedAt: h.now - MINUTE, fetchedAt: h.now, insertedAt: T0 + MINUTE / 2, ...overrides });

describe('a withheld mass ADDITION (plan §4.7.3)', () => {
  it('a frozen source serving the same file again and again never confirms it', async () => {
    const h = await openedAddition();
    h.corroboration = () => Promise.resolve(jsonShowing(h, [...BASE, ...POISON]));
    for (let i = 0; i < 6; i += 1) {
      h.now += 2 * MINUTE;
      const o = await h.sync(feed([...BASE, ...POISON]));
      assert.equal(o.kind === 'delisting_observed' && o.reason, 'identical_content');
    }
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0);
    assert.equal(suspicionRows(h)[0]?.status, 'open');
  });

  it('is confirmed by persistence over different feeds plus the JSON, amid continuing churn', async () => {
    const h = await openedAddition();
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      h.corroboration = () => Promise.resolve(jsonShowing(h, [...BASE, ...POISON, `churn-${i}.example.com`]));
      o = await h.sync(feed([...BASE, ...POISON, `churn-${i}.example.com`]));
    }
    assert.equal(o?.kind === 'activated' && o.generationKind, 'full');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 1);
    assert.equal((await h.checked('inj-0.example.com')).sources[0]?.state, 'checked');
    assert.equal(suspicionRows(h)[0]?.closed_reason, 'persisted_and_corroborated');
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'delisting_suspicion' && a.direction === 'addition' && a.event === 'confirmed'));
  });

  it('nothing is applied while it is unresolved, ordinary additions included', async () => {
    const h = await openedAddition();
    h.now += 2 * MINUTE;
    const o = await h.sync(feed([...BASE, ...POISON, 'ordinary-new.example.com']));
    assert.equal(o.kind, 'delisting_observed');
    assert.equal((await h.checked('ordinary-new.example.com')).matches.length, 0);
    assert.equal((await h.checked('base-1.example.com')).matches.length, 1, 'the trusted list stays in force');
    assert.equal((await h.checked('base-1.example.com')).sources[0]?.state, 'degraded');
  });

  it('is REFUTED when the additions vanish: the list returns to complete', async () => {
    const h = await openedAddition();
    h.now += 2 * MINUTE;
    const o = await h.sync(feed([...BASE, 'ordinary-new.example.com']));
    assert.equal(o.kind === 'activated' && o.generationKind, 'full');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0);
    assert.equal((await h.checked('ordinary-new.example.com')).matches.length, 1);
    assert.equal((await h.checked('base-1.example.com')).sources[0]?.state, 'checked');
    assert.equal(suspicionRows(h)[0]?.closed_reason, 'additions_vanished');
  });

  it('a TXT-only injection is CONTRADICTED by a JSON that does not list the entries', async () => {
    const h = await openedAddition();
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      h.corroboration = () => Promise.resolve(jsonShowing(h, BASE));
      o = await h.sync(feed([...BASE, ...POISON, `churn-${i}.example.com`]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.corroboration?.status, 'contradicted');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0);
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'delisting_suspicion' && a.event === 'contradicted'));
    // …and when the TXT drops them, it is refuted and the source is complete again.
    h.now += 2 * MINUTE;
    const back = await h.sync(feed(BASE));
    assert.equal(back.kind === 'activated' && back.generationKind, 'full');
    assert.equal((await h.checked('base-1.example.com')).sources[0]?.state, 'checked');
  });

  it('waits, without a timeout, while the JSON is unavailable, then confirms once it is usable', async () => {
    const h = await openedAddition();
    h.corroboration = null;
    let o;
    for (let i = 0; i < 4; i += 1) {
      h.now += 2 * MINUTE;
      o = await h.sync(feed([...BASE, ...POISON, `churn-${i}.example.com`]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.corroboration?.reason, 'json_unavailable');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0);
    h.now += 2 * MINUTE;
    h.corroboration = () => Promise.resolve(jsonShowing(h, [...BASE, ...POISON, 'churn-final.example.com']));
    const done = await h.sync(feed([...BASE, ...POISON, 'churn-final.example.com']));
    assert.equal(done.kind === 'activated' && done.generationKind, 'full');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 1);
  });

  it('InsertDates that predate the trusted list do not corroborate (the entries were not new)', async () => {
    const h = await openedAddition();
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      h.corroboration = () => Promise.resolve(jsonShowing(h, [...BASE, ...POISON], { insertedAt: T0 - DAY }));
      o = await h.sync(feed([...BASE, ...POISON, `churn-${i}.example.com`]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.corroboration?.reason, 'insufficient_corroboration');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0);
  });

  it('above the automatic ceiling it needs an operator, whatever the JSON says; acceptance applies nothing by itself', async () => {
    const h = await openedAddition();
    const gates = h.descriptor.gates;
    assert.ok(gates !== null);
    withGates(h, { delisting: { ...gates.delisting, maxAutoConfirmAdditionRatio: 0.5 } }); // 14 of 20 = 70%
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      h.corroboration = () => Promise.resolve(jsonShowing(h, [...BASE, ...POISON, `churn-${i}.example.com`]));
      o = await h.sync(feed([...BASE, ...POISON, `churn-${i}.example.com`]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.requiresOperator, true);
    assert.equal(h.corroborationRequests, 0);
    assert.equal(
      await acceptSuspectedDelisting(
        h.db,
        { suspicionId: openId(h), reviewer: 'project-owner', reason: 'announced by the source, verified', nowMs: h.now },
        AUTHORISED_REVIEWERS,
      ),
      'accepted',
    );
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0, 'acceptance applies nothing');
    h.now += 2 * MINUTE;
    const applied = await h.sync(feed([...BASE, ...POISON, 'churn-final.example.com']));
    assert.equal(applied.kind === 'activated' && applied.generationKind, 'full');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 1);
    assert.equal(suspicionRows(h)[0]?.closed_reason, 'operator_accepted');
  });

  it('a confirmed mass addition still quarantines high-impact entries for human review', async () => {
    const h = await Harness.create();
    h.watchlist = [{ domain: 'bank-x.example.com', citationUrl: 'https://example.com/statement', approvedBy: 'project-owner', approvedOn: '2026-11-25' }];
    const poison = [...hosts('inj', 13), 'login.bank-x.example.com'];
    await h.sync(feed(BASE));
    h.now += MINUTE;
    await h.sync(feed([...BASE, ...poison]));
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      const lines = [...BASE, ...poison, `churn-${i}.example.com`];
      h.corroboration = () => Promise.resolve(jsonShowing(h, lines));
      await h.sync(feed(lines));
    }
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 1, 'the ordinary additions went live');
    assert.equal((await h.checked('login.bank-x.example.com')).matches.length, 0, 'the high-impact one did not');
    const holds = h.db.peek<{ n: number }>('SELECT COUNT(*) AS n FROM held_listings')[0]?.n;
    assert.equal(holds, 1, 'it is waiting for human review');
  });

  it('yields to a mass removal: the addition suspicion is superseded and a delisting suspicion opens', async () => {
    const h = await openedAddition();
    h.now += 2 * MINUTE;
    const o = await h.sync(feed(BASE.slice(0, 8)));
    assert.equal(o.kind === 'activated' && o.generationKind, 'withheld');
    assert.deepEqual(
      suspicionRows(h).map((r) => [r.direction, r.status]),
      [['addition', 'superseded'], ['removal', 'open']],
    );
    assert.equal((await h.checked('base-15.example.com')).matches.length, 1, 'the trusted list stays in force');
  });

  it('a lost suspicion record is rebuilt: an unchanged file is judged again, not trusted', async () => {
    const h = await openedAddition();
    h.db.raw.exec('DELETE FROM suspicion_observations; DELETE FROM suspected_removals; DELETE FROM delisting_suspicions;');
    h.now += 2 * MINUTE;
    const o = await h.sync(feed([...BASE, ...POISON]));
    assert.equal(o.kind === 'activated' && o.generationKind, 'removals_only');
    assert.equal(suspicionRows(h).at(-1)?.status, 'open');
    assert.equal((await h.checked('inj-0.example.com')).matches.length, 0);
  });

  it('the observation record holds counts and hashes only', async () => {
    const h = await openedAddition();
    h.now += 2 * MINUTE;
    await h.sync(feed([...BASE, ...POISON, 'x.example.com']));
    const cols = h.db.peek<{ name: string }>('PRAGMA table_info(suspicion_observations)').map((c) => c.name);
    assert.deepEqual(cols, ['suspicion_id', 'at', 'content_sha256', 'reason', 'persisting', 'reappeared', 'corroboration']);
  });
});

// ── Isolation between sources ─────────────────────────────────────────────

describe('an unresolved suspicion stays inside its own source', () => {
  it('another approved source keeps answering normally while one is degraded', async () => {
    const a = await openedAddition();
    const b = await Harness.create();
    b.keyring = a.keyring;
    b.descriptor = { ...SYNTHETIC_DESCRIPTOR, id: 'synthetic-b' };
    b.licence = { ...SYNTHETIC_LICENCE, sourceId: 'synthetic-b' };
    b.now = a.now;
    await b.sync(feed(hosts('other', 10)));

    const result = await a.check('other-3.example.com', [a.source(), b.source()]);
    assert.equal(result.status, 200);
    if (result.status !== 200 || result.body.outcome !== 'checked') return;
    const byId = new Map(result.body.sources.map((s) => [s.sourceId, s]));
    assert.equal(byId.get('synthetic-feed')?.state, 'degraded');
    assert.equal(byId.get('synthetic-b')?.state, 'checked');
    assert.equal(result.body.matches.length, 1, "the other source's listing is reported");
    assert.equal(result.body.matches[0]?.sourceId, 'synthetic-b');
  });
});
