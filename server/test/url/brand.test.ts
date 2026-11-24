// M2a acceptance: brand attribution, confusable matching, and every guard
// that stands between a resemblance and an accusation.
//
// The asymmetry from M1 holds and matters more here. A false negative is a
// trick that went unnoticed. A false positive is this product telling someone
// that their real bank's real website is a fake — or publicly accusing a real
// company of imitating another. The guard tests below are therefore the
// important half of this file.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { analyseUrlsInText } from '../../src/url/index.ts';
import type { UrlEvidence } from '../../src/url/index.ts';
import {
  BRANDS,
  MIN_LABEL_LENGTH,
  REQUIRED_PUBLISHERS,
  USABLE_DOMAIN_COUNT,
  areConfusable,
  skeleton,
  usableAnchorCount,
} from '../../src/url/index.ts';
import type { BrandRecord } from '../../src/url/index.ts';
import { BRAND_SOURCES } from '../../src/url/data/brands/brand_registry.ts';
// @ts-expect-error — the build script is plain JS with no type declarations.
import { buildRegistry } from '../../scripts/build_brands.mjs';
import {
  BRAND_ADVERSARIAL,
  BRAND_LEGITIMATE,
  BRAND_OBSERVATIONS,
  LEGITIMATE,
  PROSE,
  approvedRegistryForTest,
} from './corpus.ts';

function evidenceFor(text: string, options = {}): UrlEvidence[] {
  return analyseUrlsInText(text, options).urls.flatMap((url) => url.evidence);
}

function indicators(text: string, options = {}): UrlEvidence[] {
  return evidenceFor(text, options).filter(
    (item) => item.kind === 'suspicious_indicator',
  );
}

/// The sources M2a introduced. The false-positive corpus is scoped to these
/// deliberately: M1's own indicators on a given host are pinned by M1's
/// tests and, where they are known benign causes, documented there — for
/// example `embedded_domain_in_subdomain` on a CDN host that puts a
/// customer's whole domain in a subdomain. What M2a must prove is that IT
/// adds no new false positive.
const M2A_SOURCES = new Set([
  'brand_registry',
  'unicode_confusables',
  'il_zone_policy',
]);

function m2aIndicators(text: string, options = {}): UrlEvidence[] {
  return indicators(text, options).filter((item) =>
    M2A_SOURCES.has(item.source),
  );
}

function codes(text: string, options = {}): string[] {
  return evidenceFor(text, options).map((item) => item.code);
}

/// A registry entry built for a test, so the matching algorithm can be proven
/// independently of whether a real brand has cleared the evidence gates.
function fixture(
  id: string,
  domain: string,
  options: { usable?: boolean; reviewDueOn?: string } = {},
): BrandRecord {
  const usable = options.usable ?? true;
  return {
    id,
    sector: 'test',
    displayName: { en: `${id} Ltd.` },
    distinctiveTokens: [],
    domains: [
      {
        domain,
        sourceIds: ['test-a', 'test-b'],
        sourceCount: 2,
        publishers: ['publisher-a', 'publisher-b'],
        publisherCount: 2,
        thirdPartyPublishers: ['publisher-a'],
        thirdPartyPublisherCount: 1,
        independence: 'independent',
        oldestEvidenceOn: null,
        newestEvidenceOn: null,
        usable,
        blockedBy: usable ? [] : ['review'],
      },
    ],
    reviewStatus: usable ? 'approved' : 'pending',
    reviewedBy: usable ? 'test' : null,
    reviewedOn: usable ? '2026-01-01' : null,
    reviewDueOn: usable ? (options.reviewDueOn ?? '2099-01-01') : null,
  };
}

