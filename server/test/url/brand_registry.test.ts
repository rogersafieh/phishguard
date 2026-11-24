// The generated data files must match their sources, and the validating build
// must actually reject bad data.
//
// WHY THIS FILE EXISTS
// --------------------
// M1's data was one vendored list whose correctness is self-evident from its
// own published test vectors. This registry is different: it holds claims
// about who owns what, and a wrong claim does not produce a failing test — it
// produces a confident, sourced, false accusation. The build therefore
// validates, and this file proves the validation works, using the real defect
// that motivated it: the Bank of Israel's own open-data record for Mizrahi
// Tefahot is the truncated string `http://www.mizrahi-tefahot`, with no
// public suffix at all.

import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, it } from 'node:test';

import {
  BRANDS,
  BRAND_DOMAIN_COUNT,
  BRAND_ENTRY_COUNT,
  REQUIRED_PUBLISHERS,
  USABLE_DOMAIN_COUNT,
  registrableDomainOf,
} from '../../src/url/index.ts';
import {
  BRAND_REGISTRY_DIGEST,
  BRAND_SOURCES,
} from '../../src/url/data/brands/brand_registry.ts';
import {
  CONFUSABLES_DATE,
  CONFUSABLES_ENTRY_COUNT,
  CONFUSABLES_SOURCE_DIGEST,
  CONFUSABLES_VERSION,
} from '../../src/url/data/unicode/confusables_map.ts';
import { prototypeCount } from '../../src/url/skeleton.ts';
import {
  GENERIC_TOKENS,
  buildRegistry,
} from '../../scripts/build_brands.mjs';
import { parseConfusables } from '../../scripts/build_confusables.mjs';

const dataDir = join(import.meta.dirname, '..', '..', 'src', 'url', 'data');
const brandSourcePath = join(dataDir, 'brands', 'brands.source.json');
const confusablesPath = join(dataDir, 'unicode', 'confusables.txt');

function readBrandSource() {
  return JSON.parse(readFileSync(brandSourcePath, 'utf8'));
}

describe('the vendored Unicode confusables data', () => {
  it('is the version the generated module claims', () => {
    const raw = readFileSync(confusablesPath, 'utf8');
    assert.match(raw, /^# confusables\.txt/);
    assert.ok(
      raw.includes(`# Version: ${CONFUSABLES_VERSION}`),
      'the vendored file does not carry the generated version',
    );
    assert.ok(raw.includes(`# Date: ${CONFUSABLES_DATE}`));
  });

  it('preserves the Unicode copyright and licence pointer', () => {
    // UNICODE LICENSE V3 permits redistribution provided the copyright and
    // permission notice appears with copies or in the documentation.
    const raw = readFileSync(confusablesPath, 'utf8');
    assert.match(raw, /© 2026 Unicode®, Inc\./);
    assert.ok(raw.includes('https://www.unicode.org/terms_of_use.html'));

    const licence = readFileSync(
      join(dataDir, 'unicode', 'LICENSE-unicode.txt'),
      'utf8',
    );
    assert.match(licence, /UNICODE LICENSE V3/);
    assert.match(licence, /Permission is hereby granted, free of charge/);
  });

  it('matches its recorded digest, so staleness is detectable', () => {
    const raw = readFileSync(confusablesPath, 'utf8');
    const digest = createHash('sha256').update(raw, 'utf8').digest('hex');
    assert.equal(
      digest,
      CONFUSABLES_SOURCE_DIGEST,
      'confusables.txt changed without regenerating confusables_map.ts',
    );
  });

  it('regenerates to exactly the same mappings', () => {
    const { entries } = parseConfusables(readFileSync(confusablesPath, 'utf8'));
    assert.equal(entries.length, CONFUSABLES_ENTRY_COUNT);
    assert.equal(prototypeCount(), CONFUSABLES_ENTRY_COUNT);
  });

  it('has a single code point on the source side of every line', () => {
    // The whole hex encoding depends on this. Verified across all lines, not
    // a sample: an earlier partial read of this file led me to the opposite
    // conclusion about its contents.
    const { entries } = parseConfusables(readFileSync(confusablesPath, 'utf8'));
    for (const entry of entries) {
      assert.equal(
        entry.source.split(' ').length,
        1,
        `multi-code-point source: ${entry.source}`,
      );
    }
  });

  it('contains the m -> rn mapping that closes the rn/m class', () => {
    // Recorded explicitly because it is load-bearing, and because I reported
    // the opposite before checking the whole file.
    const raw = readFileSync(confusablesPath, 'utf8');
    assert.match(raw, /^006D ;\t0072 006E ;/m);
  });
});

describe('the generated brand registry matches its source', () => {
  it('matches its recorded digest', () => {
    const raw = readFileSync(brandSourcePath, 'utf8');
    const digest = createHash('sha256').update(raw, 'utf8').digest('hex');
    assert.equal(
      digest,
      BRAND_REGISTRY_DIGEST,
      'brands.source.json changed without running `npm run build:brands`',
    );
  });

  it('regenerates to the same brands, domains and usability', () => {
    const built = buildRegistry(readBrandSource());
    assert.equal(built.brands.length, BRAND_ENTRY_COUNT);
    assert.deepEqual(
      built.brands.map((brand) => brand.id),
      BRANDS.map((brand) => brand.id),
    );
    const domains = built.brands.flatMap((brand) => brand.domains);
    assert.equal(domains.length, BRAND_DOMAIN_COUNT);
    assert.equal(
      domains.filter((domain) => domain.usable).length,
      USABLE_DOMAIN_COUNT,
    );
  });

  it('counts a source as usable evidence only once per domain', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.equal(new Set(record.sourceIds).size, record.sourceIds.length);
        assert.equal(record.sourceCount, record.sourceIds.length);
      }
    }
  });
});

