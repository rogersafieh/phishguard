// T539: licence-register enforcement (constitution v2.3.0 constraint items 1
// and 4). The mirror must match licence-register.md, and no real source can be
// synchronised or consulted until its gates are recorded.

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { describe, it } from 'node:test';

import {
  LICENCE_REGISTER,
  licenceDecision,
  licenceEntryFor,
  type LicenceEntry,
} from '../../src/intel/register/licence_register.ts';
import { CERT_PL_WARNING_LIST, SOURCE_CATALOGUE } from '../../src/intel/sources/catalogue.ts';
import { runSync } from '../../src/intel/sync/run.ts';
import { feed, Harness, T0 } from './support/fixtures.ts';

const REGISTER_MD = readFileSync(
  new URL('../../../specs/005-threat-intelligence/licence-register.md', import.meta.url),
  'utf8',
);

describe('the register mirror', () => {
  it('has an entry for every catalogued source, and nothing synthetic', () => {
    for (const source of SOURCE_CATALOGUE) assert.ok(licenceEntryFor(source.id), source.id);
    assert.ok(LICENCE_REGISTER.every((entry) => !entry.synthetic));
  });

  it('records CERT Polska exactly as licence-register.md does: final, effective for evaluation, not production', () => {
    // Owner approvals recorded 2026-11-25 (tasks.md, round 7).
    const entry = licenceEntryFor('cert-pl-warning-list');
    assert.deepEqual(
      { g4: entry?.g4, g6: entry?.g6Evaluation, production: entry?.productionApproved, review: entry?.reviewDueOn },
      { g4: 'final', g6: 'effective', production: false, review: '2027-02-23' },
    );
    assert.match(REGISTER_MD, /`g4LicenceApproval` \| \*\*Final, for evaluation only \(owner, 2026-11-25\)\*\*/);
    assert.match(REGISTER_MD, /`g6EvaluationAuthorisation` \| \*\*Effective 2026-11-25\*\*/);
    assert.match(REGISTER_MD, /`reviewDueOn` \| \*\*2027-02-23\*\*/);
  });

  it('leaves the real descriptor unconfigured: no URL, no thresholds, no guessed category', () => {
    assert.equal(CERT_PL_WARNING_LIST.fetchUrl, null);
    assert.equal(CERT_PL_WARNING_LIST.gates, null);
    assert.equal(CERT_PL_WARNING_LIST.defaultCategory, null);
  });
});

describe('the gate', () => {
  const base: LicenceEntry = {
    sourceId: 's', termsUrl: 'about:x', verifiedOn: '2026-11-25', g4: 'final',
    g6Evaluation: 'effective', productionApproved: true, reviewDueOn: '2027-02-23', synthetic: false,
  };
  const at = Date.parse('2026-12-01T00:00:00Z');

  it('refuses unregistered, non-final, ineffective, unapproved and overdue entries', () => {
    assert.deepEqual(licenceDecision(undefined, 'evaluation_sync', at), { allowed: false, reason: 'unregistered' });
    assert.deepEqual(licenceDecision({ ...base, g4: 'in_principle' }, 'evaluation_sync', at), { allowed: false, reason: 'licence_not_final' });
    assert.deepEqual(licenceDecision({ ...base, g6Evaluation: 'conditional' }, 'evaluation_sync', at), { allowed: false, reason: 'evaluation_not_effective' });
    assert.deepEqual(licenceDecision({ ...base, productionApproved: false }, 'production_lookup', at), { allowed: false, reason: 'production_not_approved' });
    assert.deepEqual(licenceDecision({ ...base, reviewDueOn: null }, 'production_lookup', at), { allowed: false, reason: 'review_date_unset' });
    assert.deepEqual(licenceDecision({ ...base, reviewDueOn: '2026-11-30' }, 'production_lookup', at), { allowed: false, reason: 'review_overdue' });
    assert.deepEqual(licenceDecision(base, 'production_lookup', at), { allowed: true });
  });

  it('keeps synthetic fixtures and real sources strictly apart', () => {
    assert.deepEqual(licenceDecision({ ...base, synthetic: true }, 'production_lookup', at), { allowed: false, reason: 'synthetic_only' });
    assert.deepEqual(licenceDecision(base, 'synthetic_test', at), { allowed: false, reason: 'not_synthetic' });
  });

  it('every current entry is refused for production; CERT Polska is allowed for evaluation only until its review date', () => {
    for (const entry of LICENCE_REGISTER) {
      assert.equal(licenceDecision(entry, 'production_lookup', T0).allowed, false, `${entry.sourceId} production`);
    }
    const cert = licenceEntryFor('cert-pl-warning-list');
    assert.deepEqual(licenceDecision(cert, 'evaluation_sync', Date.parse('2026-11-25T12:00:00Z')), { allowed: true });
    assert.deepEqual(licenceDecision(cert, 'evaluation_sync', Date.parse('2027-02-23T23:59:59Z')), { allowed: true });
    assert.deepEqual(
      licenceDecision(cert, 'evaluation_sync', Date.parse('2027-02-24T00:00:00Z')),
      { allowed: false, reason: 'review_overdue' },
      'the review lapses the day after it falls due',
    );
  });

  it('the production descriptor of CERT Polska still refuses before anything is fetched', async () => {
    const h = await Harness.create();
    const before = h.db.executed.length;
    let fetched = false;
    const outcome = await runSync({
      db: h.db,
      descriptor: CERT_PL_WARNING_LIST,
      licence: licenceEntryFor('cert-pl-warning-list'),
      use: 'evaluation_sync',
      fetchFeed: async () => {
        fetched = true;
        return feed(['x.example.com']);
      },
      keyring: h.keyring,
      now: () => T0,
      leaseTtlMs: 60_000,
    });
    // The licence now allows evaluation, but the catalogue entry has no
    // gates and no URL: production configuration is G8/G9, not G6.
    assert.deepEqual(outcome, { kind: 'refused', reason: 'gates_not_configured' });
    assert.equal(fetched, false);
    assert.equal(h.db.executed.length, before, 'the refused sync touched the database');
  });
});