describe('AC-M2-1: the matching logic detects impersonation', () => {
  // Run against `approvedRegistryForTest()`: these prove the ALGORITHM. What the
  // shipped registry does today is asserted separately, below.
  const registry = approvedRegistryForTest();

  for (const testCase of BRAND_ADVERSARIAL) {
    it(testCase.why, () => {
      const found = indicators(testCase.text, { registry });
      assert.ok(
        found.length > 0,
        `expected an indicator, got none for: ${testCase.text}`,
      );
      assert.ok(
        found.some((item) => item.code === testCase.expect),
        `expected ${testCase.expect}, got [${found.map((f) => f.code).join(', ')}]`,
      );
    });
  }

  it('every brand finding names its source and version', () => {
    for (const testCase of BRAND_ADVERSARIAL) {
      for (const item of indicators(testCase.text, { registry })) {
        assert.ok(item.source.length > 0, `${item.code} has no source`);
        assert.ok(
          item.sourceVersion.length > 0,
          `${item.code} has no sourceVersion`,
        );
        assert.ok(item.basis.length > 0, `${item.code} has no basis`);
      }
    }
  });

  it('a confusable finding says out loud that it is not a conclusion', () => {
    const found = indicators('https://rnercantile.co.il/login', {
      registry,
    }).find((item) => item.code === 'brand_confusable_host');
    assert.ok(found !== undefined);
    assert.match(found.basis, /unrelated organisations/i);
    assert.match(found.basis, /reason to look, not a conclusion/i);
    // It must name the brand it compared against, and the real domain.
    assert.match(found.basis, /mercantile\.co\.il/);
  });

  it('an attribution names the independent publishers and the reviewer', () => {
    const found = evidenceFor('https://www.fibi.co.il/private', {
      registry,
    }).find((item) => item.kind === 'attribution');
    assert.ok(found !== undefined);
    assert.match(found.basis, /independent publishing institutions/i);
    assert.match(found.basis, /Reviewed by/i);
    assert.match(found.basis, /not a statement that the link is safe/i);
  });
});

describe('source independence: publications are not publishers', () => {
  // The governance finding this suite exists for: the Zahav page and the
  // data.gov.il banking dataset are two publications of ONE institution, the
  // Bank of Israel. Counting them as two independent sources would have let
  // a single institution's record — including a single institution's error —
  // masquerade as corroboration.
  it('every declared source names a publishing institution', () => {
    for (const [id, source] of Object.entries(BRAND_SOURCES)) {
      assert.ok(
        typeof source.publisherId === 'string' && source.publisherId.length > 0,
        `source "${id}" declares no publisherId`,
      );
    }
  });

  it('the two Bank of Israel publications share one publisherId', () => {
    assert.equal(
      BRAND_SOURCES['boi-zahav']?.publisherId,
      BRAND_SOURCES['datagov-boi-banks']?.publisherId,
      'these are two publications of the same institution',
    );
    assert.equal(
      BRAND_SOURCES['boi-supervised-list']?.publisherId,
      BRAND_SOURCES['boi-zahav']?.publisherId,
    );
  });

  it('counts publishers, not sources, when deciding independence', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        const publishers = new Set(
          record.sourceIds.map((id) => BRAND_SOURCES[id]?.publisherId),
        );
        assert.equal(
          record.publisherCount,
          publishers.size,
          `${record.domain} miscounts its publishers`,
        );
        assert.ok(
          record.publisherCount <= record.sourceCount,
          `${record.domain} claims more publishers than sources`,
        );
      }
    }
  });

  it('exactly the three MAGNA-corroborated domains are independent', () => {
    // The audit result, pinned. Three domains reached independence when the
    // banks' own securities filings were admitted as a second PUBLISHER —
    // the filer is the bank, not the Israel Securities Authority, which is
    // merely the addressee. Every other domain still rests on Bank of Israel
    // publications alone.
    //
    // This assertion is deliberately exhaustive in both directions, so
    // adding a source cannot quietly promote a domain.
    const independent = BRANDS.flatMap((b) => b.domains)
      .filter((d) => d.independence === 'independent')
      .map((d) => d.domain)
      .sort();
    assert.deepEqual(independent, [
      'bankhapoalim.co.il',
      'fibi.co.il',
      'leumi.co.il',
    ]);
  });

  it('two BOI publications alone still make one publisher', () => {
    // `discountbank.co.il` is named by both Bank of Israel publications and
    // by nothing else. Two documents, one institution.
    const discount = BRANDS.flatMap((b) => b.domains).find(
      (d) => d.domain === 'discountbank.co.il',
    );
    assert.ok(discount !== undefined);
    assert.equal(discount.sourceCount, 2, 'two publications');
    assert.equal(discount.publisherCount, 1, 'one institution');
    assert.equal(discount.independence, 'single_publisher');
    assert.equal(discount.usable, false);
  });

  it('a bank\'s own filing is counted as a publisher but not as third party', () => {
    // The distinction gate 1b turns on. `fibi.co.il` has three sources from
    // two institutions, and only one of those institutions is somebody other
    // than the bank the claim is about.
    const fibi = BRANDS.flatMap((b) => b.domains).find(
      (d) => d.domain === 'fibi.co.il',
    );
    assert.ok(fibi !== undefined);
    assert.equal(fibi.sourceCount, 3, 'two BOI publications plus the filing');
    assert.equal(fibi.publisherCount, 2, 'Bank of Israel, and the bank itself');
    assert.deepEqual(fibi.thirdPartyPublishers, ['bank-of-israel']);
    assert.equal(fibi.thirdPartyPublisherCount, 1);
    assert.equal(fibi.independence, 'independent');
    // Independence is not usability. Review still blocks it.
    assert.equal(fibi.usable, false);
    assert.deepEqual(fibi.blockedBy, ['review']);
  });

  it('a registry of nothing but self-attestation reaches no usable domain', () => {
    // Gate 1b, proven by construction rather than asserted about the shipped
    // data: two filings by two arms of one group are two publishers, and
    // still cannot corroborate a claim about themselves.
    const built = buildRegistry({
      registryVersion: 'self-attested-only',
      sources: {
        'filing-a': {
          publisherId: 'acme-holdings',
          publisher: 'Acme Holdings',
          attestation: 'first_party',
          title: 'filing A',
          urls: [],
          retrievedOn: '2026-11-24',
        },
        'filing-b': {
          publisherId: 'acme-bank',
          publisher: 'Acme Bank',
          attestation: 'first_party',
          title: 'filing B',
          urls: [],
          retrievedOn: '2026-11-24',
        },
      },
      brands: [
        {
          id: 'acme',
          sector: 'bank',
          displayName: { en: 'Acme' },
          distinctiveTokens: ['acmebank'],
          review: {
            status: 'approved',
            reviewedBy: 'a named reviewer',
            evidenceInspected: true,
            reviewedOn: '2026-11-24',
            reviewDueOn: '2027-11-24',
          },
          domains: [
            {
              domain: 'acmebank.co.il',
              evidence: [
                { source: 'filing-a', publishedValue: 'www.acmebank.co.il' },
                { source: 'filing-b', publishedValue: 'www.acmebank.co.il' },
              ],
            },
          ],
        },
      ],
    });
    const record = built.brands[0]?.domains[0];
    assert.ok(record !== undefined);
    // Two institutions, so independence passes...
    assert.equal(record.publisherCount, 2);
    assert.equal(record.independence, 'independent');
    // ...and review passes, yet the domain is still unusable.
    assert.equal(record.thirdPartyPublisherCount, 0);
    assert.equal(record.usable, false);
    assert.deepEqual(record.blockedBy, ['third_party_corroboration']);
  });
});

