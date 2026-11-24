// T335: the URL engine, inside workerd.
//
// The Node suite proves the engine's own logic. This one proves the
// assumptions the engine makes about its RUNTIME, which are the parts it did
// not write and cannot test by inspection:
//
//   - `new URL()` performs IDNA (Unicode host → punycode);
//   - it canonicalises obfuscated IPv4 and rejects bidi-control hosts;
//   - `\p{Script=…}` regex escapes exist and classify correctly;
//   - the Public Suffix List tables build and answer the same way.
//
// If workerd and Node ever disagree on any of these, the engine's findings
// would differ between the test suite and production. That is exactly the
// class of bug this file exists to catch.

import { describe, expect, it } from 'vitest';

import { analyseUrlsInText } from '../src/url/index.ts';
import { normaliseUrl } from '../src/url/normalise.ts';
import {
  PUBLIC_SUFFIX_LIST_VERSION,
  publicSuffixOf,
  registrableDomainOf,
} from '../src/url/psl.ts';
import { mixedScriptLabels } from '../src/url/script.ts';
import {
  CONFUSABLES_VERSION,
  areConfusable,
  skeleton,
} from '../src/url/skeleton.ts';
import { prototypeCount } from '../src/url/skeleton.ts';
import { CONFUSABLES_ENTRY_COUNT } from '../src/url/data/unicode/confusables_map.ts';
import { usableAnchorCount } from '../src/url/brand.ts';
import {
  BRANDS,
  BRAND_DOMAIN_COUNT,
  BRAND_ENTRY_COUNT,
  USABLE_DOMAIN_COUNT,
} from '../src/url/data/brands/brand_registry.ts';
import {
  ADVERSARIAL,
  BRAND_ADVERSARIAL,
  BRAND_LEGITIMATE,
  KNOWN_GAPS,
  approvedRegistryForTest,
  LEGITIMATE,
  PROSE,
} from '../test/url/corpus.ts';

function indicatorCodes(text: string): string[] {
  return analyseUrlsInText(text)
    .urls.flatMap((url) => url.evidence)
    .filter((item) => item.kind === 'suspicious_indicator')
    .map((item) => item.code);
}

describe('workerd implements the URL behaviour the engine relies on', () => {
  it('performs IDNA: a Unicode host becomes punycode', () => {
    expect(new URL('https://аррӏе.com/login').hostname).toBe(
      'xn--80ak6aa92e.com',
    );
    expect(new URL('https://раypal.com').hostname).toBe('xn--ypal-43d9g.com');
  });

  it('round-trips an already-punycoded host unchanged', () => {
    expect(new URL('https://xn--80ak6aa92e.com/x').hostname).toBe(
      'xn--80ak6aa92e.com',
    );
  });

  it('punycodes the Hebrew TLD', () => {
    const host = new URL('https://ישראל.ישראל/').hostname;
    expect(host.startsWith('xn--')).toBe(true);
    expect(host.split('.').every((label) => label.startsWith('xn--'))).toBe(true);
  });

  it('keeps the host of a double-@ URL', () => {
    const url = new URL('https://user:pass@evil.com@bank.co.il/');
    expect(url.hostname).toBe('bank.co.il');
  });

  it('canonicalises an obfuscated IPv4 address', () => {
    expect(new URL('http://0x7f.0.0.1/').hostname).toBe('127.0.0.1');
  });

  it('rejects a host carrying bidi control characters', () => {
    expect(() => new URL('https://bank‮moc.li‬/x')).toThrow();
  });

  it('supports Unicode script property escapes', () => {
    expect(/\p{Script=Cyrillic}/u.test('раypal')).toBe(true);
    expect(/\p{Script=Hebrew}/u.test('ישראל')).toBe(true);
    expect(/\p{Script=Arabic}/u.test('مثال')).toBe(true);
    expect(/\p{Script=Cyrillic}/u.test('paypal')).toBe(false);
  });

  it('classifies mixed-script labels the same way Node does', () => {
    expect(mixedScriptLabels('раypal.com').map((m) => m.label)).toEqual([
      'раypal',
    ]);
    // Single-script labels are normal and must stay unflagged.
    expect(mixedScriptLabels('ישראל.ישראל')).toEqual([]);
    expect(mixedScriptLabels('paypal.com')).toEqual([]);
  });

  it('supports regex lookbehind, which extraction depends on', () => {
    expect(/(?<!@)\bexample\.com\b/.test('go to example.com')).toBe(true);
    expect(/(?<![\p{L}@])example\.com/u.test('user@example.com')).toBe(false);
  });

  it('splits userinfo from the host the same way Node does', () => {
    // Which part is userinfo and which is the host comes from the runtime's
    // parser, and the privacy of `unparsedSample` depends on getting that
    // split right — so it is checked here, not only under Node.
    const url = new URL('https://alice:SECRET_PASSWORD@example.com/private');
    expect(url.username).toBe('alice');
    expect(url.hostname).toBe('example.com');
    // Several @ symbols: everything before the LAST one is userinfo.
    const many = new URL('https://alice:SECRET_PASSWORD@evil.example@bank.co.il/');
    expect(many.hostname).toBe('bank.co.il');
    expect(decodeURIComponent(many.password)).toBe(
      'SECRET_PASSWORD@evil.example',
    );
  });
});

