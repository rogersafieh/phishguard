// Confirming a suspected mass delisting: persistence plus JSON corroboration
// (plan §4.7.2; owner, 2026-11-25, round 10). SYNTHETIC data only.
//
// Every fault the owner named has a test here: continuing legitimate churn,
// explicit DeleteDate versus absence, TXT/JSON publication-time differences,
// expired indicators, stale / frozen / unavailable JSON, persistent
// truncation, and corruption shared by both formats.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { AUTHORISED_REVIEWERS } from '../../src/intel/review/decisions.ts';
import {
  assessObservation,
  evaluateCorroboration,
  PROVISIONAL_DELISTING_CONFIRMATION as POLICY,
  type CorroborationInput,
  type ObservationInput,
} from '../../src/intel/sync/delisting.ts';
import { acceptSuspectedDelisting } from '../../src/intel/sync/suspicion.ts';
import { feed, Harness, HOUR, hosts, jsonOf, MINUTE, T0 } from './support/fixtures.ts';

const T = POLICY.corroboration;

// ── Pure: one observation ────────────────────────────────────────────────

function observation(overrides: Partial<ObservationInput> = {}): ObservationInput {
  const suspected = hosts('s', 100);
  return {
    suspected,
    feed: new Set(hosts('t', 200)),
    otherRemovals: 0,
    trustedEntryCount: 300,
    fetchedAt: T0 + HOUR,
    publishedAt: null,
    contentSha256: 'feed-new',
    seenShas: new Set(['feed-old']),
    lastCountedAt: T0,
    lastCountedPublishedAt: null,
    maxRemovalRatio: 0.3,
    config: POLICY,
    ...overrides,
  };
}

describe('assessObservation: does this feed count as one more observation?', () => {
  it('counts a new, later feed in which every suspected removal persists', () => {
    const a = assessObservation(observation());
    assert.equal(a.reason, 'counted');
    assert.equal(a.persisting, 100);
    assert.equal(a.persistenceRatio, 1);
  });

  it('never counts content it has already seen, however often it repeats (a frozen source)', () => {
    assert.equal(assessObservation(observation({ contentSha256: 'feed-old' })).reason, 'identical_content');
  });

  it('denominator is the suspected set: 1 of 100 back still counts (99%), 2 of 100 back refutes', () => {
    const one = new Set([...hosts('t', 200), 's-0.example.com']);
    assert.equal(assessObservation(observation({ feed: one })).reason, 'counted');
    const two = new Set([...hosts('t', 200), 's-0.example.com', 's-1.example.com']);
    const refuted = assessObservation(observation({ feed: two }));
    assert.equal(refuted.reason, 'refuted');
    assert.equal(refuted.reappeared, 2);
  });

  it('a refutation is decisive even when the feed arrives too soon', () => {
    const back = new Set([...hosts('t', 200), ...hosts('s', 100)]);
    assert.equal(assessObservation(observation({ feed: back, fetchedAt: T0 + 1 })).reason, 'refuted');
  });

  it('requires the minimum spacing after the previous counted observation (or the opening)', () => {
    const early = observation({ fetchedAt: T0 + POLICY.minObservationIntervalMs - 1 });
    assert.equal(assessObservation(early).reason, 'too_soon');
    assert.equal(assessObservation(observation({ fetchedAt: T0 + POLICY.minObservationIntervalMs })).reason, 'counted');
  });

  it('requires a newer source publication time when the feed states one', () => {
    const stale = observation({ publishedAt: T0, lastCountedPublishedAt: T0 });
    assert.equal(assessObservation(stale).reason, 'not_newer');
    assert.equal(assessObservation(observation({ publishedAt: T0 + 1, lastCountedPublishedAt: T0 })).reason, 'counted');
  });

  it('does not count a feed that removes a further mass of entries outside the suspected set', () => {
    assert.equal(assessObservation(observation({ otherRemovals: 91 })).reason, 'additional_mass_removal');
    assert.equal(assessObservation(observation({ otherRemovals: 5 })).reason, 'counted', 'ordinary churn is fine');
  });
});

// ── Pure: corroboration by the JSON ──────────────────────────────────────

const OPENED = T0;
const OBSERVED = T0 + 90 * MINUTE;