describe('the shipped registry is silent until reviewed', () => {
  it('has zero usable domains', () => {
    assert.equal(USABLE_DOMAIN_COUNT, 0);
    assert.equal(usableAnchorCount(), 0);
  });

  it('every record is pending review, with no reviewer recorded', () => {
    // Item 5 of the owner's review: approval must not be simulated or
    // assumed. An earlier version of this registry wrote
    // `reviewedBy: "project owner"` without the owner having seen anything.
    for (const brand of BRANDS) {
      assert.equal(
        brand.reviewStatus,
        'pending',
        `${brand.id} claims to be approved`,
      );
      assert.equal(brand.reviewedBy, null, `${brand.id} names a reviewer`);
      assert.equal(brand.reviewedOn, null);
      assert.equal(brand.reviewDueOn, null);
    }
  });

  it('produces no attribution for any listed domain', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        const found = evidenceFor(`https://${record.domain}/`);
        assert.ok(
          !found.some((item) => item.kind === 'attribution'),
          `${record.domain} produced an attribution while provisional`,
        );
      }
    }
  });

  it('produces no brand indicator for any impersonation', () => {
    // The cost of the gates, stated as a test rather than left implicit.
    for (const testCase of BRAND_ADVERSARIAL) {
      const brandIndicators = indicators(testCase.text).filter((item) =>
        item.code.startsWith('brand_'),
      );
      assert.deepEqual(
        brandIndicators.map((item) => item.code),
        [],
        `a provisional registry anchored a finding: ${testCase.text}`,
      );
    }
  });

  it('says which gates block each provisional record', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.ok(
          record.blockedBy.length > 0,
          `${record.domain} is blocked but records no reason`,
        );
        // Review blocks everything, because the owner has approved nothing.
        assert.ok(
          record.blockedBy.includes('review'),
          `${record.domain} does not record the missing review`,
        );
        // And independence blocks everything except the three domains a
        // bank's own filing corroborates.
        assert.equal(
          record.blockedBy.includes('independence'),
          record.independence === 'single_publisher',
          `${record.domain} disagrees with its own independence verdict`,
        );
      }
    }
  });

  it('explains a single-gate blockage in the finding text', () => {
    // `fibi.co.il` cleared independence, so only the review clause should
    // appear — a provisional record must not be described as under-sourced
    // once it is not.
    const coverage = evidenceFor('https://www.fibi.co.il/private').find(
      (item) => item.code === 'brand_registry_coverage',
    );
    assert.ok(coverage !== undefined);
    assert.equal(coverage.kind, 'limitation');
    assert.match(coverage.basis, /PROVISIONAL/);
    assert.match(coverage.basis, /no human reviewer has inspected/i);
    assert.doesNotMatch(coverage.basis, /not independent corroboration/i);
    assert.match(coverage.basis, /will therefore not state whose domain it is/i);
  });

  it('explains a two-gate blockage as two reasons', () => {
    const coverage = evidenceFor('https://www.discountbank.co.il/').find(
      (item) => item.code === 'brand_registry_coverage',
    );
    assert.ok(coverage !== undefined);
    assert.match(coverage.basis, /PROVISIONAL/);
    assert.match(coverage.basis, /not independent corroboration/i);
    assert.match(coverage.basis, /no human reviewer has inspected/i);
    // Both clauses in one sentence, not two findings and not a run-on.
    assert.match(coverage.basis, /, and because /);
  });

  it('still protects every listed domain from being flagged', () => {
    // The one thing a provisional record MUST still do.
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.deepEqual(
          m2aIndicators(`https://${record.domain}/`).map((item) => item.code),
          [],
          `${record.domain} was flagged while provisional`,
        );
      }
    }
  });

  it('zone-policy findings are unaffected by registry review status', () => {
    // These come from published registration rules, not from the registry,
    // so they work regardless of review state.
    const codes = evidenceFor('https://www.gov.il/he/service/renew-passport')
      .map((item) => item.code);
    assert.ok(codes.includes('il_restricted_zone'));
    assert.ok(indicators('https://בָּנק.co.il/').some(
      (item) => item.code === 'invalid_hebrew_il_label',
    ));
  });
});