describe('M2a: the confusable skeleton behaves the same in workerd', () => {
  // The skeleton transform leans on two runtime services: NFD normalisation
  // and String.fromCodePoint over astral planes (the table is full of
  // mathematical alphanumerics above U+FFFF). Neither is this code's own, so
  // asserting them only under Node would leave the headline capability
  // unverified where it actually runs.
  it('loads the whole vendored table', () => {
    expect(prototypeCount()).toBe(CONFUSABLES_ENTRY_COUNT);
    expect(CONFUSABLES_VERSION).toBe('18.0.0');
  });

  it('supports NFD normalisation', () => {
    expect('é'.normalize('NFD')).toBe('é');
    expect('é'.normalize('NFD').length).toBe(2);
  });

  it('round-trips astral code points, which the table uses heavily', () => {
    // U+1D426 MATHEMATICAL BOLD SMALL M is one of the many astral sources
    // that map to `rn`.
    expect(String.fromCodePoint(0x1d426)).toBe('\u{1D426}');
    expect(skeleton('\u{1D426}')).toBe('rn');
  });

  it('collapses a Cyrillic homograph onto its Latin prototype', () => {
    expect(skeleton('аррӏе')).toBe(skeleton('apple'));
    expect(areConfusable('аррӏе', 'apple')).toBe(true);
  });

  it('maps m to rn, which is what closes the rn/m class', () => {
    expect(skeleton('bankleumi')).toBe(skeleton('bankleurni'));
    expect(areConfusable('bankleumi', 'bankleurni')).toBe(true);
  });

  it('does not collapse genuinely different names', () => {
    expect(areConfusable('fibi', 'mercantile')).toBe(false);
    expect(areConfusable('leumi', 'hapoalim')).toBe(false);
    expect(areConfusable('fibi', 'fibi')).toBe(false);
  });

  it('is idempotent, so a single mapping pass is correct', () => {
    for (const value of ['аррӏе', 'bankleumi', 'ＧＯＶ', 'mercantile']) {
      expect(skeleton(skeleton(value))).toBe(skeleton(value));
    }
  });
});