function corroboration(
  json: CorroborationInput['json'],
  overrides: Partial<CorroborationInput> = {},
): ReturnType<typeof evaluateCorroboration> {
  return evaluateCorroboration({
    json,
    suspected: hosts('s', 100),
    stable: hosts('t', 200),
    openedAt: OPENED,
    trustedFetchedAt: OPENED - 30 * MINUTE,
    observedAt: OBSERVED,
    previousJsonSha: null,
    previousJsonPublishedAt: null,
    thresholds: T,
    ...overrides,
  });
}

const publishedJson = (active: readonly string[], deleted?: ReadonlyMap<string, number>, extra: { publishedAt?: number | null; fetchedAt?: number; tag?: string } = {}) =>
  jsonOf(active, {
    publishedAt: extra.publishedAt === undefined ? OBSERVED - 5 * MINUTE : extra.publishedAt,
    fetchedAt: extra.fetchedAt ?? OBSERVED,
    ...(deleted === undefined ? {} : { deleted }),
    ...(extra.tag === undefined ? {} : { tag: extra.tag }),
  });

const deletedAt = (values: readonly string[], at: number) => new Map(values.map((v) => [v, at] as const));

describe('evaluateCorroboration: does the JSON agree that the entries were removed?', () => {
  it('corroborates by ABSENCE from a complete JSON (expired and purged records)', () => {
    const r = corroboration(publishedJson(hosts('t', 200)));
    assert.equal(r.status, 'corroborated');
    assert.equal(r.counts.absent, 100);
    assert.equal(r.counts.explicitDelete, 0);
  });

  it('corroborates by an explicit DeleteDate, and counts it apart from absence', () => {
    const r = corroboration(publishedJson(hosts('t', 200), deletedAt(hosts('s', 60), OPENED - 10 * MINUTE)));
    assert.equal(r.status, 'corroborated');
    assert.equal(r.counts.explicitDelete, 60);
    assert.equal(r.counts.absent, 40);
  });

  it('tolerates the TXT/JSON publication-time difference: 1 of 100 still active passes, 2 contradict', () => {
    assert.equal(corroboration(publishedJson([...hosts('t', 200), 's-0.example.com'])).status, 'corroborated');
    const r = corroboration(publishedJson([...hosts('t', 200), 's-0.example.com', 's-1.example.com']));
    assert.equal(r.status, 'contradicted');
    assert.equal(r.reason, 'json_contradicts_txt');
  });

  it('a DeleteDate in the future is a scheduled removal: the entry is still active', () => {
    const r = corroboration(publishedJson(hosts('t', 200), deletedAt(hosts('s', 100), OBSERVED + 2 * HOUR)));
    assert.equal(r.status, 'contradicted');
    assert.equal(r.counts.stillActive, 100);
  });

  it('a DeleteDate that the TXT contradicts is not evidence (earlier than our trusted sight, or than its InsertDate)', () => {
    const tooEarly = deletedAt(hosts('s', 100), OPENED - 30 * MINUTE - T.txtJsonSkewMs - 1);
    const r = corroboration(publishedJson(hosts('t', 200), tooEarly));
    assert.equal(r.status, 'incomplete');
    assert.equal(r.reason, 'insufficient_corroboration');
    assert.equal(r.counts.inconsistentDates, 100);
  });

  it('absence from a TRUNCATED JSON proves nothing: completeness is checked on the stable entries', () => {
    const r = corroboration(publishedJson(hosts('t', 100)));
    assert.equal(r.status, 'incomplete');
    assert.equal(r.reason, 'json_incomplete');
    assert.equal(r.counts.stable, 200);
    assert.equal(r.counts.stableActiveInJson, 100);
  });

  it('is incomplete when the JSON is unavailable, undated, future-dated, older than the suspicion, stale or not contemporaneous', () => {
    assert.equal(corroboration(null).reason, 'json_unavailable');
    assert.equal(corroboration(publishedJson(hosts('t', 200), undefined, { publishedAt: null })).reason, 'json_undated');
    assert.equal(corroboration(publishedJson(hosts('t', 200), undefined, { publishedAt: OBSERVED + T.clockSkewMs + 1 })).reason, 'json_future_dated');
    assert.equal(corroboration(publishedJson(hosts('t', 200), undefined, { publishedAt: OPENED })).reason, 'json_predates_suspicion');
    const old = publishedJson(hosts('t', 200), undefined, { publishedAt: OPENED + 1, fetchedAt: OPENED + 1 + T.maxJsonAgeMs + 1 });
    assert.equal(corroboration(old, { observedAt: old.fetchedAt }).reason, 'json_stale');
    const far = publishedJson(hosts('t', 200), undefined, { fetchedAt: OBSERVED + T.maxSnapshotGapMs + 1, publishedAt: OBSERVED + T.maxSnapshotGapMs });
    assert.equal(corroboration(far).reason, 'json_not_contemporaneous');
  });

  it('a FROZEN JSON (same content, no newer publication) does not count twice; a newer one does', () => {
    const json = publishedJson(hosts('t', 200), undefined, { tag: 'json-a' });
    const frozen = corroboration(json, { previousJsonSha: 'json-a', previousJsonPublishedAt: json.publishedAt });
    assert.equal(frozen.reason, 'json_frozen');
    const newer = corroboration(json, { previousJsonSha: 'json-a', previousJsonPublishedAt: (json.publishedAt ?? 0) - 1 });
    assert.equal(newer.status, 'corroborated');
  });

  it('CANNOT detect a fault upstream of both formats: a consistently truncated pair corroborates itself', () => {
    // Recorded, not hidden: this is why a large delisting needs an operator
    // (maxAutoConfirmRemovalRatio), and why the format is "independent in
    // format, not in origin".
    const r = corroboration(publishedJson(hosts('t', 200)));
    assert.equal(r.status, 'corroborated');
  });
});