describe('AC-M2-4/5: no false positives', () => {
  for (const testCase of BRAND_LEGITIMATE) {
    it(testCase.why, () => {
      assert.deepEqual(
        m2aIndicators(testCase.text).map((item) => item.code),
        [],
        `M2a flagged a legitimate URL: ${testCase.text}`,
      );
    });
  }

  it('M2a adds no indicator to any case in the M1 legitimate corpus', () => {
    // AC-M2-4, stated directly against M1's own untouched corpus: adding
    // brand data must not cost a single one of the 14 cases M1 established.
    for (const testCase of LEGITIMATE) {
      assert.deepEqual(
        m2aIndicators(testCase.text).map((item) => item.code),
        [],
        `M2a flagged an M1 legitimate case: ${testCase.text}`,
      );
    }
  });

  it('M2a adds no indicator to ordinary prose', () => {
    for (const testCase of PROSE) {
      assert.deepEqual(m2aIndicators(testCase.text), []);
    }
  });
});

describe('observations are not accusations', () => {
  const registry = approvedRegistryForTest();
  for (const testCase of BRAND_OBSERVATIONS) {
    it(testCase.why, () => {
      const all = evidenceFor(testCase.text, { registry });
      const match = all.find((item) => item.code === testCase.expect);
      assert.ok(
        match !== undefined,
        `expected ${testCase.expect}, got [${all.map((i) => i.code).join(', ')}]`,
      );
      assert.equal(match.kind, 'observation');
      assert.deepEqual(
        m2aIndicators(testCase.text, { registry }).map((i) => i.code),
        [],
        'an observation case must produce no M2a indicator',
      );
    });
  }
});