describe('M2a: the brand registry in workerd', () => {
  // The SHIPPED registry has zero usable domains: no human has reviewed any
  // record, and most are additionally short of an independent publisher.
  // Detection is therefore proven against the approved fixture, exactly as
  // under Node, and the shipped registry's silence is asserted separately
  // below.
  const registry = approvedRegistryForTest();

  function codesWith(text: string): string[] {
    return analyseUrlsInText(text, { registry })
      .urls.flatMap((url) => url.evidence)
      .filter((item) => item.kind === 'suspicious_indicator')
      .map((item) => item.code);
  }

  it('loads with the same counts as under Node', () => {
    expect(BRAND_ENTRY_COUNT).toBeGreaterThan(0);
    expect(BRAND_DOMAIN_COUNT).toBeGreaterThan(0);
    expect(usableAnchorCount()).toBe(USABLE_DOMAIN_COUNT);
  });

  it('ships zero usable domains until reviewed', () => {
    expect(USABLE_DOMAIN_COUNT).toBe(0);
    for (const brand of BRANDS) {
      expect(brand.reviewStatus).toBe('pending');
      expect(brand.reviewedBy).toBeNull();
    }
  });

  it('produces no attribution from the shipped, unreviewed registry', () => {
    const evidence =
      analyseUrlsInText('https://www.fibi.co.il/private').urls[0]?.evidence ??
      [];
    expect(evidence.some((item) => item.kind === 'attribution')).toBe(false);
    expect(evidence.map((item) => item.code)).toContain(
      'brand_registry_coverage',
    );
  });

  it('attributes an approved brand domain, without claiming safety', () => {
    const evidence =
      analyseUrlsInText('https://www.fibi.co.il/private', { registry })
        .urls[0]?.evidence ?? [];
    const attribution = evidence.find((item) => item.kind === 'attribution');
    expect(attribution?.code).toBe('brand_domain_attribution');
    expect(attribution?.basis).toMatch(/not a statement that the link is safe/i);
    expect(attribution?.basis).toMatch(/independent publishing institutions/i);
    // Nor claiming present-day control, which a dated source cannot show.
    expect(attribution?.basis).toMatch(/not a live ownership check/i);
    // And naming which voices are the organisation's own.
    expect(attribution?.basis).toMatch(/the organisation's own filing/i);
  });

  it('counts the banks\' own filings as publishers, not as third parties', () => {
    // The governance model, asserted in the runtime that ships. The three
    // domains a bank's own securities filing corroborates have cleared
    // independence; none has cleared review.
    const independent = BRANDS.flatMap((brand) => brand.domains)
      .filter((record) => record.independence === 'independent')
      .map((record) => record.domain)
      .sort();
    expect(independent).toEqual([
      'bankhapoalim.co.il',
      'fibi.co.il',
      'leumi.co.il',
    ]);
    for (const record of BRANDS.flatMap((brand) => brand.domains)) {
      expect(record.usable).toBe(false);
      expect(record.blockedBy).toContain('review');
      // Self-attestation never counts towards third-party corroboration, so
      // no domain may claim more third parties than publishers.
      expect(record.thirdPartyPublisherCount).toBeLessThanOrEqual(
        record.publisherCount,
      );
    }
  });

  it('detects the rn/m impersonation of an approved brand', () => {
    expect(codesWith('https://rnercantile.co.il/login')).toContain(
      'brand_confusable_host',
    );
  });

  it('detects a cross-script homograph via the host as written', () => {
    // The canonical host here is punycode, so this only works because the
    // raw spelling is skeletonised too.
    expect(codesWith('https://discountbаnk.co.il/he/login')).toContain(
      'brand_confusable_host',
    );
  });

  it('never flags a domain the registry lists, reviewed or not', () => {
    for (const brand of BRANDS) {
      for (const record of brand.domains) {
        for (const options of [{}, { registry }]) {
          const codes = analyseUrlsInText(`https://${record.domain}/`, options)
            .urls.flatMap((url) => url.evidence)
            .filter((item) => item.kind === 'suspicious_indicator')
            .map((item) => item.code)
            .filter((code) => code.startsWith('brand_'));
          expect(codes).toEqual([]);
        }
      }
    }
  });

  it('applies the Israeli zone policy', () => {
    const codes = (
      analyseUrlsInText('https://www.gov.il/he/service/renew-passport')
        .urls[0]?.evidence ?? []
    ).map((item) => item.code);
    expect(codes).toContain('il_restricted_zone');
  });

  it('rejects a Hebrew .il label that the rules forbid', () => {
    // Zone policy comes from published registration rules, not the registry,
    // so it works regardless of review status.
    expect(indicatorCodes('https://בָּנק.co.il/')).toContain(
      'invalid_hebrew_il_label',
    );
  });

  it('still emits no risk score of any kind', () => {
    const serialised = JSON.stringify(
      analyseUrlsInText('https://rnercantile.co.il/login', { registry }),
    );
    for (const forbidden of ['score', 'risk', 'confidence', 'probability']) {
      expect(serialised.toLowerCase()).not.toContain(forbidden);
    }
  });
});

describe('credentials stay out of the output in workerd', () => {
  it('redacts userinfo from unparsedSample', () => {
    const result = analyseUrlsInText(
      'https://alice:SECRET_PASSWORD@bank‮moc.li‬/x',
    );
    const sample = result.urls[0]?.unparsedSample ?? '';
    expect(sample).not.toContain('SECRET_PASSWORD');
    expect(sample).not.toContain('alice');
    expect(sample).toContain('[userinfo-removed]@');
  });

  it('keeps the userinfo_present indicator while dropping the content', () => {
    const result = analyseUrlsInText(
      'https://alice:SECRET_PASSWORD@example.com/private',
    );
    const serialised = JSON.stringify(result);
    expect(serialised).not.toContain('SECRET_PASSWORD');
    expect(serialised).not.toContain('alice');
    expect(result.urls[0]?.evidence.map((item) => item.code)).toContain(
      'userinfo_present',
    );
  });
});

describe('the Public Suffix List behaves identically in workerd', () => {
  it('builds its tables and reports the vendored version', () => {
    expect(PUBLIC_SUFFIX_LIST_VERSION).toMatch(/^\d{4}-\d{2}-\d{2}_/);
  });

  it('answers the cases this product depends on', () => {
    expect(publicSuffixOf('bankleumi.co.il')).toBe('co.il');
    expect(registrableDomainOf('www.bankleumi.co.il')).toBe('bankleumi.co.il');
    expect(registrableDomainOf('bank.co.il.evil.ru')).toBe('evil.ru');
    expect(registrableDomainOf('co.il')).toBeNull();
    expect(registrableDomainOf('192.0.2.10')).toBeNull();
  });

  it('handles wildcard and exception rules', () => {
    // `*.ck` makes `test.ck` a public suffix, so the registrable domain has
    // three labels; `!www.ck` is the exception that makes `www.ck` itself
    // registrable. These mirror the list's own published vectors.
    expect(registrableDomainOf('b.test.ck')).toBe('b.test.ck');
    expect(registrableDomainOf('a.b.test.ck')).toBe('b.test.ck');
    expect(registrableDomainOf('test.ck')).toBeNull();
    expect(registrableDomainOf('www.ck')).toBe('www.ck');
    expect(registrableDomainOf('www.www.ck')).toBe('www.ck');
  });

  it('resolves internationalised rules, which are punycoded at build time', () => {
    const host = new URL('https://example.公司.cn/').hostname;
    expect(registrableDomainOf(host)).toBe(host);
  });
});

describe('normalisation produces the same facts as under Node', () => {
  it('extracts host-level facts', () => {
    const result = normaliseUrl('https://WWW.BankLeumi.CO.IL/private');
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.url.host).toBe('www.bankleumi.co.il');
    expect(result.url.registrableDomain).toBe('bankleumi.co.il');
    expect(result.url.subdomainLabels).toEqual(['www']);
  });

  it('reports a parse failure rather than dropping the URL', () => {
    const result = normaliseUrl('https://bank‮moc.li‬/x');
    expect(result.ok).toBe(false);
    if (result.ok) return;
    expect(result.reason).toBe('parse_failed');
  });

  it('never carries the path, query or fragment', () => {
    const result = normaliseUrl('https://example.com/reset/TOKEN?otp=998877#f');
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    const serialised = JSON.stringify(result.url);
    expect(serialised).not.toContain('TOKEN');
    expect(serialised).not.toContain('998877');
  });
});

