// Canonicalisation, including the three defects measured against the shipped
// Flutter client (specs/003-url-verification/research.md §1).
//
// These are not hypothetical inputs. Each one was run through Dart's `Uri` and
// through the WHATWG parser, and they disagreed. The assertions below are the
// reason host normalisation moved to the server.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { normaliseUrl } from '../../src/url/normalise.ts';

function ok(input: string) {
  const result = normaliseUrl(input);
  assert.ok(result.ok, `expected ${input} to normalise`);
  return result.url;
}

describe('defects the client has today', () => {
  it('D1: a Cyrillic host becomes punycode, not percent-encoded bytes', () => {
    // Dart gives %D0%B0%D1%80%D1%80%D3%8F%D0%B5.com — which no check can use.
    const url = ok('https://аррӏе.com/login');
    assert.equal(url.host, 'xn--80ak6aa92e.com');
    assert.deepEqual(url.punycodeLabels, ['xn--80ak6aa92e']);
  });

  it('D2: the double-@ URL parses instead of disappearing', () => {
    // Dart's Uri.tryParse returns null here, so the shipped client drops the
    // URL and reports nothing at all.
    const url = ok('https://user:pass@evil.com@bank.co.il/');
    assert.equal(url.host, 'bank.co.il');
    assert.equal(url.hasUserinfo, true);
    assert.equal(url.userinfoHasHostShape, true);
  });

  it('D3: an obfuscated IPv4 is canonicalised before anything judges it', () => {
    const url = ok('http://0x7f.0.0.1/admin');
    assert.equal(url.host, '127.0.0.1');
    assert.equal(url.hostType, 'ipv4');
    assert.equal(url.registrableDomain, null);
  });
});

describe('host facts', () => {
  it('lowercases and finds the registrable domain', () => {
    const url = ok('https://WWW.BankLeumi.CO.IL/private');
    assert.equal(url.host, 'www.bankleumi.co.il');
    assert.equal(url.registrableDomain, 'bankleumi.co.il');
    assert.equal(url.publicSuffix, 'co.il');
    assert.deepEqual(url.subdomainLabels, ['www']);
    assert.equal(url.suffixListed, true);
  });

  it('separates subdomains from the registered name', () => {
    const url = ok('http://bank.co.il.evil.ru/login');
    assert.equal(url.registrableDomain, 'evil.ru');
    assert.deepEqual(url.subdomainLabels, ['bank', 'co', 'il']);
  });

  it('marks an unlisted suffix instead of guessing', () => {
    const url = ok('https://host.example.invalidtld/');
    assert.equal(url.suffixListed, false);
  });

  it('records IPv6 as an address', () => {
    const url = ok('https://[::1]/x');
    assert.equal(url.hostType, 'ipv6');
    assert.equal(url.registrableDomain, null);
  });

  it('records an explicit port and the plain-http scheme', () => {
    const url = ok('http://example.com:8080/x');
    assert.equal(url.port, 8080);
    assert.equal(url.scheme, 'http');
  });

  it('a default port is not an explicit port', () => {
    assert.equal(ok('https://example.com:443/x').port, null);
  });

  it('sees a hostname hiding in the path', () => {
    assert.equal(ok('https://evil.ru/bankleumi.co.il/login').pathHasHostShape, true);
    assert.equal(ok('https://evil.ru/login').pathHasHostShape, false);
  });
});

describe('failures are explained, never swallowed', () => {
  it('a bidi-override host is a parse failure, not a dropped URL', () => {
    const result = normaliseUrl('https://bank‮moc.li‬/x');
    assert.equal(result.ok, false);
    assert.ok(!result.ok && result.reason === 'parse_failed');
  });

  it('javascript: is reported as an unsupported scheme', () => {
    const result = normaliseUrl('javascript:alert(1)');
    assert.ok(!result.ok);
    assert.equal(result.reason, 'unsupported_scheme');
    assert.equal(result.scheme, 'javascript');
  });

  it('data: is reported as an unsupported scheme', () => {
    const result = normaliseUrl('data:text/html;base64,PHNjcmlwdD4=');
    assert.ok(!result.ok);
    assert.equal(result.reason, 'unsupported_scheme');
  });
});

describe('characters that disappear during canonicalisation', () => {
  it('fullwidth letters normalise to ASCII, so written ≠ contacted', () => {
    // `ＧＯＶ.il` is not `GOV.il` on screen, but it is after UTS-46 mapping.
    // Recorded as an observation: the written form and the contacted form
    // differ. On its own that is not evidence of fraud.
    const url = ok('https://ＧＯＶ.il/');
    assert.equal(url.host, 'gov.il');
    assert.deepEqual(url.punycodeLabels, []);
  });
});

describe('privacy of the normalised shape', () => {
  it('path, query and fragment contents never appear in the result', () => {
    const url = ok('https://example.com/reset/TOKEN-SECRET?otp=998877#frag');
    const serialised = JSON.stringify(url);
    assert.ok(!serialised.includes('TOKEN-SECRET'));
    assert.ok(!serialised.includes('998877'));
    assert.ok(!serialised.includes('frag'));
    // Shape, not content, is what the rules need.
    assert.equal(url.pathSegmentCount, 2);
    assert.equal(url.hasQuery, true);
    assert.equal(url.hasFragment, true);
  });
});