describe('every registry domain is a real registrable domain', () => {
  it('equals its own registrable domain per the Public Suffix List', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.equal(
          registrableDomainOf(record.domain),
          record.domain,
          `${record.domain} (${brand.id}) is not a registrable domain`,
        );
      }
    }
  });

  it('carries no scheme, userinfo, port or path', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.doesNotMatch(record.domain, /[:/?#@]/);
        assert.equal(record.domain, record.domain.toLowerCase());
      }
    }
  });
});

describe('provenance travels with every claim', () => {
  it('every cited source is declared, with publisher and retrieval date', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        for (const id of record.sourceIds) {
          const source = BRAND_SOURCES[id];
          assert.ok(source !== undefined, `undeclared source: ${id}`);
          assert.ok(source.publisher.length > 0);
          assert.ok(source.title.length > 0);
          assert.ok(source.urls.length > 0);
          assert.match(source.retrievedOn, /^\d{4}-\d{2}-\d{2}$/);
        }
      }
    }
  });

  it('a source that cannot attest a domain is never counted as one', () => {
    // The supervised-banking list names entities authoritatively but carries
    // no website addresses at all, so it can corroborate that an
    // organisation exists and never that a domain is its.
    const declared = readBrandSource().sources['boi-supervised-list'];
    assert.match(declared.countsAs, /NEVER a domain/);
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        assert.ok(
          !record.sourceIds.includes('boi-supervised-list'),
          `${record.domain} counts an entity-only source towards its domains`,
        );
      }
    }
  });

  it('an approved record names a reviewer; a pending one names none', () => {
    for (const brand of BRANDS) {
      if (brand.reviewStatus === 'approved') {
        assert.ok(
          (brand.reviewedBy ?? '').length > 0,
          `${brand.id} is approved with no reviewer`,
        );
        assert.match(brand.reviewedOn ?? '', /^\d{4}-\d{2}-\d{2}$/);
        assert.match(brand.reviewDueOn ?? '', /^\d{4}-\d{2}-\d{2}$/);
        assert.ok((brand.reviewDueOn ?? '') > (brand.reviewedOn ?? ''));
      } else {
        // Approval must never be implied. A pending record carries no
        // reviewer at all, so nothing can read as having been signed off.
        assert.equal(brand.reviewedBy, null, `${brand.id} names a reviewer`);
        assert.equal(brand.reviewedOn, null);
        assert.equal(brand.reviewDueOn, null);
      }
    }
  });

  it('every evidence item records what the source actually published', () => {
    const source = readBrandSource();
    for (const brand of source.brands) {
      for (const record of brand.domains ?? []) {
        for (const item of record.evidence ?? []) {
          assert.ok(
            typeof item.publishedValue === 'string' &&
              item.publishedValue.length > 0,
            `${record.domain}: evidence from ${item.source} records no publishedValue`,
          );
        }
      }
    }
  });
});

