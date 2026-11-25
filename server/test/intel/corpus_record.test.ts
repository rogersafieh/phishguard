// T522 record schema: provenance, forbidden channels, defanging, undated items,
// honest feasibility. SYNTHETIC records only (reserved example.* names).

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import { corpusStats, feasibility, hostnameOf, isDefanged, validateRecord, type CorpusRecord } from '../../src/intel/eval/corpus_record.ts';
import { HOLDOUT_REQUIREMENTS } from '../../src/intel/eval/partition.ts';

const base: CorpusRecord = {
  id: 'i-1',
  label: 'phishing',
  labelStatus: 'single_source',
  labelConfidence: 'medium',
  labelChannel: 'vendor_or_press_citing_official_warning',
  defangedUrl: 'hxxps://parcel-example[.]example[.]com/track',
  observedAt: '2026-03-10',
  observedAtPrecision: 'day',
  campaignId: 'c-synthetic-1',
  brand: 'Synthetic Post',
  sector: 'delivery',
  language: 'he',
  channel: 'sms',
  pathSpecific: false,
  citation: { publisher: 'Synthetic Press', url: 'https://press.example.com/a', publishedAt: '2026-03-10', retrievedAt: '2026-11-25' },
  licenceNote: 'Indicator and citation only; no article text copied.',
  notes: 'synthetic',
};
const problems = (r: Partial<CorpusRecord>) => validateRecord({ ...base, ...r }).map((p) => p.problem);

describe('corpus records (T522)', () => {
  it('accepts a well-formed, defanged, cited, dated phishing record', () => {
    assert.deepEqual(problems({}), []);
  });

  it('refuses a clickable link, and recognises defanged forms', () => {
    assert.ok(problems({ defangedUrl: 'https://evil.example.com/x' }).some((p) => /not defanged/.test(p)));
    assert.ok(problems({ defangedUrl: 'hxxps://evil.example.com' }).some((p) => /not defanged/.test(p)), 'dots must be bracketed too');
    assert.equal(isDefanged('hxxp://a[.]example[.]com'), true);
    assert.equal(hostnameOf('hxxps://A[.]Example[.]com/path?x=1'), 'a.example.com');
  });

  it('never accepts a feed under evaluation, or any §3.2 source, as a label channel', () => {
    for (const channel of ['cert_pl_warning_list', 'any_feed_under_evaluation', 'rdap', 'ai_analysis', 'tranco']) {
      assert.ok(problems({ labelChannel: channel as never }).length > 0, channel);
    }
  });

  it('a CrUX origin is only a candidate with no confidence, never a phishing label', () => {
    const crux = { label: 'legitimate', labelChannel: 'crux_origin_candidate', labelStatus: 'candidate', labelConfidence: 'unannotated' } as const;
    assert.deepEqual(problems(crux), []);
    assert.ok(problems({ ...crux, labelStatus: 'single_source' }).some((p) => /only ever a candidate/.test(p)));
    assert.ok(problems({ ...crux, label: 'phishing' }).length > 0);
  });

  it('needs provenance: publisher, https URL, retrieval date, licence note, campaign', () => {
    assert.ok(problems({ citation: { ...base.citation, publisher: ' ' } }).length > 0);
    assert.ok(problems({ citation: { ...base.citation, url: 'http://x.example.com' } }).length > 0);
    assert.ok(problems({ citation: { ...base.citation, retrievedAt: 'yesterday' } }).length > 0);
    assert.ok(problems({ licenceNote: '' }).length > 0);
    assert.ok(problems({ campaignId: '' }).length > 0);
  });

  it('an unknown observation time is recorded as unknown, and cannot be filled in from the retrieval date', () => {
    assert.deepEqual(problems({ observedAt: null, observedAtPrecision: 'unknown' }), []);
    assert.ok(problems({ observedAt: null, observedAtPrecision: 'day' }).length > 0);
    assert.ok(problems({ observedAt: '2026-11-25', citation: { ...base.citation, publishedAt: null } }).some((p) => /retrieval date is not the observation time/.test(p)));
  });

  it('statistics separate path-specific, undated and candidate items from usable labels', () => {
    const records: CorpusRecord[] = [
      base,
      { ...base, id: 'i-2', pathSpecific: true, campaignId: 'c-2' },
      { ...base, id: 'i-3', observedAt: null, observedAtPrecision: 'unknown', campaignId: 'c-3' },
      { ...base, id: 'i-4', label: 'legitimate', labelChannel: 'crux_origin_candidate', labelStatus: 'candidate', labelConfidence: 'unannotated' },
    ];
    const s = corpusStats(records);
    assert.equal(s.total, 4);
    assert.equal(s.hostnameLevelPhishing, 2);
    assert.equal(s.pathSpecific, 1);
    assert.equal(s.undated, 1);
    assert.equal(s.legitimateCandidates, 1);
    assert.equal(s.confirmedLegitimate, 0);
    assert.equal(s.campaigns, 3);
  });

  it('reports the shortfall against the sealed holdout minimums instead of pretending', () => {
    const f = feasibility(corpusStats([base]), HOLDOUT_REQUIREMENTS);
    assert.equal(f.feasible, false);
    assert.equal(f.phishingShortfall, HOLDOUT_REQUIREMENTS.minPhishing * 2 - 1);
    assert.equal(f.legitimateShortfallConfirmed, HOLDOUT_REQUIREMENTS.minLegitimate * 2);
  });

  it('is evaluation tooling: not imported by any Worker, sync or lookup code, and makes no request', () => {
    const src = readFileSync(fileURLToPath(new URL('../../src/intel/eval/corpus_record.ts', import.meta.url)), 'utf8').replace(/\/\/.*$/gm, '');
    assert.doesNotMatch(src, /\bfetch\s*\(|node:dns|node:net|node:http|XMLHttpRequest/);
    for (const rel of ['src/index.ts']) {
      assert.doesNotMatch(readFileSync(join(fileURLToPath(new URL('../../', import.meta.url)), rel), 'utf8'), /corpus_record/);
    }
  });
});
