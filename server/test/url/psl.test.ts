// The Public Suffix List implementation, checked against the list's OWN test
// vectors.
//
// WHY THE OFFICIAL VECTORS
// ------------------------
// Hand-written PSL tests tend to encode the author's idea of the algorithm,
// which is the thing most likely to be wrong — wildcard rules, exception
// rules and the implicit `*` are all easy to get subtly backwards, and a
// subtle error here makes every later "deceptive subdomain" finding wrong.
// `tests/test_psl.txt` from the list itself is the only neutral referee.

import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import {
  PUBLIC_SUFFIX_LIST_VERSION,
  publicSuffixOf,
  registrableDomainOf,
} from '../../src/url/psl.ts';

const here = dirname(fileURLToPath(import.meta.url));
const vectors = readFileSync(join(here, 'fixtures', 'test_psl.txt'), 'utf8');

interface Vector {
  readonly input: string | null;
  readonly expected: string | null;
}

/// Parses `checkPublicSuffix('a.b', 'b');` lines out of the official file.
function parseVectors(source: string): readonly Vector[] {
  const parsed: Vector[] = [];
  const call = /checkPublicSuffix\((null|'(?:[^']*)'),\s*(null|'(?:[^']*)')\);/;
  for (const line of source.split('\n')) {
    // The file comments out the cases for non-Internet TLDs such as `.local`,
    // which an implementation is NOT expected to special-case. Matching
    // inside a comment would assert the opposite of what the list says.
    if (line.trim().startsWith('//')) {
      continue;
    }
    const match = call.exec(line);
    if (match === null) {
      continue;
    }
    parsed.push({ input: unquote(match[1]), expected: unquote(match[2]) });
  }
  return parsed;
}

function unquote(value: string | undefined): string | null {
  if (value === undefined || value === 'null') {
    return null;
  }
  return value.slice(1, -1);
}

/// The vectors give internationalised names in Unicode; the engine works on
/// the canonical (punycode) form the URL parser produces, so both sides are
/// converted the same way before comparison.
function toAscii(host: string | null): string | null {
  if (host === null) {
    return null;
  }
  try {
    return new URL(`https://${host}`).hostname.toLowerCase();
  } catch {
    return host.toLowerCase();
  }
}

describe('Public Suffix List, official vectors', () => {
  const parsed = parseVectors(vectors);

  it('parsed a meaningful number of vectors', () => {
    // The file ships 82 `checkPublicSuffix` calls, 4 of which are commented
    // out (the non-Internet `.local` cases). A sharp lower bound catches a
    // parser regression that would silently assert nothing at all.
    assert.equal(parsed.length, 78, 'vector count changed with the fixture');
  });

  for (const { input, expected } of parsed) {
    if (input === null) {
      continue;
    }
    it(`${input} → ${expected ?? 'null'}`, () => {
      // A leading dot or an empty label is not a hostname; the URL parser
      // rejects those outright, and so does the engine.
      const ascii = input.startsWith('.') ? input : toAscii(input);
      assert.equal(registrableDomainOf(ascii ?? input), toAscii(expected));
    });
  }
});

describe('the cases this product depends on', () => {
  it('co.il is a public suffix, not a registrable domain', () => {
    assert.equal(publicSuffixOf('bankleumi.co.il'), 'co.il');
    assert.equal(registrableDomainOf('co.il'), null);
    assert.equal(registrableDomainOf('bankleumi.co.il'), 'bankleumi.co.il');
    assert.equal(registrableDomainOf('www.bankleumi.co.il'), 'bankleumi.co.il');
  });

  it('every .il second level the registry uses resolves correctly', () => {
    for (const suffix of ['co.il', 'org.il', 'ac.il', 'gov.il', 'net.il']) {
      assert.equal(
        registrableDomainOf(`example.${suffix}`),
        `example.${suffix}`,
        suffix,
      );
    }
  });

  it('the deceptive-subdomain case comes out right', () => {
    // The whole point: the recognisable name is NOT the registered one.
    assert.equal(registrableDomainOf('bank.co.il.evil.ru'), 'evil.ru');
    assert.equal(registrableDomainOf('israelpost.co.il.verify-pay.top'), 'verify-pay.top');
  });

  it('dot counting would get these wrong, which is why the list exists', () => {
    assert.equal(registrableDomainOf('example.com'), 'example.com');
    assert.equal(registrableDomainOf('example.co.il'), 'example.co.il');
    assert.equal(registrableDomainOf('a.b.c.example.com'), 'example.com');
  });

  it('the Hebrew IDN TLD is listed', () => {
    const host = new URL('https://ישראל.ישראל/').hostname;
    assert.match(host, /^xn--/, 'the parser should give punycode');
    assert.equal(registrableDomainOf(host), host);
  });

  it('IP literals have no registrable domain', () => {
    assert.equal(registrableDomainOf('192.0.2.10'), null);
    assert.equal(publicSuffixOf('[::1]'), null);
  });

  it('reports the vendored list version', () => {
    assert.match(PUBLIC_SUFFIX_LIST_VERSION, /^\d{4}-\d{2}-\d{2}_/);
  });
});
