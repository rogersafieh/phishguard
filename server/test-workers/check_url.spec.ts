// T417: POST /v1/check-url inside workerd — the runtime that actually ships.
//
// The Node suite proves the route's logic. This one proves the claims that
// depend on the RUNTIME rather than on our code, which are the ones inspection
// cannot settle:
//
//   - the whole chain (itty-router → zod → the engine → JSON) runs in workerd;
//   - it runs with `ANTHROPIC_API_KEY: ''`, so no provider module is loaded,
//     constructed or reached at request time;
//   - `Request.json()`, `Response.json()` and `Date.prototype.toISOString`
//     behave as the route assumes;
//   - workerd's `new URL()` performs the same IDNA the findings depend on, so
//     a host analysed here matches what the Node tests asserted.
//
// The Durable Object namespaces are the shared fakes: this file is about the
// request path, not about DO durability (still T116). Using fakes also keeps
// the workerd config free of DO bindings and migrations.

import { describe, expect, it } from 'vitest';

import { createWorker } from '../src/router.ts';
import type { AnalyzeProvider } from '../src/providers/types.ts';
import { URL_CHECK_POLICY_VERSION } from '../src/routes/check_url.ts';
import type { CheckUrlResponse } from '../src/routes/check_url.ts';
import { URL_CHECK_INSTALL_LIMIT } from '../src/middleware/limits.ts';
import { bucketEnv, fakeExecutionContext } from '../test/support/fake_env.ts';

const TOKEN = 'a'.repeat(40);

function forbiddenProvider(): AnalyzeProvider {
  throw new Error(
    'createProvider was called inside workerd on the /v1/check-url path.',
  );
}

function uuid(n: number): string {
  return `9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3${n.toString().padStart(3, '0')}`;
}

async function post(
  text: string,
  options: { env?: ReturnType<typeof bucketEnv>; id?: number } = {},
): Promise<Response> {
  const env = options.env ?? bucketEnv();
  const request = new Request('https://proxy.example/v1/check-url', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'X-Install-Token': TOKEN,
      'cf-connecting-ip': '203.0.113.9',
    },
    body: JSON.stringify({
      requestId: uuid(options.id ?? 1),
      text,
      clientVersion: '1.0.0',
    }),
  });
  const worker = createWorker({ createProvider: forbiddenProvider });
  return await worker.fetch(request, env.env, fakeExecutionContext());
}

async function check(text: string, id = 1): Promise<CheckUrlResponse> {
  const response = await post(text, { id });
  expect(response.status).toBe(200);
  return (await response.json()) as CheckUrlResponse;
}

function codesOf(result: CheckUrlResponse): string[] {
  return [
    ...result.urls.flatMap((url) => url.findings.map((f) => f.code)),
    ...result.messageFindings.map((f) => f.code),
  ];
}

describe('the AI-free link check serves from workerd with no API key', () => {
  it('returns 200 with every AI secret empty', async () => {
    // `bucketEnv()` defaults ANTHROPIC_API_KEY to ''. A 200 here is the
    // headline claim of this milestone, proven in the shipping runtime.
    const env = bucketEnv({ apiKey: '' });
    expect(env.env.ANTHROPIC_API_KEY).toBe('');
    const response = await post('https://example.com/', { env });
    expect(response.status).toBe(200);
  });

  it('serves JSON with the documented envelope', async () => {
    const response = await post('https://example.com/');
    expect(response.headers.get('content-type')).toContain('application/json');
    const result = (await response.json()) as CheckUrlResponse;
    expect(result.requestId).toBe(uuid(1));
    expect(result.policyVersion).toBe(URL_CHECK_POLICY_VERSION);
    expect(result.engineVersion).toBe('url-engine-m1');
    expect(Number.isNaN(Date.parse(result.checkedAt))).toBe(false);
  });

  it('rejects a missing install token', async () => {
    const request = new Request('https://proxy.example/v1/check-url', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        requestId: uuid(2),
        text: 'https://example.com/',
        clientVersion: '1.0.0',
      }),
    });
    const worker = createWorker({ createProvider: forbiddenProvider });
    const response = await worker.fetch(
      request,
      bucketEnv().env,
      fakeExecutionContext(),
    );
    expect(response.status).toBe(401);
  });

  it('rejects a body that misses the contract', async () => {
    const request = new Request('https://proxy.example/v1/check-url', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'X-Install-Token': TOKEN,
      },
      body: '{"text":"https://example.com/"}',
    });
    const worker = createWorker({ createProvider: forbiddenProvider });
    const response = await worker.fetch(
      request,
      bucketEnv().env,
      fakeExecutionContext(),
    );
    expect(response.status).toBe(400);
  });

  it('bounds the bucket inside workerd too', async () => {
    const env = bucketEnv();
    for (let i = 0; i < URL_CHECK_INSTALL_LIMIT; i += 1) {
      const allowed = await post('https://example.com/', { env, id: 300 + i });
      expect(allowed.status).toBe(200);
    }
    const refused = await post('https://example.com/', { env, id: 399 });
    expect(refused.status).toBe(429);
  });
});