describe('guard G1: a brand domain is never an imitation of its own brand', () => {
  it('attributes an approved, independently-sourced domain and stops', () => {
    const registry = approvedRegistryForTest();
    const found = codes('https://www.fibi.co.il/private', { registry });
    assert.ok(found.includes('brand_domain_attribution'));
    assert.ok(!found.includes('brand_confusable_host'));
  });

  it('protects a LISTED but provisional domain from any finding', () => {
    // The whole reason provisional domains are listed at all.
    const found = codes('https://www.bankleumi.co.il/');
    assert.ok(!found.includes('brand_confusable_host'), found.join(', '));
    assert.ok(!found.includes('brand_label_other_suffix'), found.join(', '));
  });

  it('holds for every domain in the shipped registry', () => {
    // The strongest form of AC-M2-4: no domain the registry lists may be
    // reported as an imitation, whatever its evidence level.
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.deepEqual(
          m2aIndicators(`https://${record.domain}/`).map((item) => item.code),
          [],
          `${record.domain} (${brand.id}) was flagged as an impersonation`,
        );
      }
    }
  });
});

describe('guard G6: provisional records never attribute', () => {
  it('a provisional domain produces no attribution', () => {
    const found = evidenceFor('https://www.bankleumi.co.il/');
    assert.ok(
      !found.some((item) => item.kind === 'attribution'),
      'a record below the evidence gates must not state ownership',
    );
    // It says why, rather than saying nothing.
    const coverage = found.find(
      (item) => item.code === 'brand_registry_coverage',
    );
    assert.ok(coverage !== undefined);
    assert.match(coverage.basis, /PROVISIONAL/);
    assert.match(coverage.basis, /publishing institution/);
  });

  it('an unusable fixture anchors nothing', () => {
    // Same lookalike, once with a usable anchor and once without.
    const usable = [fixture('acme', 'bankleumi.co.il')];
    const unusable = [fixture('acme', 'bankleumi.co.il', { usable: false })];
    assert.equal(
      indicators('https://bankleurni.co.il/', { registry: usable }).length,
      1,
    );
    assert.equal(
      indicators('https://bankleurni.co.il/', { registry: unusable }).length,
      0,
    );
  });

  it('every shipped record meets the gates it claims', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        if (record.usable) {
          assert.ok(
            record.publisherCount >= REQUIRED_PUBLISHERS,
            `${record.domain} is usable with only ${record.publisherCount} publisher(s)`,
          );
          assert.equal(
            brand.reviewStatus,
            'approved',
            `${record.domain} is usable without an approved review`,
          );
          assert.equal(
            new Set(record.sourceIds).size,
            record.sourceIds.length,
            `${record.domain} counts a source twice`,
          );
        }
      }
    }
  });

  it('usability requires BOTH gates, not either one', () => {
    // Independence without review, and review without independence, must
    // each leave the record silent.
    const independentButUnreviewed: BrandRecord[] = [
      {
        ...fixture('acme', 'bankleumi.co.il'),
        reviewStatus: 'pending',
        reviewedBy: null,
        reviewedOn: null,
        reviewDueOn: null,
        domains: [
          {
            domain: 'bankleumi.co.il',
            sourceIds: ['a', 'b'],
            sourceCount: 2,
            publishers: ['p1', 'p2'],
            publisherCount: 2,
            thirdPartyPublishers: ['p1'],
            thirdPartyPublisherCount: 1,
            independence: 'independent',
            oldestEvidenceOn: null,
            newestEvidenceOn: null,
            usable: false,
            blockedBy: ['review'],
          },
        ],
      },
    ];
    const reviewedButDependent: BrandRecord[] = [
      {
        ...fixture('acme', 'bankleumi.co.il'),
        domains: [
          {
            domain: 'bankleumi.co.il',
            sourceIds: ['a', 'b'],
            sourceCount: 2,
            publishers: ['p1'],
            publisherCount: 1,
            thirdPartyPublishers: ['p1'],
            thirdPartyPublisherCount: 1,
            independence: 'single_publisher',
            oldestEvidenceOn: null,
            newestEvidenceOn: null,
            usable: false,
            blockedBy: ['independence'],
          },
        ],
      },
    ];
    // And the third gate: enough institutions, reviewed, but every source is
    // the subject talking about itself.
    const selfAttestedOnly: BrandRecord[] = [
      {
        ...fixture('acme', 'bankleumi.co.il'),
        domains: [
          {
            domain: 'bankleumi.co.il',
            sourceIds: ['a', 'b'],
            sourceCount: 2,
            publishers: ['p1', 'p2'],
            publisherCount: 2,
            thirdPartyPublishers: [],
            thirdPartyPublisherCount: 0,
            independence: 'independent',
            oldestEvidenceOn: null,
            newestEvidenceOn: null,
            usable: false,
            blockedBy: ['third_party_corroboration'],
          },
        ],
      },
    ];
    for (const registry of [
      independentButUnreviewed,
      reviewedButDependent,
      selfAttestedOnly,
    ]) {
      assert.deepEqual(
        indicators('https://bankleurni.co.il/', { registry }),
        [],
        'one gate alone must not make a record usable',
      );
      assert.ok(
        !evidenceFor('https://bankleumi.co.il/', { registry }).some(
          (item) => item.kind === 'attribution',
        ),
      );
    }
  });
});

