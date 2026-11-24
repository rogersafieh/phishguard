// The two promises that make this engine safe to call from anywhere:
// it touches no network, and it never carries a URL's secrets in its output.
//
// Both are asserted against the whole corpus rather than a sample, because
// both are the kind of property that is true until one new rule quietly makes
// it false.

import assert from 'node:assert/strict';
import { describe, it } from 'node:test';

import { analyseUrlsInText } from '../../src/url/index.ts';
import { ADVERSARIAL, KNOWN_GAPS, LEGITIMATE, PROSE } from './corpus.ts';

const EVERY_CASE = [...ADVERSARIAL, ...LEGITIMATE, ...PROSE, ...KNOWN_GAPS];

describe('zero network (M1 rule 6)', () => {
  it('runs the whole corpus with every network entry point sabotaged', () => {
    const globals = globalThis as Record<string, unknown>;
    const saved = {
      fetch: globals['fetch'],
      XMLHttpRequest: globals['XMLHttpRequest'],
      WebSocket: globals['WebSocket'],
      EventSource: globals['EventSource'],
      connect: globals['connect'],
    };
    const explode = (name: string) => () => {
      throw new Error(`the URL engine attempted network access via ${name}`);
    };
    for (const name of Object.keys(saved)) {
      globals[name] = explode(name);
    }

    try {
      for (const testCase of EVERY_CASE) {
        analyseUrlsInText(testCase.text);
      }
    } finally {
      for (const [name, value] of Object.entries(saved)) {
        if (value === undefined) {
          delete globals[name];
        } else {
          globals[name] = value;
        }
      }
    }
  });

  it('the engine imports nothing that could reach the network', async () => {
    // A static check on the source: no fetch, no sockets, no DNS. Catches the
    // case where a future rule adds a lookup "just for enrichment".
    const { readFileSync, readdirSync } = await import('node:fs');
    const { join } = await import('node:path');
    const dir = join(import.meta.dirname, '..', '..', 'src', 'url');

    const forbidden = [
      'fetch(',
      'cloudflare:sockets',
      'node:dns',
      'node:net',
      'XMLHttpRequest',
      'WebSocket',
    ];

    const files = readdirSync(dir, { recursive: true, encoding: 'utf8' });
    for (const file of files) {
      if (!file.endsWith('.ts')) {
        continue;
      }
      const source = readFileSync(join(dir, file), 'utf8');
      for (const needle of forbidden) {
        assert.ok(
          !source.includes(needle),
          `${file} references ${needle}; the engine must stay offline`,
        );
      }
    }
  });
});

describe('no URL secrets in the output (NFR-06, NFR-07)', () => {
  const SECRETS = [
    'otp=998877',
    '998877',
    'TOKEN-SECRET',
    'sessionid',
    'eyJhbGciOiJIUzI1NiJ9',
  ];

  it('neither evidence nor fields repeat a path, query or fragment', () => {
    const text =
      'לחצו https://bank.co.il.evil.ru/reset/TOKEN-SECRET?otp=998877&sessionid=eyJhbGciOiJIUzI1NiJ9#x';
    const serialised = JSON.stringify(analyseUrlsInText(text));

    for (const secret of SECRETS) {
      assert.ok(
        !serialised.includes(secret),
        `output leaked "${secret}"`,
      );
    }
    // The host, which the report already shows, is still there to reason with.
    assert.ok(serialised.includes('bank.co.il.evil.ru'));
  });

  it('holds for every case in the corpus', () => {
    for (const testCase of EVERY_CASE) {
      const withSecret = `${testCase.text}?otp=998877`;
      const serialised = JSON.stringify(analyseUrlsInText(withSecret));
      assert.ok(
        !serialised.includes('998877'),
        `leaked a query value for: ${testCase.text}`,
      );
    }
  });

  it('unparsedSample keeps only the scheme and host', () => {
    // Regression: stripping just the query and fragment still let a path
    // segment through, and a reset token lives in the path.
    const result = analyseUrlsInText(
      'https://ba‮nk.example/reset/TOKEN-SECRET/step2?otp=998877#f',
    );
    const sample = result.urls[0]?.unparsedSample ?? '';
    assert.ok(sample.length > 0, 'a parse failure must still show something');
    assert.ok(!sample.includes('TOKEN-SECRET'), `path leaked: ${sample}`);
    assert.ok(!sample.includes('step2'), `path leaked: ${sample}`);
    assert.ok(!sample.includes('998877'));
    assert.ok(!sample.includes('#'));
  });

  it('a non-http scheme keeps nothing but the scheme', () => {
    // Everything after the colon in `javascript:…` is attacker-chosen.
    const result = analyseUrlsInText('javascript:fetch("//x/"+document.cookie)');
    const sample = result.urls[0]?.unparsedSample ?? '';
    assert.ok(!sample.includes('cookie'), `payload leaked: ${sample}`);
  });

  it('every evidence basis is non-empty and names its source version', () => {
    for (const testCase of EVERY_CASE) {
      const result = analyseUrlsInText(testCase.text);
      for (const url of result.urls) {
        for (const item of url.evidence) {
          assert.ok(item.basis.trim().length > 0, 'basis must explain itself');
          assert.ok(
            item.sourceVersion.trim().length > 0,
            `${item.code} has no sourceVersion`,
          );
        }
      }
    }
  });
});