describe('findings match what the Node suite asserted', () => {
  it('reports the real registrable domain behind a deceptive subdomain', async () => {
    const result = await check('https://bankleumi.co.il.evil.ru/login', 4);
    expect(result.urls[0]?.registrableDomain).toBe('evil.ru');
    expect(codesOf(result)).toContain('embedded_domain_in_subdomain');
  });

  it("performs IDNA, so a Cyrillic homograph arrives as punycode", async () => {
    // The runtime-dependent step. If workerd's URL parser differed from
    // Node's here, every host-based finding would differ in production.
    const result = await check('https://аррӏе.com/login', 5);
    expect(result.urls[0]?.host).toBe('xn--80ak6aa92e.com');
    expect(codesOf(result)).toContain('punycode_host');
  });

  it('reports a shortened link as an unseeable destination', async () => {
    const result = await check('https://bit.ly/3xYzAbC', 6);
    expect(codesOf(result)).toContain('destination_not_visible');
    // And never as an indicator: a short link is not evidence of fraud.
    const kinds = result.urls.flatMap((u) => u.findings.map((f) => f.kind));
    expect(kinds).not.toContain('suspicious_indicator');
  });

  it('returns an empty list for text with no usable URL', async () => {
    const result = await check('אין כאן קישור בכלל', 7);
    expect(result.urls).toEqual([]);
  });

  it('answers a malformed URL rather than failing', async () => {
    const result = await check('ht!tp://[not a url', 8);
    expect(codesOf(result)).toContain('url_parse_failed');
  });
});

describe('the response makes no risk assessment and leaks nothing', () => {
  it('carries no risk vocabulary', async () => {
    const result = await check('https://bankleumi.co.il.evil.ru/login?x=1', 9);
    const serialised = JSON.stringify(result).toLowerCase();
    for (const word of ['risklevel', 'score', 'confidence', 'safe', 'clean']) {
      expect(serialised).not.toContain(word);
    }
  });

  it('echoes no path, query or credential', async () => {
    const response = await post(
      'https://alice:SECRET_PASSWORD@bank.example/reset?token=RESET_9f3a',
      { id: 10 },
    );
    const body = await response.text();
    expect(body).not.toContain('SECRET_PASSWORD');
    expect(body).not.toContain('RESET_9f3a');
    expect(body).not.toContain('token=');
    expect(body).not.toContain('basis');
    // The structural fact survives; only the secret is withheld.
    expect(body).toContain('userinfo_present');
  });

  it('produces no brand attribution while the registry is unreviewed', async () => {
    const result = await check('https://www.fibi.co.il/private', 11);
    const kinds = result.urls.flatMap((u) => u.findings.map((f) => f.kind));
    expect(kinds).not.toContain('attribution');
    expect(codesOf(result)).toContain('brand_registry_coverage');
  });
});
