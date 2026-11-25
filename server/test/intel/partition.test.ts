// T523: the evaluation partition and seal, on a SYNTHETIC corpus.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import {
  defang,
  holdoutManifest,
  nearDuplicateKey,
  partition,
  refang,
  reportSplit,
  sealManifest,
  type CorpusItem,
} from '../../src/intel/eval/partition.ts';

const DAY = 24 * 60 * 60 * 1000;
const CUTOFF = Date.parse('2026-12-01T00:00:00Z');

function item(id: string, url: string, daysFromCutoff: number, extra: Partial<CorpusItem> = {}): CorpusItem {
  return {
    id,
    label: 'phishing',
    url,
    reportedAt: CUTOFF + daysFromCutoff * DAY,
    campaignId: null,
    sector: 'delivery',
    language: 'he',
    pathSpecific: false,
    ...extra,
  };
}

describe('grouping (no leakage across the split)', () => {
  it('a registrable domain never straddles the split: the whole group goes to development', () => {
    const r = partition(
      [item('a', 'https://x.evil.example.com/1', -2), item('b', 'https://y.evil.example.com/2', +3)],
      CUTOFF,
    );
    assert.equal(r.assignment.get('a'), 'development');
    assert.equal(r.assignment.get('b'), 'development');
  });

  it('a campaign joins different domains', () => {
    const r = partition(
      [
        item('a', 'https://one.example.com/', -1, { campaignId: 'post-fee-2026-11' }),
        item('b', 'https://two.example.net/', +5, { campaignId: 'post-fee-2026-11' }),
        item('c', 'https://three.example.org/', +5),
      ],
      CUTOFF,
    );
    assert.equal(r.assignment.get('b'), 'development');
    assert.equal(r.assignment.get('c'), 'holdout');
    assert.equal(r.groupOf.get('a'), r.groupOf.get('b'));
  });

  it('near-duplicates differ only in query, fragment or token-like segments', () => {
    assert.equal(
      nearDuplicateKey('https://pay.example.com/t/8f3a91c2e4b7/confirm?u=1#x'),
      nearDuplicateKey('https://pay.example.com/t/0b1c2d3e4f5a/Confirm?u=2'),
    );
    assert.notEqual(
      nearDuplicateKey('https://pay.example.com/confirm'),
      nearDuplicateKey('https://pay.example.com/cancel'),
    );
  });

  it('a private-suffix tenant is its own registrable domain', () => {
    const r = partition(
      [item('a', 'https://alice.github.io/', -1), item('b', 'https://bob.github.io/', +1)],
      CUTOFF,
    );
    assert.equal(r.assignment.get('a'), 'development');
    assert.equal(r.assignment.get('b'), 'holdout');
  });
});

describe('requirements and strata', () => {
  it('checks the per-split minimums and reports missing strata and the path-specific stratum', () => {
    const items: CorpusItem[] = [];
    for (let i = 0; i < 5; i += 1) {
      items.push(item(`d${i}`, `https://synthetic-d${i}.co.il/`, -10, { label: 'legitimate', sector: 'bank' }));
      items.push(item(`h${i}`, `https://synthetic-h${i}.co.il/`, +10, { pathSpecific: i === 0, language: 'ar' }));
    }
    const r = partition(items, CUTOFF);
    const report = reportSplit(items, r, { minLegitimate: 400, minPhishing: 100 });
    assert.equal(report.meetsRequirements, false);
    assert.deepEqual(report.counts.holdout, { phishing: 5, legitimate: 0 });
    assert.equal(report.pathSpecific.holdout, 1);
    assert.ok(report.missingStrata.includes('sector:bank only in development'));
    assert.ok(report.missingStrata.includes('language:ar only in holdout'));
  });

  it('passes when both splits meet the minimums', () => {
    const items: CorpusItem[] = [];
    for (const [split, offset] of [['d', -10], ['h', +10]] as const) {
      for (let i = 0; i < 400; i += 1) {
        items.push(item(`${split}l${i}`, `https://synthetic-${split}l${i}.co.il/`, offset, { label: 'legitimate' }));
      }
      for (let i = 0; i < 100; i += 1) items.push(item(`${split}p${i}`, `https://synthetic-${split}p${i}.org.il/`, offset));
    }
    const report = reportSplit(items, partition(items, CUTOFF));
    assert.equal(report.meetsRequirements, true);
  });
});

describe('the holdout seal', () => {
  it('is deterministic, order-independent, and changes if any item changes', async () => {
    const items = [item('b', 'https://b.example.com/', +1), item('a', 'https://a.example.com/', +2)];
    const seal1 = await sealManifest(holdoutManifest(items, partition(items, CUTOFF), CUTOFF));
    const seal2 = await sealManifest(holdoutManifest([...items].reverse(), partition([...items].reverse(), CUTOFF), CUTOFF));
    assert.equal(seal1, seal2);
    assert.match(seal1, /^[0-9a-f]{64}$/);
    const altered = [item('b', 'https://b.example.com/', +1), item('a', 'https://a.example.com/', +2, { label: 'legitimate' })];
    assert.notEqual(await sealManifest(holdoutManifest(altered, partition(altered, CUTOFF), CUTOFF)), seal1);
  });

  it('contains no URL — only ids, labels and groups', () => {
    const items = [item('a', 'https://secret-path.example.com/token/abc12345', +1)];
    const manifest = holdoutManifest(items, partition(items, CUTOFF), CUTOFF);
    assert.ok(!JSON.stringify(manifest).includes('secret-path'));
  });
});

describe('defanging (NFR-13)', () => {
  it('renders links non-clickable and round-trips', () => {
    const url = 'https://evil.example.com/a.b';
    assert.equal(defang(url), 'hxxps://evil[.]example[.]com/a[.]b');
    assert.equal(refang(defang(url)), url);
  });
});

describe('the sealed holdout stays closed until thresholds are frozen (G7)', () => {
  it('refuses without a frozen record, with a different seal, or without G7', async () => {
    const { holdoutAccess } = await import('../../src/intel/eval/partition.ts');
    const seal = 'a'.repeat(64);
    const frozen = { holdoutSealSha256: seal, thresholdsSha256: 'b'.repeat(64), frozenOn: '2027-01-01', g7ApprovedOn: null };
    assert.deepEqual(holdoutAccess(seal, null), { allowed: false, reason: 'thresholds_not_frozen' });
    assert.deepEqual(holdoutAccess('c'.repeat(64), frozen), { allowed: false, reason: 'seal_mismatch' });
    assert.deepEqual(holdoutAccess(seal, frozen), { allowed: false, reason: 'g7_not_approved' });
    assert.deepEqual(holdoutAccess(seal, { ...frozen, g7ApprovedOn: '2027-01-02' }), { allowed: true });
  });
});