describe('the build rejects data that would cause a false accusation', () => {
  function expectRejection(mutate: (source: ReturnType<typeof readBrandSource>) => void, match: RegExp) {
    const source = readBrandSource();
    mutate(source);
    assert.throws(() => buildRegistry(source), match);
  }

  it('rejects the real-world truncated value from the open-data record', () => {
    // `http://www.mizrahi-tefahot` is what the Bank of Israel's dataset
    // stores today. Note it needs the LISTED-suffix check, not just the
    // registrable-domain check: the Public Suffix List's implicit `*` rule
    // would otherwise accept `mizrahi-tefahot` as a top-level domain and let
    // this through.
    expectRejection((source) => {
      source.brands[0].domains[0].domain = 'www.mizrahi-tefahot';
    }, /does not end in a suffix the Public Suffix List lists/);
  });

  it('rejects a domain under an unlisted suffix', () => {
    expectRejection((source) => {
      source.brands[0].domains[0].domain = 'fibi.invalidtld';
    }, /does not end in a suffix the Public Suffix List lists/);
  });

  it('rejects a host that is not a registrable domain', () => {
    expectRejection((source) => {
      source.brands[0].domains[0].domain = 'www.fibi.co.il';
    }, /not a registrable domain/);
  });

  it('rejects a URL pasted in place of a domain', () => {
    expectRejection((source) => {
      source.brands[0].domains[0].domain = 'https://fibi.co.il/private';
    }, /looks like a URL or host/);
  });

  it('rejects a domain with no evidence at all', () => {
    expectRejection((source) => {
      source.brands[0].domains[0].evidence = [];
    }, /has no evidence/);
  });

  it('rejects evidence citing an undeclared source', () => {
    expectRejection((source) => {
      source.brands[0].domains[0].evidence[0].source = 'some-blog';
    }, /unknown source/);
  });

  it('rejects evidence that does not record what was published', () => {
    expectRejection((source) => {
      delete source.brands[0].domains[0].evidence[0].publishedValue;
    }, /no publishedValue/);
  });

  it('rejects a generic word as a distinctive token', () => {
    // Without this, alias "post" would flag postman.com and postgresql.org.
    expectRejection((source) => {
      source.brands[0].distinctiveTokens = ['bank'];
    }, /generic word/);
  });

  it('rejects an unknown review status', () => {
    expectRejection((source) => {
      source.brands[0].review.status = 'probably fine';
    }, /review\.status must be/);
  });

  it('rejects an approval with no named reviewer', () => {
    expectRejection((source) => {
      source.brands[0].review = {
        status: 'approved',
        evidenceInspected: true,
        reviewedOn: '2026-11-24',
        reviewDueOn: '2027-05-24',
      };
    }, /must name the reviewer/);
  });

  it('rejects an approval that never asserts the evidence was inspected', () => {
    // Approval means a human looked at the sources. It cannot happen by
    // omission, and it cannot be inherited from a template.
    expectRejection((source) => {
      source.brands[0].review = {
        status: 'approved',
        reviewedBy: 'someone',
        reviewedOn: '2026-11-24',
        reviewDueOn: '2027-05-24',
      };
    }, /evidenceInspected: true/);
  });

  it('rejects an approval with no next-review date', () => {
    expectRejection((source) => {
      source.brands[0].review = {
        status: 'approved',
        reviewedBy: 'someone',
        evidenceInspected: true,
        reviewedOn: '2026-11-24',
      };
    }, /needs an ISO reviewDueOn/);
  });

  it('rejects a review window that ends before it starts', () => {
    expectRejection((source) => {
      source.brands[0].review = {
        status: 'approved',
        reviewedBy: 'someone',
        evidenceInspected: true,
        reviewedOn: '2026-11-24',
        reviewDueOn: '2020-01-01',
      };
    }, /must be after reviewedOn/);
  });

  it('rejects a pending review with no prepared date', () => {
    expectRejection((source) => {
      source.brands[0].review = { status: 'pending' };
    }, /needs an ISO preparedOn/);
  });

  it('requires every source to declare a publishing institution', () => {
    expectRejection((source) => {
      delete source.sources['boi-zahav'].publisherId;
    }, /declares no publisherId/);
  });

  it('rejects two brands claiming the same domain', () => {
    expectRejection((source) => {
      source.brands[1].domains[0].domain = source.brands[0].domains[0].domain;
    }, /claimed by both/);
  });

  it('accepts the registry as it actually ships', () => {
    assert.doesNotThrow(() => buildRegistry(readBrandSource()));
  });

  it('the generic-token list covers the words that caused FP-2', () => {
    for (const token of ['bank', 'post', 'postal', 'mail', 'secure', 'login',
      'israel', 'pay', 'card', 'delivery', 'parcel', 'track', 'gov']) {
      assert.ok(GENERIC_TOKENS.has(token), `"${token}" should be generic`);
    }
  });
});

