// The acceptance criteria for M1, stated as false-negative and
// false-positive budgets over a fixed corpus.
//
// Both budgets are ZERO, which is only an honest bar because the corpus is
// small and hand-picked. It is not a claim about accuracy in the wild; it is a
// ratchet: once a case is in here, the behaviour cannot silently regress.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { analyseUrlsInText } from '../../src/url/index.ts';
import type { UrlEvidence } from '../../src/url/index.ts';
import {
  ADVERSARIAL,
  DOCUMENTED_FALSE_POSITIVE_MODES,
  KNOWN_GAPS,
  LEGITIMATE,
  PROSE,
  PSL_RESOLVES_THESE,
} from './corpus.ts';

function indicators(text: string): UrlEvidence[] {
  const result = analyseUrlsInText(text);
  return result.urls.flatMap((url) =>
    url.evidence.filter((item) => item.kind === 'suspicious_indicator'),
  );
}

describe('adversarial corpus: no false negatives', () => {
  for (const testCase of ADVERSARIAL) {
    it(testCase.why, () => {
      const found = indicators(testCase.text);
      assert.ok(
        found.length > 0,
        `expected a suspicious indicator, got none for: ${testCase.text}`,
      );
      if (testCase.expect !== undefined) {
        assert.ok(
          found.some((item) => item.code === testCase.expect),
          `expected ${testCase.expect}, got [${found.map((f) => f.code).join(', ')}]`,
        );
      }
    });
  }

  it('every adversarial case names a source and a version', () => {
    for (const testCase of ADVERSARIAL) {
      for (const item of indicators(testCase.text)) {
        assert.ok(item.source.length > 0, 'source must be set');
        assert.ok(item.sourceVersion.length > 0, 'sourceVersion must be set');
        assert.ok(item.basis.length > 0, 'basis must explain the finding');
      }
    }
  });
});

describe('legitimate corpus: no false positives', () => {
  for (const testCase of LEGITIMATE) {
    it(testCase.why, () => {
      const found = indicators(testCase.text);
      assert.deepEqual(
        found.map((item) => item.code),
        [],
        `legitimate URL was flagged: ${testCase.text}`,
      );
    });
  }

  it('a legitimate URL still yields an explicit "nothing found"', () => {
    // The point of the `unknown` kind: an empty evidence list would read as
    // "clean" to the next person who sees it.
    const result = analyseUrlsInText(LEGITIMATE[0]?.text ?? '');
    const first = result.urls[0];
    assert.ok(first !== undefined);
    assert.ok(
      first.evidence.some((item) => item.code === 'no_evidence_found'),
      'expected an explicit no_evidence_found item',
    );
  });

  it('"nothing found" never claims the link is safe', () => {
    const result = analyseUrlsInText('https://www.bankleumi.co.il/');
    const absence = result.urls[0]?.evidence.find(
      (item) => item.code === 'no_evidence_found',
    );
    assert.ok(absence !== undefined);
    assert.equal(absence.kind, 'unknown');
    assert.match(absence.basis, /not a statement that the link is safe/i);
  });
});

describe('prose corpus: ordinary sentences are not URLs', () => {
  for (const testCase of PROSE) {
    it(testCase.why, () => {
      const result = analyseUrlsInText(testCase.text);
      assert.deepEqual(
        result.urls.map((url) => url.host ?? url.unparsedSample),
        [],
        `prose was read as a URL: ${testCase.text}`,
      );
    });
  }
});

describe('known gaps: future acceptance tests, not pinned behaviour', () => {
  // These assert the behaviour M2 OWES, marked `todo` so the suite reports
  // them as outstanding work without failing today. They deliberately do NOT
  // assert that nothing is found: locking in "finds nothing" would turn a
  // temporary gap into a permanent requirement, and the day the brand
  // registry closes one of these, nothing should have to be deleted.
  for (const testCase of KNOWN_GAPS) {
    it(
      `M2 must catch: ${testCase.why}`,
      { todo: 'needs the brand registry (M2 / T325-T327)' },
      () => {
        assert.ok(
          indicators(testCase.text).length > 0,
          'expected a suspicious indicator once the brand registry exists',
        );
      },
    );
  }

  it('what IS required today: the URL is still reported, never silence', () => {
    for (const testCase of KNOWN_GAPS) {
      const result = analyseUrlsInText(testCase.text);
      assert.equal(
        result.urls.length,
        1,
        `the URL itself must still be reported: ${testCase.text}`,
      );
      assert.ok(
        result.urls[0]?.host !== null,
        'the host must be canonicalised even when no rule fires',
      );
    }
  });
});

describe('documented false-positive modes', () => {
  // The indicator is correct about the structure; the cause can be innocent.
  // Recorded with a test so the behaviour is a known property rather than a
  // field surprise.
  for (const testCase of DOCUMENTED_FALSE_POSITIVE_MODES) {
    it(testCase.why, () => {
      const found = indicators(testCase.text);
      assert.ok(
        found.some((item) => item.code === testCase.expect),
        `expected ${testCase.expect} to fire on this benign shape too`,
      );
    });
  }

  it('the finding says out loud that CDN and proxy hosts look the same', () => {
    const found = indicators(
      'https://www.example.com.edge.acme-cdn.net/assets/app.js',
    ).find((item) => item.code === 'embedded_domain_in_subdomain');
    assert.ok(found !== undefined);
    assert.match(found.basis, /CDN, reverse-proxy and hosting-platform/);
    assert.match(found.basis, /reason to look, not a conclusion/);
  });

  for (const testCase of PSL_RESOLVES_THESE) {
    it(`the Public Suffix List already prevents one: ${testCase.why}`, () => {
      assert.deepEqual(
        indicators(testCase.text).map((item) => item.code),
        [],
        'a listed provider suffix should make this a non-finding',
      );
    });
  }
});