describe('userinfo credentials never reach the output (NFR-06, NFR-07)', () => {
  // The authority is `userinfo@host`, and userinfo is `user:password`. So
  // "keep only the scheme and authority" — the previous rule — kept a literal
  // credential whenever the candidate failed to parse. Every case below
  // carries a credential whose text must not survive anywhere in the result,
  // while the *fact* of its presence must survive.
  const CREDENTIAL_CASES = [
    {
      why: 'user and password, parses normally',
      text: 'https://alice:SECRET_PASSWORD@example.com/private',
      secrets: ['SECRET_PASSWORD', 'alice'],
    },
    {
      why: 'token as the username, no password',
      text: 'https://SECRET_TOKEN@example.com/',
      secrets: ['SECRET_TOKEN'],
    },
    {
      why: 'percent-encoded userinfo hiding an @',
      text: 'https://alice:S3CRET%40evil.example@bank.co.il/account',
      secrets: ['S3CRET', 'evil.example', '%40'],
    },
    {
      why: 'several @ symbols: the last one delimits the host',
      text: 'https://alice:SECRET_PASSWORD@evil.example@bank.co.il/',
      secrets: ['SECRET_PASSWORD', 'evil.example'],
    },
    {
      why: 'credentials on a candidate that fails to parse (bidi host)',
      text: 'https://alice:SECRET_PASSWORD@bank‮moc.li‬/x',
      secrets: ['SECRET_PASSWORD', 'alice'],
    },
    {
      why: 'credentials on an unsupported scheme',
      text: 'ftp://alice:SECRET_PASSWORD@files.example/x',
      secrets: ['SECRET_PASSWORD', 'alice'],
    },
    {
      why: 'credentials plus a path token, both to be dropped',
      text: 'https://alice:SECRET_PASSWORD@ba‮nk.example/reset/TOKEN-SECRET',
      secrets: ['SECRET_PASSWORD', 'TOKEN-SECRET'],
    },
    {
      why: 'a mailto address is userinfo-shaped too',
      text: 'mailto:alice@example.com',
      secrets: ['alice@example.com'],
    },
  ];

  for (const testCase of CREDENTIAL_CASES) {
    it(`no credential survives: ${testCase.why}`, () => {
      const serialised = JSON.stringify(analyseUrlsInText(testCase.text));
      for (const secret of testCase.secrets) {
        assert.ok(
          !serialised.includes(secret),
          `output leaked "${secret}" for ${testCase.text}: ${serialised}`,
        );
      }
    });
  }

  it('unparsedSample redacts the userinfo but records that it existed', () => {
    // Regression for the second leak: keeping the whole authority kept
    // `user:password@`. The marker preserves the structural fact, which is
    // what the sample exists for, without the content.
    const result = analyseUrlsInText(
      'https://alice:SECRET_PASSWORD@bank‮moc.li‬/x',
    );
    const sample = result.urls[0]?.unparsedSample ?? '';
    assert.ok(!sample.includes('SECRET_PASSWORD'), `leaked: ${sample}`);
    assert.ok(!sample.includes('alice'), `leaked: ${sample}`);
    assert.ok(
      sample.includes('[userinfo-removed]@'),
      `the sample should still show that credentials were present: ${sample}`,
    );
  });

  it('a host with no userinfo is left alone', () => {
    const result = analyseUrlsInText('https://ba‮nk.example/x');
    const sample = result.urls[0]?.unparsedSample ?? '';
    assert.ok(!sample.includes('[userinfo-removed]'), `spurious marker: ${sample}`);
    assert.ok(sample.startsWith('https://'), sample);
  });

  it('userinfo_present is preserved as structural evidence', () => {
    // Redaction must not cost the finding. This is the indicator that says
    // "the part shown first is not the site it opens".
    const result = analyseUrlsInText('https://alice:SECRET_PASSWORD@example.com/p');
    const codes = result.urls[0]?.evidence.map((item) => item.code) ?? [];
    assert.ok(
      codes.includes('userinfo_present'),
      `expected userinfo_present, got [${codes.join(', ')}]`,
    );
  });

  it('userinfo_hostlike still fires on the deceptive shape', () => {
    const result = analyseUrlsInText('https://www.bankleumi.co.il@evil.ru/login');
    const codes = result.urls[0]?.evidence.map((item) => item.code) ?? [];
    assert.ok(codes.includes('userinfo_hostlike'), codes.join(', '));
    // …and the host it actually opens is the one reported.
    assert.equal(result.urls[0]?.host, 'evil.ru');
  });
});

describe('determinism', () => {
  it('the same input gives the same output twice', () => {
    for (const testCase of EVERY_CASE) {
      assert.deepEqual(
        analyseUrlsInText(testCase.text),
        analyseUrlsInText(testCase.text),
      );
    }
  });
});