describe('the whole corpus, re-run in workerd', () => {
  it.each(ADVERSARIAL.map((c) => [c.why, c.text, c.expect] as const))(
    'adversarial: %s',
    (_why, text, expected) => {
      const codes = indicatorCodes(text);
      expect(codes.length).toBeGreaterThan(0);
      if (expected !== undefined) {
        expect(codes).toContain(expected);
      }
    },
  );

  it.each(LEGITIMATE.map((c) => [c.why, c.text] as const))(
    'legitimate: %s',
    (_why, text) => {
      expect(indicatorCodes(text)).toEqual([]);
    },
  );

  it.each(PROSE.map((c) => [c.why, c.text] as const))(
    'prose: %s',
    (_why, text) => {
      expect(analyseUrlsInText(text).urls).toEqual([]);
    },
  );

  it.each(KNOWN_GAPS.map((c) => [c.why, c.text] as const))(
    'known gap still reports the URL: %s',
    (_why, text) => {
      // Asserts only what is CORRECT today: the URL is reported, not silently
      // dropped. It deliberately does NOT assert the absence of a finding,
      // which would lock the gap in place.
      expect(analyseUrlsInText(text).urls).toHaveLength(1);
    },
  );

  it.each(BRAND_ADVERSARIAL.map((c) => [c.why, c.text, c.expect] as const))(
    'brand adversarial: %s',
    (_why, text, expected) => {
      // Against the approved fixture: the shipped registry is unreviewed and
      // single-publisher, so it anchors nothing.
      const codes = analyseUrlsInText(text, {
        registry: approvedRegistryForTest(),
      })
        .urls.flatMap((url) => url.evidence)
        .filter((item) => item.kind === 'suspicious_indicator')
        .map((item) => item.code);
      expect(codes.length).toBeGreaterThan(0);
      if (expected !== undefined) {
        expect(codes).toContain(expected);
      }
    },
  );

  it.each(BRAND_LEGITIMATE.map((c) => [c.why, c.text] as const))(
    'brand legitimate (no M2a indicator, even once approved): %s',
    (_why, text) => {
      // Scoped to M2a's own sources: M1's indicators on a given host are
      // pinned by M1's tests, including the documented CDN case. Run against
      // the APPROVED fixture, which is the harder case — a provisional
      // registry trivially flags nothing.
      const m2a = analyseUrlsInText(text, {
        registry: approvedRegistryForTest(),
      })
        .urls.flatMap((url) => url.evidence)
        .filter(
          (item) =>
            item.kind === 'suspicious_indicator' &&
            (item.source === 'brand_registry' ||
              item.source === 'unicode_confusables' ||
              item.source === 'il_zone_policy'),
        )
        .map((item) => item.code);
      expect(m2a).toEqual([]);
    },
  );
});

describe('zero network, in the runtime that actually has a network', () => {
  it('analyses the corpus with fetch sabotaged', () => {
    const globals = globalThis as unknown as Record<string, unknown>;
    const realFetch = globals['fetch'];
    globals['fetch'] = () => {
      throw new Error('the URL engine attempted a fetch inside workerd');
    };
    try {
      for (const testCase of [...ADVERSARIAL, ...LEGITIMATE, ...PROSE]) {
        analyseUrlsInText(testCase.text);
      }
    } finally {
      globals['fetch'] = realFetch;
    }
  });
});