// ── The sync: a suspected mass delisting end to end ──────────────────────

const TRUSTED = hosts('p', 100);
const KEPT = TRUSTED.slice(0, 60);
const SUSPECTED = TRUSTED.slice(60); // 40% > R (30%)

async function opened(list: readonly string[] = KEPT) {
  const h = await Harness.create();
  await h.sync(feed(TRUSTED));
  h.now += 2 * MINUTE;
  const first = await h.sync(feed(list));
  assert.equal(first.kind === 'activated' && first.generationKind, 'withheld');
  return h;
}

const completeJson = (h: Harness, active: readonly string[]) =>
  jsonOf(active, { publishedAt: h.now - MINUTE, fetchedAt: h.now, tag: `json-${h.now}` });

const suspicionRow = (h: Harness) =>
  h.db.peek<{ status: string; closed_reason: string | null; counted_observations: number; last_corroboration: string | null }>(
    'SELECT status, closed_reason, counted_observations, last_corroboration FROM delisting_suspicions ORDER BY suspicion_id DESC',
  )[0];

describe('runSync: a suspected mass delisting keeps the last trusted generation until confirmed', () => {
  it('a genuine delisting, amid continuing legitimate churn, applies after K persisting feeds and corroboration', async () => {
    const h = await opened();
    const trustedGen = h.activeGen();
    h.corroboration = () => Promise.resolve(completeJson(h, [...KEPT.slice(1), 'churn-0.example.com', 'churn-1.example.com', 'churn-2.example.com']));
    const outcomes = [];
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      // Each feed differs: new listings arrive, and p-0 is legitimately delisted.
      outcomes.push(await h.sync(feed([...KEPT.slice(1), ...hosts('churn', i + 1)])));
      if (i < 2) {
        assert.equal(h.activeGen(), trustedGen, 'the last trusted generation stays active');
        assert.equal((await h.checked('p-70.example.com')).matches.length, 1);
        assert.equal((await h.checked('p-70.example.com')).sources[0]?.state, 'degraded');
      }
    }
    assert.deepEqual(outcomes.slice(0, 2).map((o) => o.kind === 'delisting_observed' && o.countedObservations), [1, 2]);
    assert.equal(h.corroborationRequests, 1, 'the JSON is fetched only once K is reached');
    const applied = outcomes[2];
    assert.equal(applied?.kind === 'activated' && applied.generationKind, 'full');
    assert.equal(applied?.kind === 'activated' && applied.removed, 41, '40 suspected + the legitimate p-0');
    assert.equal(applied?.kind === 'activated' && applied.added, 3, 'additions held back meanwhile now apply');
    assert.equal((await h.checked('p-70.example.com')).matches.length, 0);
    assert.equal((await h.checked('p-0.example.com')).matches.length, 0);
    assert.equal((await h.checked('churn-2.example.com')).matches.length, 1);
    assert.equal((await h.checked('p-1.example.com')).sources[0]?.state, 'checked');
    assert.equal(suspicionRow(h)?.status, 'confirmed');
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'delisting_suspicion' && a.event === 'confirmed'));
  });

  it('a FROZEN source serving the same cut-off file is never confirmed, and never spends a JSON download', async () => {
    const h = await opened();
    h.corroboration = () => Promise.resolve(completeJson(h, KEPT));
    for (let i = 0; i < 10; i += 1) {
      h.now += 31 * MINUTE;
      const o = await h.sync(feed(KEPT));
      assert.equal(o.kind === 'delisting_observed' && o.reason, 'identical_content');
    }
    assert.equal(h.corroborationRequests, 0);
    assert.equal((await h.checked('p-99.example.com')).matches.length, 1);
    assert.equal(suspicionRow(h)?.counted_observations, 0);
  });

  it('PERSISTENT truncation of a regenerating list is contradicted by the JSON, then refuted by a complete list', async () => {
    const h = await opened();
    // The JSON still lists the dropped entries as active: the TXT is the faulty one.
    h.corroboration = () => Promise.resolve(completeJson(h, TRUSTED));
    let last;
    for (let i = 0; i < 5; i += 1) {
      h.now += 2 * MINUTE;
      last = await h.sync(feed([...KEPT, ...hosts(`churn${i}`, 1)]));
    }
    assert.equal(last?.kind === 'delisting_observed' && last.corroboration?.status, 'contradicted');
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'delisting_suspicion' && a.event === 'contradicted'));
    assert.equal((await h.checked('p-99.example.com')).matches.length, 1, 'nothing was applied');

    h.now += 2 * MINUTE;
    const restored = await h.sync(feed([...TRUSTED, 'new-0.example.com']));
    assert.equal(restored.kind === 'activated' && restored.generationKind, 'full');
    assert.equal(suspicionRow(h)?.status, 'refuted');
    assert.equal((await h.checked('p-99.example.com')).sources[0]?.state, 'checked');
    assert.equal((await h.checked('new-0.example.com')).matches.length, 1);
  });

  it('an UNAVAILABLE JSON keeps the change withheld; a usable one later confirms it', async () => {
    const h = await opened();
    h.corroboration = () => Promise.reject(new Error('download refused by the cadence gate'));
    for (let i = 0; i < 4; i += 1) {
      h.now += 2 * MINUTE;
      const o = await h.sync(feed([...KEPT, ...hosts(`c${i}`, 1)]));
      if (i >= 2) assert.equal(o.kind === 'delisting_observed' && o.corroboration?.reason, 'json_unavailable');
    }
    assert.equal((await h.checked('p-99.example.com')).matches.length, 1);
    h.corroboration = () => Promise.resolve(completeJson(h, KEPT));
    h.now += 2 * MINUTE;
    const o = await h.sync(feed([...KEPT, 'c-final.example.com']));
    assert.equal(o.kind === 'activated' && o.generationKind, 'full');
    assert.equal((await h.checked('p-99.example.com')).matches.length, 0);
  });

  it('a JSON published before the suspicion opened does not corroborate it (stale relative to the removal)', async () => {
    const h = await opened();
    const openedAt = h.now;
    h.corroboration = () => Promise.resolve(jsonOf(KEPT, { publishedAt: openedAt - MINUTE, fetchedAt: h.now }));
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      o = await h.sync(feed([...KEPT, ...hosts(`c${i}`, 1)]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.corroboration?.reason, 'json_predates_suspicion');
    assert.equal((await h.checked('p-99.example.com')).matches.length, 1);
  });

  it('ignores feeds that arrive too soon, and feeds that remove a further mass of entries', async () => {
    const h = await opened();
    h.now += 30_000;
    const soon = await h.sync(feed([...KEPT, 'a.example.com']));
    assert.equal(soon.kind === 'delisting_observed' && soon.reason, 'too_soon');
    h.now += 2 * MINUTE;
    const worse = await h.sync(feed(KEPT.slice(0, 20)));
    assert.equal(worse.kind === 'delisting_observed' && worse.reason, 'additional_mass_removal');
    assert.equal(suspicionRow(h)?.counted_observations, 0);
    assert.equal((await h.checked('p-30.example.com')).matches.length, 1, 'nothing from either was applied');
  });

  it('SHARED-ORIGIN corruption above the automatic ceiling needs an operator, even when the JSON agrees', async () => {
    const small = hosts('p', 40); // 60% removed > maxAutoConfirmRemovalRatio (50%)
    const h = await opened(small);
    h.corroboration = () => Promise.resolve(completeJson(h, small));
    let o;
    for (let i = 0; i < 4; i += 1) {
      h.now += 2 * MINUTE;
      o = await h.sync(feed([...small, ...hosts(`c${i}`, 1)]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.requiresOperator, true);
    assert.equal(h.corroborationRequests, 0, 'no JSON can settle it');
    assert.equal((await h.checked('p-90.example.com')).matches.length, 1);
    assert.ok(h.alerts.alerts.some((a) => a.kind === 'delisting_suspicion' && a.event === 'requires_operator'));

    // Recovery: an authorised reviewer records why the delisting is genuine.
    const id = h.db.peek<{ suspicion_id: number }>("SELECT suspicion_id FROM delisting_suspicions WHERE status = 'open'")[0]?.suspicion_id ?? -1;
    const input = { suspicionId: id, reviewer: 'someone-else', reason: 'source notice', nowMs: h.now };
    assert.equal(await acceptSuspectedDelisting(h.db, input, AUTHORISED_REVIEWERS), 'unauthorised_reviewer');
    assert.equal(await acceptSuspectedDelisting(h.db, { ...input, reviewer: 'project-owner', reason: ' ' }, AUTHORISED_REVIEWERS), 'reason_required');
    assert.equal(await acceptSuspectedDelisting(h.db, { ...input, reviewer: 'project-owner' }, AUTHORISED_REVIEWERS), 'accepted');
    assert.equal((await h.checked('p-90.example.com')).matches.length, 1, 'acceptance itself applies nothing');

    // It still applies only on a feed in which the removals persist.
    h.now += 2 * MINUTE;
    const applied = await h.sync(feed([...small, 'c-final.example.com']));
    assert.equal(applied.kind === 'activated' && applied.generationKind, 'full');
    assert.equal((await h.checked('p-90.example.com')).matches.length, 0);
    assert.equal(suspicionRow(h)?.closed_reason, 'operator_accepted');
  });

  it('with the PROVISIONAL ceiling (10%), a 40% delisting both formats agree on still needs an operator', async () => {
    const h = await opened();
    const gates = h.descriptor.gates;
    assert.ok(gates !== null);
    h.descriptor = { ...h.descriptor, gates: { ...gates, delisting: { ...gates.delisting, maxAutoConfirmRemovalRatio: POLICY.maxAutoConfirmRemovalRatio } } };
    h.corroboration = () => Promise.resolve(completeJson(h, KEPT)); // a JSON cut at the same point
    let o;
    for (let i = 0; i < 3; i += 1) {
      h.now += 2 * MINUTE;
      o = await h.sync(feed([...KEPT, ...hosts(`c${i}`, 1)]));
    }
    assert.equal(o?.kind === 'delisting_observed' && o.requiresOperator, true);
    assert.equal((await h.checked('p-99.example.com')).matches.length, 1);
  });

  it('an operator acceptance cannot override a refutation: entries that come back stay', async () => {
    const h = await opened(hosts('p', 40));
    const id = h.db.peek<{ suspicion_id: number }>("SELECT suspicion_id FROM delisting_suspicions WHERE status = 'open'")[0]?.suspicion_id ?? -1;
    await acceptSuspectedDelisting(h.db, { suspicionId: id, reviewer: 'project-owner', reason: 'mistaken', nowMs: h.now }, AUTHORISED_REVIEWERS);
    h.now += 2 * MINUTE;
    const back = await h.sync(feed(TRUSTED));
    assert.equal(back.kind === 'activated' && back.removed, 0, 'the trusted list came back: nothing is removed');
    assert.equal(suspicionRow(h)?.status, 'refuted');
    assert.equal((await h.checked('p-90.example.com')).sources[0]?.state, 'checked');
  });

  it('lost bookkeeping never applies a delisting: the next feed re-opens the suspicion', async () => {
    const h = await opened();
    h.db.raw.exec('DELETE FROM suspicion_observations; DELETE FROM suspected_removals; DELETE FROM delisting_suspicions;');
    h.now += 2 * MINUTE;
    const again = await h.sync(feed(KEPT));
    assert.equal(again.kind === 'activated' && again.generationKind, 'withheld');
    assert.equal((await h.checked('p-99.example.com')).matches.length, 1);
    assert.equal(suspicionRow(h)?.status, 'open');
  });

  it('records observations as counts only: no listed value leaves the suspected set', async () => {
    const h = await opened();
    const columns = h.db.peek<{ name: string }>('PRAGMA table_info(suspicion_observations)').map((c) => c.name);
    assert.deepEqual(columns, ['suspicion_id', 'at', 'content_sha256', 'reason', 'persisting', 'reappeared', 'corroboration']);
  });
});
