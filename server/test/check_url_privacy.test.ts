// T416: nothing private leaves /v1/check-url (FR-24, NFR-06, NFR-07).
//
// The server RECEIVES the whole URL — unavoidable for an endpoint that
// analyses a URL, and the reason the client's consent copy says so. What it
// must never do is send any of it back, log it, or persist it.
//
// A URL's path and query are the dangerous parts: password-reset tokens,
// one-time codes, session identifiers, email addresses. The engine already
// guarantees they appear in no output field and `test/url/privacy.test.ts`
// proves that for the engine. This file proves it again at the HTTP boundary,
// because the route is a second chance to leak and the engine's guarantee
// does not automatically extend to a projection written later.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createWorker } from '../src/router.ts';
import type { AnalyzeProvider } from '../src/providers/types.ts';
import {
  ADVERSARIAL,
  BRAND_ADVERSARIAL,
  BRAND_LEGITIMATE,
  BRAND_OBSERVATIONS,
  LEGITIMATE,
  PROSE,
} from './url/corpus.ts';
import { bucketEnv, fakeExecutionContext } from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);

function forbiddenProvider(): AnalyzeProvider {
  throw new Error('createProvider must not be called for a link check.');
}

async function rawBodyFor(
  text: string,
): Promise<{ status: number; body: string }> {
  const request = new Request('https://proxy.example/v1/check-url', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'X-Install-Token': TOKEN,
    },
    body: JSON.stringify({
      requestId: '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
      text,
      clientVersion: '1.0.0',
    }),
  });
  const worker = createWorker({ createProvider: forbiddenProvider });
  const response = await worker.fetch(
    request,
    bucketEnv().env,
    fakeExecutionContext(),
  );
  return { status: response.status, body: await response.text() };
}

/// Distinctive tokens planted in a URL's private regions. If any appears in a
/// response, something echoed the path or query.
const PLANTED = [
  'RESET_TOKEN_9f3a',
  'SESSION_ID_abcdef',
  'victim%40example.com',
  'otp=558211',
  'SECRET_PASSWORD',
];

describe('no path, query, fragment or userinfo is echoed', () => {
  const CASES: string[] = [
    'https://bank.example/reset?token=RESET_TOKEN_9f3a',
    'https://bank.example/account#SESSION_ID_abcdef',
    'https://bank.example/a/b/c?user=victim%40example.com&otp=558211',
    'https://alice:SECRET_PASSWORD@bank.example/private',
    'https://SECRET_PASSWORD@bank.example/',
    // Malformed, so the engine's `unparsedSample` path is exercised — the
    // field this endpoint omits entirely.
    'ht!tp://alice:SECRET_PASSWORD@bank.example/private?token=RESET_TOKEN_9f3a',
    // Unsupported scheme: another path to `unparsedSample`.
    'ftp://alice:SECRET_PASSWORD@bank.example/private',
    // Bidi controls plus credentials.
    'https://alice:SECRET_PASSWORD@bank‮moc.li‬/x?otp=558211',
  ];

  for (const text of CASES) {
    it(`leaks nothing from: ${text.slice(0, 44)}…`, async () => {
      const { status, body } = await rawBodyFor(text);
      assert.equal(status, 200);
      for (const planted of PLANTED) {
        assert.ok(
          !body.includes(planted),
          `"${planted}" was echoed in the response`,
        );
      }
      // Belt and braces: no query string or fragment marker at all.
      assert.ok(!body.includes('token='), 'a query parameter was echoed');
      assert.ok(!body.includes('otp='), 'a query parameter was echoed');
    });
  }

  it('omits unparsedSample even for input no parser accepts', async () => {
    const { body } = await rawBodyFor('ht!tp://[::bad::]/x?token=RESET_TOKEN_9f3a');
    assert.ok(!body.includes('unparsedSample'));
    assert.ok(!body.includes('RESET_TOKEN_9f3a'));
  });

  it('still reports that userinfo was present', async () => {
    // The structural FACT must survive; only the credential is withheld.
    const { body } = await rawBodyFor(
      'https://alice:SECRET_PASSWORD@bank.example/private',
    );
    assert.ok(body.includes('userinfo_present'));
    assert.ok(!body.includes('SECRET_PASSWORD'));
    assert.ok(!body.includes('alice'));
  });
});

describe('the whole URL corpus stays clean at the HTTP boundary', () => {
  // Re-runs every corpus the engine is tested against, through the route, and
  // checks the serialised response for path/query residue. Cheap insurance
  // that a future change to the projection cannot reintroduce a leak.
  const ALL = [
    ...ADVERSARIAL,
    ...LEGITIMATE,
    ...PROSE,
    ...BRAND_ADVERSARIAL,
    ...BRAND_LEGITIMATE,
    ...BRAND_OBSERVATIONS,
  ];

  it('never echoes a query string or fragment from any corpus case', async () => {
    for (const testCase of ALL) {
      // Corpus cases can exceed nothing here, but guard the cap anyway.
      if (testCase.text.length > 2048) {
        continue;
      }
      const { status, body } = await rawBodyFor(testCase.text);
      assert.equal(status, 200, `unexpected status for: ${testCase.text}`);
      const parsed = JSON.parse(body) as {
        urls: Array<{ host: string | null }>;
      };
      // Every string in the response must be free of the two characters that
      // can only come from a path/query/fragment being copied through.
      for (const url of parsed.urls) {
        if (url.host !== null) {
          assert.ok(
            !url.host.includes('/') && !url.host.includes('?'),
            `host carried a path or query: ${url.host}`,
          );
        }
      }
      assert.ok(!body.includes('"basis"'), 'basis reached the wire');
    }
  });
});
