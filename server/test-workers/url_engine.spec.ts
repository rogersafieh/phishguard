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
  ADVERSARIAL,
  KNOWN_GAPS,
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
