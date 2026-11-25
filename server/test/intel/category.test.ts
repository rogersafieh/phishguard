// A source that publishes no category (CERT Polska's lists carry none) stores
// and serves `sourceCategory: null` (owner instruction, 2026-11-25). The
// category is never invented; PhishGuard's own wording is a SEPARATE,
// identified field (`displayDescription`). SYNTHETIC DATA ONLY.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { CERT_PL_WARNING_LIST } from '../../src/intel/sources/catalogue.ts';
import { parseDomainList } from '../../src/intel/sources/domain_list.ts';
import { IntelCheckResponseSchema } from '../../src/intel/lookup/response_schema.ts';
import type { SourceDescriptor } from '../../src/intel/sources/types.ts';
import { feed, Harness, hosts, SYNTHETIC_DESCRIPTOR } from './support/fixtures.ts';

const NO_CATEGORY: SourceDescriptor = Object.freeze({
  ...SYNTHETIC_DESCRIPTOR,
  id: 'synthetic-no-category',
  defaultCategory: null,
  listingDescription: 'This domain appears on the synthetic no-category list.',
});

const bytes = (text: string) => new TextEncoder().encode(text);
const opts = { matchType: 'domain_and_subdomains' as const, defaultCategory: null, maxLineLength: 300, maxEntries: 100 };

describe('a nullable source category', () => {
  it('the real CERT Polska descriptor invents no category and describes the listing in its own words', () => {
    assert.equal(CERT_PL_WARNING_LIST.defaultCategory, null);
    assert.match(CERT_PL_WARNING_LIST.listingDescription, /CERT Polska Warning List/);
  });

  it('the parser accepts entries with no category instead of failing the whole fetch', () => {
    const parsed = parseDomainList(bytes('a.example.com\nb.example.com\tfrom the source'), opts);
    assert.equal(parsed.ok, true);
    if (!parsed.ok) return;
    assert.deepEqual(parsed.entries.map((e) => e.category), [null, 'from the source']);
    assert.equal(parsed.rejected, 0);
  });

  it('still rejects an invalid EXPLICIT category (empty, control characters)', () => {
    const parsed = parseDomainList(bytes('a.example.com\t\nb.example.com\tbad\u0001text\nc.example.com'), opts);
    assert.equal(parsed.ok && parsed.rejected, 2);
    assert.equal(parsed.ok && parsed.entries.length, 1);
  });

  it('stores NULL, and a match reports sourceCategory null with a separate display description', async () => {
    const h = await Harness.create();
    h.descriptor = NO_CATEGORY;
    const outcome = await h.sync(feed(hosts('p', 5)));
    assert.equal(outcome.kind, 'activated');
    assert.equal(h.db.peek<{ n: number }>('SELECT COUNT(*) AS n FROM indicators WHERE source_category IS NULL')[0]?.n, 5);

    const result = await h.check('p-2.example.com');
    assert.equal(result.status, 200);
    if (result.status !== 200 || result.body.outcome !== 'checked') return;
    assert.equal(result.body.matches.length, 1, 'a null category must not drop the match');
    const match = result.body.matches[0];
    assert.equal(match?.sourceCategory, null);
    assert.equal(match?.displayDescription, NO_CATEGORY.listingDescription);
    assert.ok(IntelCheckResponseSchema.safeParse(result.body).success, 'the contract allows a null category');
  });

  it('a source that DOES publish a category is passed through verbatim, unchanged', async () => {
    const h = await Harness.create();
    h.descriptor = NO_CATEGORY;
    await h.sync(feed(['a.example.com\tphishing: bank']));
    const result = await h.check('a.example.com');
    if (result.status !== 200 || result.body.outcome !== 'checked') assert.fail('expected a checked outcome');
    assert.equal(result.body.matches[0]?.sourceCategory, 'phishing: bank');
    assert.notEqual(result.body.matches[0]?.displayDescription, 'phishing: bank');
  });

  it('a stable null category is unchanged between syncs (null equals null)', async () => {
    const h = await Harness.create();
    h.descriptor = NO_CATEGORY;
    await h.sync(feed(hosts('p', 10)));
    h.now += 60_000;
    const same = await h.sync(feed([...hosts('p', 10), 'extra.example.com']));
    assert.equal(same.kind === 'activated' && same.added, 1);
    assert.equal(same.kind === 'activated' && same.removed, 0, 'null to null is unchanged');
  });

  it('a quarantined entry with no category is held and reported, not dropped', async () => {
    const h = await Harness.create();
    h.descriptor = NO_CATEGORY;
    await h.sync(feed(hosts('p', 10)));
    h.now += 60_000;
    await h.sync(feed([...hosts('p', 10), 'synthetic-office.gov.il']));
    const hold = h.db.peek<{ source_category: string | null }>('SELECT source_category FROM held_listings')[0];
    assert.ok(hold, 'the hold exists');
    assert.equal(hold.source_category, null);
    const alert = h.alerts.alerts.find((a) => a.kind === 'hold_created');
    assert.ok(alert && alert.kind === 'hold_created');
    assert.equal(alert.sourceCategory, null);
  });
});
