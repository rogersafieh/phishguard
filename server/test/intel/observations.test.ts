// Longitudinal observation tooling: counts only, nothing extrapolated, gated
// download only. SYNTHETIC snapshots.

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import type { Snapshot } from '../../src/intel/eval/listing_times.ts';
import { analyse, intervalStats, MIN_SPAN_FOR_THRESHOLDS_MS } from '../../staging/eval/analyse_observations.ts';
import { diffCounts, entriesOf, MIN_OBSERVATION_INTERVAL_MS, observationRecord } from '../../staging/eval/observe_feed.ts';

const SERVER = fileURLToPath(new URL('../../', import.meta.url));
const code = (rel: string) => readFileSync(join(SERVER, rel), 'utf8').replace(/\/\/.*$/gm, '');
const snap = (at: string, values: string[]): Snapshot => ({ at: Date.parse(at), entries: new Set(values) });

describe('observation records', () => {
  it('count adds and removals between snapshots, and the first snapshot has no previous', () => {
    assert.deepEqual(diffCounts(null, new Set(['a', 'b'])), { entries: 2, added: 0, removed: 0 });
    assert.deepEqual(diffCounts(new Set(['a', 'b', 'c']), new Set(['b', 'c', 'd', 'e'])), { entries: 4, added: 2, removed: 1 });
    assert.equal(entriesOf(new TextEncoder().encode('# c\nA\n\n  b \n')).size, 2);
  });

  it('carry only allow-listed fields: a listed value can never reach the log', () => {
    const r = observationRecord({ at: 'x', entries: 5, addedSincePrevious: 1, domain: 'evil.example.com', sample: ['evil.example.com'], file: '/p' });
    assert.deepEqual(Object.keys(r).sort(), ['addedSincePrevious', 'at', 'entries']);
  });

  it('is gated: the only network path is the gated downloader, at least 30 minutes apart', () => {
    assert.equal(MIN_OBSERVATION_INTERVAL_MS, 30 * 60 * 1000);
    for (const rel of ['staging/eval/observe_feed.ts', 'staging/eval/analyse_observations.ts']) {
      assert.doesNotMatch(code(rel), /\bfetch\s*\(|node:dns|node:net|node:http|lookup\(/, rel);
    }
    assert.match(code('staging/eval/observe_feed.ts'), /import \{[^}]*download[^}]*\} from '\.\/download_cert_pl\.ts'/);
  });
});

describe('observation analysis', () => {
  const snaps = [
    snap('2026-11-25T10:00:00Z', ['a', 'b', 'c', 'd']),
    snap('2026-11-25T11:00:00Z', ['a', 'b', 'c', 'e']),
    snap('2026-11-25T11:00:00Z'.replace('11:00', '11:30'), ['a', 'b', 'c', 'e']),
  ];

  it('reports per-interval figures beside the span', () => {
    const stats = intervalStats(snaps);
    assert.deepEqual(stats.map((s) => [s.added, s.removed, s.changed]), [[1, 1, true], [0, 0, false]]);
    const r = analyse(snaps, null) as Record<string, any>;
    assert.equal(r.intervals, 2);
    assert.equal(r.intervalsWithAnyChange, 1);
    assert.equal(r.observedSpanHours, 1.5);
  });

  it('proposes NO thresholds from a short window, and says why', () => {
    const r = analyse(snaps, null) as Record<string, any>;
    assert.equal(r.provisionalThresholds.status, 'NOT PROPOSED');
    assert.match(r.provisionalThresholds.reason, /below the 7 days/);
    assert.ok(!JSON.stringify(r).match(/perDay|daily|per day/i) || /No daily or monthly rate/.test(r.note), 'no daily rate is derived');
  });

  it('proposes PROVISIONAL thresholds only once the span reaches seven days, labelled for G7', () => {
    const week = [snap('2026-11-01T00:00:00Z', ['a', 'b', 'c', 'd']), snap(new Date(Date.parse('2026-11-01T00:00:00Z') + MIN_SPAN_FOR_THRESHOLDS_MS).toISOString(), ['a', 'b', 'c', 'e'])];
    const r = analyse(week, null) as Record<string, any>;
    assert.match(r.provisionalThresholds.status, /PROVISIONAL/);
    assert.equal(r.provisionalThresholds.worstObservedRemovedFraction, 0.25);
  });
});