describe('guard G4: short labels carry no information', () => {
  it('a 3-character label is not compared', () => {
    const registry = [fixture('esh', 'esh.com')];
    // `esh` is below MIN_LABEL_LENGTH, so it must not even anchor.
    assert.deepEqual(indicators('https://esh.co.il/', { registry }), []);
  });

  it('MIN_LABEL_LENGTH is the shortest label the registry anchors', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        if (!record.usable) {
          continue;
        }
        const label = record.domain.slice(0, record.domain.indexOf('.'));
        assert.ok(
          [...label].length >= MIN_LABEL_LENGTH,
          `${record.domain} is usable but its label is shorter than MIN_LABEL_LENGTH`,
        );
      }
    }
  });
});

describe('guard G9: same name, different suffix is a fact, not a finding', () => {
  it('reports an observation rather than an indicator', () => {
    const registry = approvedRegistryForTest();
    const found = evidenceFor('https://mercantile.net/', { registry });
    const match = found.find(
      (item) => item.code === 'brand_label_other_suffix',
    );
    assert.ok(match !== undefined);
    assert.equal(match.kind, 'observation');
    assert.match(match.basis, /several zones/i);
    assert.deepEqual(m2aIndicators('https://mercantile.net/', { registry }), []);
  });
});

describe('the gaps M2a can match but has no evidence for', () => {
  // These prove the ALGORITHM closes the owner's known gaps 1 and 3. What
  // keeps the corpus `todo` tests outstanding is evidence, not code, and
  // separating the two is the point of these tests: when a second source is
  // recorded for apple.com or bankleumi.co.il, nothing here changes.
  it('gap 1: a single-script Cyrillic homograph matches, given an anchor', () => {
    const registry = [fixture('apple', 'apple.com')];
    const found = indicators('Sign in https://аррӏе.com/login', { registry });
    assert.equal(found.length, 1);
    assert.equal(found[0]?.code, 'brand_confusable_host');
  });

  it('gap 3: rn/m matches through UTS-39 alone, given an anchor', () => {
    const registry = [fixture('leumi', 'bankleumi.co.il')];
    const found = indicators('עדכון https://bankleurni.co.il/', { registry });
    assert.equal(found.length, 1);
    assert.equal(found[0]?.code, 'brand_confusable_host');
  });

  it('gap 2 stays out of scope: combosquatting needs token matching (M2b)', () => {
    const registry = [fixture('leumi', 'bankleumi.co.il')];
    // `bank-leumi-secure` is not skeleton-equal to `bankleumi`; catching it
    // requires splitting the label into tokens, which M2a deliberately omits.
    assert.deepEqual(
      indicators('https://bank-leumi-secure.xyz/login', { registry }),
      [],
    );
  });
});

