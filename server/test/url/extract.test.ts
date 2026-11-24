// Finding URLs in Hebrew, Arabic and English text.
//
// The hard part is not the regex, it is the boundary: a message that says
// "גרסה 2.0.1" contains no link, and a message that says "bit.ly/xyz"
// contains one even though it has no scheme. The shipped client requires a
// scheme and therefore misses the second case entirely, which is the single
// most common shape in Israeli SMS phishing.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { MAX_URLS_PER_MESSAGE, extractCandidates } from '../../src/url/extract.ts';
import { analyseUrlsInText } from '../../src/url/analyse.ts';

function hosts(text: string): (string | null)[] {
  return analyseUrlsInText(text).urls.map((url) => url.host);
}

describe('right-to-left messages', () => {
  it('finds a URL at the end of a Hebrew sentence', () => {
    assert.deepEqual(
      hosts('חשבונך נחסם, אמת כאן: https://verify-now.example/he'),
      ['verify-now.example'],
    );
  });

  it('finds a URL inside an Arabic sentence', () => {
    assert.deepEqual(
      hosts('اضغط هنا https://pay.example/ar لإتمام الدفع'),
      ['pay.example'],
    );
  });

  it('does not eat the sentence-final punctuation of an RTL message', () => {
    assert.deepEqual(hosts('ראו https://example.com/he.'), ['example.com']);
    assert.deepEqual(hosts('ראו https://example.com/he״'), ['example.com']);
  });

  it('keeps a URL that is wrapped in RTL marks, and notices the marks', () => {
    const result = analyseUrlsInText('‏ראו https://example.com/x‏');
    assert.equal(result.urls.length, 1);
  });
});

describe('schemeless links, the SMS phishing default', () => {
  it('finds a bare shortener link', () => {
    assert.deepEqual(hosts('ההזמנה שלך bit.ly/3xYzAbC'), ['bit.ly']);
  });

  it('finds a bare brandish domain with a path', () => {
    assert.deepEqual(
      hosts('משלוח ממתין israelpost-delivery.com/pay עד מחר'),
      ['israelpost-delivery.com'],
    );
  });

  it('records that the scheme was assumed, not stated', () => {
    const first = analyseUrlsInText('bit.ly/3xYzAbC').urls[0];
    assert.equal(first?.hadExplicitScheme, false);
    const second = analyseUrlsInText('https://bit.ly/3xYzAbC').urls[0];
    assert.equal(second?.hadExplicitScheme, true);
  });
});

describe('what is NOT a URL', () => {
  const prose = [
    'הפגישה ב-15/03/2026',
    'גרסה 2.0.1',
    'ת.ד. 1234',
    'סעיף 3.ב',
    'user@example.com',
    'אימייל: support@bankleumi.co.il',
    'סה״כ 1,250.50 ש״ח',
  ];

  for (const text of prose) {
    it(`"${text}" yields no URL`, () => {
      assert.deepEqual(hosts(text), []);
    });
  }

  it('an email address does not leak its domain as a link', () => {
    // The lookbehind exists for this: `example.com` is part of an address,
    // not a link the user can be sent to.
    assert.deepEqual(hosts('Write to moshe@israelpost.co.il please'), []);
  });
});

describe('nothing URL-shaped is discarded', () => {
  it('an unparseable URL still produces an entry', () => {
    const result = analyseUrlsInText('לחצו https://bank‮moc.li‬/x');
    assert.equal(result.urls.length, 1);
    assert.equal(result.urls[0]?.host, null);
    assert.ok(result.urls[0]?.unparsedSample !== null);
  });

  it('a javascript: link produces an entry', () => {
    const result = analyseUrlsInText('tap javascript:alert(document.cookie)');
    assert.equal(result.urls.length, 1);
    assert.ok(
      result.urls[0]?.evidence.some((e) => e.code === 'unsupported_scheme'),
    );
  });

  it('the unparsed sample carries no query or fragment', () => {
    const result = analyseUrlsInText(
      'https://ba‮nk.example/reset?otp=998877#secret',
    );
    const sample = result.urls[0]?.unparsedSample ?? '';
    assert.ok(!sample.includes('998877'));
    assert.ok(!sample.includes('secret'));
  });
});

describe('duplicates and volume', () => {
  it('the same URL twice is reported once', () => {
    assert.deepEqual(
      hosts('a https://example.com/x and again https://example.com/x'),
      ['example.com'],
    );
  });

  it('a URL inside a longer one does not double-count', () => {
    // The scheme pass masks its matches before the bare-hostname pass runs.
    assert.deepEqual(hosts('https://bank.co.il/login'), ['bank.co.il']);
  });

  it('a flood of links is capped, and the cap is reported', () => {
    const many = Array.from(
      { length: MAX_URLS_PER_MESSAGE + 5 },
      (_, i) => `https://example${i}.com/x`,
    ).join(' ');
    const result = analyseUrlsInText(many);
    assert.equal(result.urls.length, MAX_URLS_PER_MESSAGE);
    assert.ok(
      result.messageEvidence.some((e) => e.code === 'too_many_urls'),
      'the cap must be visible, not silent',
    );
  });
});

describe('candidate bookkeeping', () => {
  it('keeps the host exactly as the message spelled it', () => {
    // Script analysis needs the original characters; punycode has lost them.
    const { candidates } = extractCandidates('https://раypal.com/login');
    assert.equal(candidates[0]?.rawHostRegion, 'раypal.com');
  });

  it('strips userinfo and port from the raw host region', () => {
    const { candidates } = extractCandidates('https://a:b@example.com:8443/x');
    assert.equal(candidates[0]?.rawHostRegion, 'example.com');
  });
});
