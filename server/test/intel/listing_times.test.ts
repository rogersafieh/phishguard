// Source listing timestamps: never fabricated, never confused with our
// download time. SYNTHETIC data only.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { ingestionLag, listedAtMap, parseListingJson, timeToListing, type Snapshot } from '../../src/intel/eval/listing_times.ts';
import { parseDomainList } from '../../src/intel/sources/domain_list.ts';
import { feed, Harness, SYNTHETIC_DESCRIPTOR } from './support/fixtures.ts';

const json = (rows: object[]) => new TextEncoder().encode(JSON.stringify(rows));
const row = (domain: string, insert: string | null, del: string | null = null) => ({
  DomainAddress: domain,
  InsertDate: insert,
  DeleteDate: del,
  RegisterPositionId: 1,
});
const T = (iso: string) => Date.parse(iso);

describe('listing timestamps from the source JSON', () => {
  it('parses per-entry InsertDate/DeleteDate with explicit offsets, and refuses to guess a zone', () => {
    const table = parseListingJson(json([
      row('a.example.com', '2026-11-25T10:00:00+01:00'),
      row('b.example.com', '2026-11-25T10:00:00'), // no offset: ambiguous
      row('c.example.com', null),
      row('d.example.com', '2026-05-01T00:00:00Z', '2026-06-01T00:00:00Z'),
    ]));
    assert.equal(table.byDomain.get('a.example.com')?.insertedAt, T('2026-11-25T09:00:00Z'));
    assert.equal(table.byDomain.get('b.example.com')?.insertedAt, null, 'a zone-less time is not guessed');
    assert.equal(table.byDomain.get('c.example.com')?.insertedAt, null);
    assert.equal(table.counts.unparseableDates, 1);
    assert.equal(table.counts.withDeleteDate, 1);
  });

  it('a domain listed, removed and listed again keeps its LATEST listing', () => {
    const table = parseListingJson(json([
      row('a.example.com', '2026-01-01T00:00:00Z', '2026-02-01T00:00:00Z'),
      row('a.example.com', '2026-09-01T00:00:00Z'),
    ]));
    assert.equal(table.byDomain.get('a.example.com')?.insertedAt, T('2026-09-01T00:00:00Z'));
    assert.equal(table.counts.duplicateDomains, 1);
  });

  it('the sync map holds only ACTIVE entries with a source time; nothing is filled in', () => {
    const table = parseListingJson(json([
      row('live.example.com', '2026-11-01T00:00:00Z'),
      row('gone.example.com', '2026-05-01T00:00:00Z', '2026-06-01T00:00:00Z'),
      row('untimed.example.com', null),
    ]));
    const map = listedAtMap(table, T('2026-11-25T00:00:00Z'));
    assert.deepEqual([...map.keys()], ['live.example.com']);
  });

  it('the parser stores the source time when given one, and NULL otherwise (never the download time)', () => {
    const bytes = new TextEncoder().encode('timed.example.com\nuntimed.example.com');
    const parsed = parseDomainList(bytes, {
      matchType: 'domain_and_subdomains', defaultCategory: null, maxLineLength: 300, maxEntries: 100,
      listedAt: new Map([['timed.example.com', T('2026-11-01T00:00:00Z')]]),
    });
    assert.equal(parsed.ok && parsed.entries.find((e) => e.value === 'timed.example.com')?.listedAt, T('2026-11-01T00:00:00Z'));
    assert.equal(parsed.ok && parsed.entries.find((e) => e.value === 'untimed.example.com')?.listedAt, null);
  });

  it('a sync serves the source listing time, and null where the source gave none', async () => {
    const h = await Harness.create();
    const descriptor = { ...SYNTHETIC_DESCRIPTOR, defaultCategory: null };
    h.descriptor = descriptor;
    const listedAt = new Map([['timed.example.com', T('2026-11-20T08:00:00Z')]]);
    const fetched = feed(['timed.example.com', 'untimed.example.com']);
    const { runSync } = await import('../../src/intel/sync/run.ts');
    const outcome = await runSync({
      db: h.db, descriptor, licence: h.licence, use: 'synthetic_test', fetchFeed: async () => fetched, keyring: h.keyring,
      now: () => h.now, leaseTtlMs: h.leaseTtlMs, alerts: h.alerts, listedAt,
    });
    assert.equal(outcome.kind, 'activated');
    const timed = await h.check('timed.example.com');
    const untimed = await h.check('untimed.example.com');
    if (timed.status !== 200 || timed.body.outcome !== 'checked' || untimed.status !== 200 || untimed.body.outcome !== 'checked') assert.fail('expected checked');
    assert.equal(timed.body.matches[0]?.sourceListedAt, '2026-11-20T08:00:00.000Z');
    assert.equal(untimed.body.matches[0]?.sourceListedAt, null);
  });
});

describe('time to listing, from independent observations', () => {
  const table = parseListingJson(json([
    row('later.example.com', '2026-11-20T12:00:00Z'),
    row('earlier.example.com', '2026-11-20T08:00:00Z'),
    row('untimed.example.com', null),
  ]));
  const t0 = T('2026-11-20T10:00:00Z');

  it('reports latency after observation, lead before it, and the honest "not in snapshot"', () => {
    assert.deepEqual(timeToListing('later.example.com', t0, table), { status: 'listed_after_observation', latencyMs: 2 * 3600_000 });
    assert.deepEqual(timeToListing('earlier.example.com', t0, table), { status: 'listed_before_observation', leadMs: 2 * 3600_000 });
    assert.deepEqual(timeToListing('absent.example.com', t0, table), { status: 'not_in_snapshot' });
    assert.deepEqual(timeToListing('untimed.example.com', t0, table), { status: 'listed_without_source_time' });
  });

  it('an unknown observation time yields no latency at all', () => {
    assert.deepEqual(timeToListing('later.example.com', null, table), { status: 'observation_time_unknown' });
  });
});

describe('our ingestion lag is not the source latency', () => {
  it('measures first sight minus InsertDate, excluding entries already in the first snapshot', () => {
    const table = parseListingJson(json([
      row('old.example.com', '2026-11-01T00:00:00Z'),
      row('new1.example.com', '2026-11-25T10:10:00Z'),
      row('new2.example.com', '2026-11-25T10:20:00Z'),
      row('new3.example.com', null),
      row('early.example.com', '2026-11-25T12:00:00Z'), // inserted AFTER our first sight: clock/regeneration anomaly
    ]));
    const snaps: Snapshot[] = [
      { at: T('2026-11-25T10:00:00Z'), entries: new Set(['old.example.com']) },
      { at: T('2026-11-25T10:30:00Z'), entries: new Set(['old.example.com', 'new1.example.com', 'new2.example.com', 'new3.example.com', 'early.example.com']) },
    ];
    const r = ingestionLag(snaps, table);
    assert.equal(r.entriesFirstSeenAfterTheFirstSnapshot, 4);
    assert.equal(r.withSourceInsertDate, 3);
    assert.equal(r.withoutSourceInsertDate, 1);
    assert.equal(r.firstSightBeforeSourceInsertDate, 1);
    assert.deepEqual(r.lagMinutes, { n: 2, min: 10, p50: 20, p90: 20, max: 20 });
  });
});