describe('staleness is stated, and the engine stays pure', () => {
  it('no clock is read unless the caller supplies one', () => {
    // Determinism (AC-U8) would break if the engine read the wall clock.
    const once = analyseUrlsInText('https://www.fibi.co.il/');
    const twice = analyseUrlsInText('https://www.fibi.co.il/');
    assert.deepEqual(once, twice);
    assert.ok(
      !codes('https://www.fibi.co.il/').includes('brand_registry_stale'),
    );
  });

  it('reports staleness when a clock is given', () => {
    const registry = approvedRegistryForTest().map((brand) => ({
      ...brand,
      reviewDueOn: '2026-01-02',
    }));
    const found = evidenceFor('https://www.fibi.co.il/', {
      registry,
      now: '2099-01-01',
    });
    const stale = found.find((item) => item.code === 'brand_registry_stale');
    assert.ok(stale !== undefined);
    assert.equal(stale.kind, 'limitation');
    // The attribution is still made; staleness is added, not substituted.
    assert.ok(found.some((item) => item.kind === 'attribution'));
  });

  it('a provisional record has no due date to be stale against', () => {
    // `reviewDueOn` is null until an approval sets it, so a pending record
    // cannot be reported as stale — it is reported as unreviewed instead.
    for (const brand of BRANDS) {
      assert.equal(brand.reviewDueOn, null);
    }
    assert.ok(
      !codes('https://www.fibi.co.il/', { now: '2099-01-01' }).includes(
        'brand_registry_stale',
      ),
    );
  });

  it('no APPROVED record is past due today', () => {
    // CI catches registry rot, without the engine needing a clock. Vacuous
    // while every record is pending, and meaningful the moment one is not.
    const today = new Date().toISOString().slice(0, 10);
    for (const brand of BRANDS) {
      if (brand.reviewStatus !== 'approved' || brand.reviewDueOn === null) {
        continue;
      }
      assert.ok(
        brand.reviewDueOn > today,
        `${brand.id} was due for review on ${brand.reviewDueOn}`,
      );
    }
  });
});

describe('absence is explicit', () => {
  it('an unrecognised host says the registry does not know it', () => {
    const coverage = evidenceFor('https://some-shop-nobody-knows.xyz/x').find(
      (item) => item.code === 'brand_registry_coverage',
    );
    assert.ok(coverage !== undefined);
    assert.equal(coverage.kind, 'limitation');
    assert.match(coverage.basis, /unknown to it rather than trustworthy/i);
  });

  it('coverage is reported for every analysed host', () => {
    for (const text of [
      'https://example.com/',
      'https://www.fibi.co.il/',
      'http://192.0.2.10/x',
      'https://rnercantile.co.il/',
    ]) {
      assert.ok(
        codes(text).some(
          (code) =>
            code === 'brand_registry_coverage' ||
            code === 'brand_domain_attribution' ||
            code === 'brand_confusable_host',
        ),
        `no brand-registry statement for ${text}`,
      );
    }
  });
});

describe('the skeleton transform itself', () => {
  it('collapses a Cyrillic homograph onto its Latin prototype', () => {
    assert.equal(skeleton('аррӏе'), skeleton('apple'));
    assert.ok(areConfusable('аррӏе', 'apple'));
  });

  it('maps m to rn, which is what closes the rn/m class', () => {
    assert.equal(skeleton('bankleumi'), skeleton('bankleurni'));
    assert.ok(areConfusable('bankleumi', 'bankleurni'));
  });

  it('does not collapse genuinely different names', () => {
    assert.ok(!areConfusable('fibi', 'mercantile'));
    assert.ok(!areConfusable('leumi', 'hapoalim'));
    assert.ok(!areConfusable('apple', 'google'));
  });

  it('an identical string is not "confusable" with itself', () => {
    // Otherwise every brand would look like an imitation of itself.
    assert.ok(!areConfusable('fibi', 'fibi'));
  });

  it('is idempotent, so one mapping pass is enough', () => {
    for (const value of ['аррӏе', 'bankleumi', 'ＧＯＶ', 'mercantile']) {
      assert.equal(skeleton(skeleton(value)), skeleton(value));
    }
  });

  it('leaves single-script Hebrew and Arabic names alone', () => {
    // These must stay usable names, not be mangled into something that
    // collides with a Latin brand.
    for (const value of ['ישראל', 'مثال', 'בנק']) {
      assert.ok(skeleton(value).length > 0);
    }
    assert.ok(!areConfusable('ישראל', 'israel'));
  });
});

describe('the registry anchors what it claims to', () => {
  it('reports the number of usable anchors', () => {
    const expected = BRANDS.flatMap((b) => b.domains).filter(
      (d) =>
        d.usable &&
        d.domain.slice(0, d.domain.indexOf('.')).length >= MIN_LABEL_LENGTH,
    ).length;
    assert.equal(usableAnchorCount(), expected);
  });

  it('no two brands claim the same domain', () => {
    const owner = new Map<string, string>();
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        const previous = owner.get(record.domain);
        assert.equal(
          previous,
          undefined,
          `${record.domain} is claimed by both ${previous} and ${brand.id}`,
        );
        owner.set(record.domain, brand.id);
      }
    }
  });
});