describe('the two gates the owner set', () => {
  it('counts PUBLISHERS, not publications', () => {
    assert.equal(REQUIRED_PUBLISHERS, 2);
  });

  it('usability is independence AND an approved review, for every domain', () => {
    const built = buildRegistry(readBrandSource());
    for (const brand of built.brands) {
      for (const record of brand.domains) {
        assert.equal(
          record.usable,
          record.publisherCount >= REQUIRED_PUBLISHERS &&
            record.thirdPartyPublisherCount >= 1 &&
            brand.reviewStatus === 'approved',
          `${record.domain} usability disagrees with its gates`,
        );
      }
    }
  });

  it('records every gate that blocks an unusable domain', () => {
    const built = buildRegistry(readBrandSource());
    const known = ['independence', 'third_party_corroboration', 'review'];
    for (const brand of built.brands) {
      for (const record of brand.domains) {
        // Empty exactly when usable: the two must never disagree, or the
        // engine would report a reason that does not exist, or none.
        assert.equal(
          record.blockedBy.length === 0,
          record.usable,
          `${record.domain} has blockedBy ${JSON.stringify(record.blockedBy)} ` +
            `but usable=${record.usable}`,
        );
        for (const gate of record.blockedBy) {
          assert.ok(known.includes(gate), `${record.domain}: unknown gate ${gate}`);
        }
      }
    }
  });

  it('leaves provisional domains listed, not deleted', () => {
    // Listing is fail-safe: it is what stops a real bank's real domain being
    // reported as an imitation of itself.
    assert.ok(
      BRAND_DOMAIN_COUNT > USABLE_DOMAIN_COUNT,
      'expected some domains to be listed below the gates',
    );
    assert.equal(BRAND_DOMAIN_COUNT, 15);
  });

  it('ships zero usable domains, because nothing has been reviewed', () => {
    assert.equal(USABLE_DOMAIN_COUNT, 0);
  });
});