describe('every code keeps the kind it was designed with', () => {
  // The guard behind correction 3 and correction 4: a structural observation
  // must not drift into being an indicator (or a verdict) through a later
  // edit. If a code's meaning genuinely changes, this table changes with it,
  // deliberately and visibly.
  const EXPECTED_KIND: Record<string, string> = {
    url_parse_failed: 'limitation',
    unsupported_scheme: 'limitation',
    public_suffix_unknown: 'limitation',
    destination_not_visible: 'limitation',
    too_many_urls: 'limitation',
    punycode_host: 'observation',
    idn_host: 'observation',
    shortened_link: 'observation',
    insecure_scheme: 'observation',
    non_default_port: 'observation',
    subdomain_depth: 'observation',
    hostlike_string_in_path: 'observation',
    bidi_control_in_url: 'suspicious_indicator',
    userinfo_present: 'suspicious_indicator',
    userinfo_hostlike: 'suspicious_indicator',
    raw_ip_host: 'suspicious_indicator',
    mixed_script_label: 'suspicious_indicator',
    embedded_domain_in_subdomain: 'suspicious_indicator',
    no_evidence_found: 'unknown',
  };

  it('holds across every case the corpus exercises', () => {
    const seen = new Set<string>();
    const everything = [
      ...ADVERSARIAL,
      ...LEGITIMATE,
      ...KNOWN_GAPS,
      ...DOCUMENTED_FALSE_POSITIVE_MODES,
      { text: 'http://example.com:8080/x', why: 'port + http' },
      { text: 'https://a.b.c.d.example.com/x', why: 'depth' },
      { text: 'https://evil.ru/bankleumi.co.il/login', why: 'host in path' },
      { text: 'https://host.example.invalidtld/', why: 'unlisted suffix' },
      { text: 'javascript:alert(1)', why: 'scheme' },
      {
        text: 'https://ＧＯＶ.il/',
        why: 'fullwidth letters normalise away to ASCII',
      },
      {
        text: Array.from({ length: 25 }, (_, i) => `https://e${i}.com/`).join(' '),
        why: 'volume cap',
      },
    ];

    for (const testCase of everything) {
      const result = analyseUrlsInText(testCase.text);
      const items = [
        ...result.messageEvidence,
        ...result.urls.flatMap((url) => url.evidence),
      ];
      for (const item of items) {
        seen.add(item.code);
        assert.equal(
          item.kind,
          EXPECTED_KIND[item.code],
          `${item.code} must stay "${EXPECTED_KIND[item.code]}", got "${item.kind}"`,
        );
      }
    }

    // Every code in the table must actually be reachable, or the table is
    // documenting a rule that no longer exists.
    for (const code of Object.keys(EXPECTED_KIND)) {
      assert.ok(seen.has(code), `${code} was never produced by the corpus`);
    }
  });

  it('no observation or limitation is ever a verdict', () => {
    for (const [code, kind] of Object.entries(EXPECTED_KIND)) {
      assert.notEqual(
        kind,
        'verified_malicious',
        `${code} must not be a malicious verdict`,
      );
    }
  });
});

describe('the rules the owner set, as executable assertions', () => {
  it('rule 3: shortened links produce no indicator', () => {
    assert.deepEqual(indicators('https://bit.ly/3xYzAbC'), []);
  });

  it('rule 3: punycode alone produces no indicator', () => {
    assert.deepEqual(indicators('https://xn--4dbrk0ce.xn--4dbrk0ce/'), []);
  });

  it('rule 3: an unfamiliar domain produces no indicator', () => {
    assert.deepEqual(indicators('https://some-shop-nobody-knows.xyz/item/42'), []);
  });

  it('rule 3: a long random identifier produces no indicator', () => {
    assert.deepEqual(
      indicators('https://example.com/u/9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f'),
      [],
    );
  });

  it('rule 2: nothing in M1 can assert a URL is malicious', () => {
    const everything = [...ADVERSARIAL, ...LEGITIMATE, ...KNOWN_GAPS];
    for (const testCase of everything) {
      const result = analyseUrlsInText(testCase.text);
      for (const url of result.urls) {
        for (const item of url.evidence) {
          assert.notEqual(
            item.kind,
            'verified_malicious',
            'M1 integrates no feed; it cannot verify maliciousness',
          );
          assert.notEqual(
            item.kind,
            'attribution',
            'M1 has no brand registry; it cannot attribute ownership',
          );
        }
      }
    }
  });

  it('rule 4: the engine emits no risk score of any kind', () => {
    const result = analyseUrlsInText(ADVERSARIAL[0]?.text ?? '');
    const serialised = JSON.stringify(result);
    for (const forbidden of ['score', 'risk', 'confidence', 'probability']) {
      assert.ok(
        !serialised.toLowerCase().includes(forbidden),
        `M1 must not emit "${forbidden}"; scoring is deferred until calibrated`,
      );
    }
  });
});