describe('independence is counted over institutions, not documents', () => {
  it('two publications of one institution count as one publisher', () => {
    const built = buildRegistry(readBrandSource());
    const discount = built.brands
      .flatMap((brand) => brand.domains)
      .find((record) => record.domain === 'discountbank.co.il');
    assert.ok(discount !== undefined);
    assert.equal(discount.sourceCount, 2, 'named by two publications');
    assert.equal(discount.publisherCount, 1, 'but one institution');
    assert.equal(discount.independence, 'single_publisher');
    assert.equal(discount.usable, false);
  });

  it('the publisher of a securities filing is the filer, not the regulator', () => {
    // The question the owner asked about these sources, settled in the data.
    // Each document reads `לכבוד: רשות ניירות ערך` — "To: the Israel
    // Securities Authority" — so the ISA is the addressee and MAGNA its
    // platform. Were these attributed to the ISA, all three would collapse
    // into one publisher and corroborate nothing.
    const source = readBrandSource();
    const filings = {
      'magna-hapoalim-2022': 'bank-hapoalim',
      'magna-leumi-2024': 'bank-leumi',
      'magna-fibi-2010': 'first-international-bank',
    };
    for (const [id, publisherId] of Object.entries(filings)) {
      assert.equal(
        source.sources[id].publisherId,
        publisherId,
        `${id} must be attributed to the filing company`,
      );
      assert.equal(source.sources[id].attestation, 'first_party');
      // And the regulator's role is recorded, so a later maintainer does not
      // re-read the URL and conclude the ISA published it.
      assert.match(source.sources[id].filedWith, /Israel Securities Authority/);
      assert.match(source.sources[id].filedWith, /endorses nothing/);
    }
  });

  it('two genuinely distinct institutions reach independence', () => {
    // Proves the gate is a real test rather than a constant `false`: the
    // bank's own filing gives `fibi.co.il` a second institution, and the
    // review gate, being separate, still holds the record back.
    const built = buildRegistry(readBrandSource());
    const fibi = built.brands
      .flatMap((brand) => brand.domains)
      .find((record) => record.domain === 'fibi.co.il');
    assert.equal(fibi?.publisherCount, 2);
    assert.equal(fibi?.independence, 'independent');
    assert.equal(fibi?.usable, false);
    assert.deepEqual(fibi?.blockedBy, ['review']);
  });

  it('removing the filing returns the domain to single-publisher', () => {
    // The converse, so the test above cannot pass for an unrelated reason.
    const source = readBrandSource();
    for (const brand of source.brands) {
      for (const record of brand.domains ?? []) {
        record.evidence = record.evidence.filter(
          (item) => !item.source.startsWith('magna-'),
        );
      }
    }
    const built = buildRegistry(source);
    for (const brand of built.brands) {
      for (const record of brand.domains) {
        assert.equal(
          record.independence,
          'single_publisher',
          `${record.domain} should lose independence without the filings`,
        );
      }
    }
  });

  it('a securities filing alone cannot corroborate its own filer', () => {
    // Gate 1b at the level of the real data: strip the Bank of Israel and
    // the self-attestation is all that remains.
    const source = readBrandSource();
    for (const brand of source.brands) {
      for (const record of brand.domains ?? []) {
        record.evidence = record.evidence.filter((item) =>
          item.source.startsWith('magna-'),
        );
      }
      // Approve them, to isolate gate 1b from the review gate.
      brand.review = {
        status: 'approved',
        reviewedBy: 'test harness — NOT a real approval',
        evidenceInspected: true,
        reviewedOn: '2026-11-24',
        reviewDueOn: '2027-11-24',
      };
      brand.domains = (brand.domains ?? []).filter(
        (record) => record.evidence.length > 0,
      );
    }
    source.brands = source.brands.filter(
      (brand) => (brand.domains ?? []).length > 0,
    );
    const built = buildRegistry(source);
    assert.ok(built.brands.length > 0, 'expected the three filed domains');
    for (const brand of built.brands) {
      for (const record of brand.domains) {
        assert.equal(record.thirdPartyPublisherCount, 0);
        assert.equal(
          record.usable,
          false,
          `${record.domain} became usable on self-attestation alone`,
        );
        assert.ok(record.blockedBy.includes('third_party_corroboration'));
      }
    }
  });

  it('warns rather than failing on evidence that has aged', () => {
    // The 2010 FIBI filing. Whether a sixteen-year-old document still
    // supports a claim about today is the reviewer's judgement, so the build
    // surfaces the age and does not make the call.
    const built = buildRegistry(readBrandSource(), { today: '2026-11-24' });
    const aged = built.warnings.filter((warning: string) =>
      warning.includes('fibi.co.il'),
    );
    assert.equal(aged.length, 1, 'expected one stale-evidence warning');
    assert.match(aged[0], /2010-10-19/);
    assert.match(aged[0], /16 years old/);
    assert.match(aged[0], /weigh this before approving/);

    // And the dates are on the record, not only in the warning.
    const fibi = built.brands
      .flatMap((brand: { domains: { domain: string }[] }) => brand.domains)
      .find((record: { domain: string }) => record.domain === 'fibi.co.il');
    assert.equal(fibi?.oldestEvidenceOn, '2010-10-19');
    assert.equal(fibi?.newestEvidenceOn, '2010-10-19');
  });

  it('every shipped record is pending, with approval unsimulated', () => {
    const source = readBrandSource();
    for (const brand of source.brands) {
      assert.equal(
        brand.review.status,
        'pending',
        `${brand.id} claims approval in the source file`,
      );
      assert.equal(brand.review.reviewedBy, undefined);
      assert.match(brand.review.note, /NOT inspected or approved by the owner/);
    }
  });
});
