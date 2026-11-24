// T414: route-level tests for POST /v1/check-url (FR-24), driven through the
// REAL router with fake Durable Object namespaces.
//
// Two guarantees are asserted here more than anywhere else, because they are
// the reason this endpoint exists:
//
//  1. **It works with no Anthropic key.** `bucketEnv()` sets
//     `ANTHROPIC_API_KEY: ''` by default, and the provider factory below
//     THROWS if the router ever calls it. A 200 therefore proves no provider
//     was constructed, not merely that none was used.
//  2. **It emits no risk level and no safety claim.** Asserted on the
//     serialised body, because the body is what a client acts on.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createWorker } from '../src/router.ts';
import type { AnalyzeProvider } from '../src/providers/types.ts';
import { URL_CHECK_POLICY_VERSION } from '../src/routes/check_url.ts';
import type { CheckUrlResponse } from '../src/routes/check_url.ts';
import { MAX_CHECK_URL_TEXT_LENGTH } from '../src/schemas/check_url_request.ts';
import {
  bucketEnv,
  fakeExecutionContext,
  type BucketEnvHandle,
} from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);
const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';

/// A provider factory that must never run. If the router calls it, the test
/// fails with this message rather than with a confusing downstream error.
function forbiddenProvider(): AnalyzeProvider {
  throw new Error(
    'createProvider was called on the /v1/check-url path. FR-24 must not ' +
      'construct an AI provider.',
  );
}

interface PostOptions {
  env?: BucketEnvHandle;
  token?: string | null;
  rawBody?: string;
  logs?: Array<Record<string, unknown>>;
}

async function post(
  body: unknown,
  options: PostOptions = {},
): Promise<{ response: Response; handle: BucketEnvHandle }> {
  const handle = options.env ?? bucketEnv();
  const exec = fakeExecutionContext();

  const headers = new Headers({
    'content-type': 'application/json',
    'X-Client-Version': '1.0.0',
  });
  const token = options.token === undefined ? TOKEN : options.token;
  if (token !== null) {
    headers.set('X-Install-Token', token);
  }

  const request = new Request('https://proxy.example/v1/check-url', {
    method: 'POST',
    headers,
    body: options.rawBody ?? JSON.stringify(body),
  });

  const worker = createWorker({
    createProvider: forbiddenProvider,
    logSink: (record) => options.logs?.push(record),
  });
  const response = await worker.fetch(request, handle.env, exec);
  return { response, handle };
}

function validBody(overrides: Record<string, unknown> = {}): unknown {
  return {
    requestId: REQUEST_ID,
    text: 'https://example.com/',
    clientVersion: '1.0.0',
    ...overrides,
  };
}

async function check(text: string): Promise<CheckUrlResponse> {
  const { response } = await post(validBody({ text }));
  assert.equal(response.status, 200, `expected 200 for: ${text}`);
  return (await response.json()) as CheckUrlResponse;
}

/// Codes found anywhere in the result, across every URL and the message level.
function codesOf(result: CheckUrlResponse): string[] {
  return [
    ...result.urls.flatMap((url) => url.findings.map((f) => f.code)),
    ...result.messageFindings.map((f) => f.code),
  ];
}

describe('POST /v1/check-url works with no AI provider configured', () => {
  it('returns 200 with ANTHROPIC_API_KEY empty', async () => {
    const handle = bucketEnv({ apiKey: '' });
    const { response } = await post(validBody(), { env: handle });
    assert.equal(response.status, 200);
  });

  it('never constructs a provider', async () => {
    // `forbiddenProvider` throws; a 200 is only reachable if it was not called.
    const { response } = await post(validBody());
    assert.equal(response.status, 200);
  });

  it('never touches the cost-ceiling Durable Object', async () => {
    // `bucketEnv`'s COST_CEILING throws on any property access, including
    // `idFromName`. A 200 proves the route did not reserve, reconcile, or even
    // resolve the namespace.
    const { response } = await post(validBody());
    assert.equal(response.status, 200);
  });

  it('still rejects a missing install token', async () => {
    // Being key-free must not mean auth-free.
    const { response } = await post(validBody(), { token: null });
    assert.equal(response.status, 401);
    const body = (await response.json()) as { error: { code: string } };
    assert.equal(body.error.code, 'UNAUTHORIZED');
  });

  it('performs NO network I/O of any kind', async () => {
    // Requirement 11, and the Constitution's "no network access to a checked
    // URL, ever". Asserted by making every outbound primitive explode: if the
    // route or the engine tried to fetch the URL, resolve DNS, follow a
    // redirect or submit to a scanning service, it would have to go through
    // one of these.
    const real = {
      fetch: globalThis.fetch,
      Request: globalThis.Request,
      WebSocket: (globalThis as Record<string, unknown>).WebSocket,
    };
    const calls: string[] = [];
    const explode = (name: string) =>
      ((...args: unknown[]): never => {
        calls.push(`${name}(${String(args[0]).slice(0, 60)})`);
        throw new Error(`${name} was called on the /v1/check-url path`);
      }) as unknown as typeof globalThis.fetch;

    globalThis.fetch = explode('fetch');
    (globalThis as Record<string, unknown>).WebSocket = explode('WebSocket');
    try {
      const { response } = await post(
        validBody({
          text:
            'https://bankleumi.co.il.evil.ru/login https://bit.ly/x ' +
            'https://аррӏе.com/ http://192.0.2.10/',
        }),
      );
      assert.equal(response.status, 200);
      assert.deepEqual(calls, [], 'the route reached for the network');
    } finally {
      globalThis.fetch = real.fetch;
      globalThis.Request = real.Request;
      (globalThis as Record<string, unknown>).WebSocket = real.WebSocket;
    }
  });

  it('logs only requestId, duration and status', async () => {
    const logs: Array<Record<string, unknown>> = [];
    await post(validBody({ text: 'https://secret.example/p?token=abc123' }), {
      logs,
    });
    assert.equal(logs.length, 1);
    assert.deepEqual(Object.keys(logs[0] ?? {}).sort(), [
      'duration_ms',
      'requestId',
      'status',
    ]);
    assert.equal(logs[0]?.requestId, REQUEST_ID);
    // And nothing from the URL reached the log line.
    const serialised = JSON.stringify(logs[0]);
    assert.ok(!serialised.includes('token=abc123'));
    assert.ok(!serialised.includes('secret.example'));
  });
});

describe('the response makes no risk assessment', () => {
  // Constitution IV as amended: "No level is also an answer". A structural
  // check that reported `low` would assert "no significant signs in the
  // input" on the strength of a check that never read the input's content.
  const RISK_VOCABULARY = [
    'risklevel',
    'score',
    'confidence',
    'probability',
    'percent',
    'verdict',
    'safe',
    'clean',
    'trusted',
    'legitimate',
    'malicious',
  ];

  it('contains no risk vocabulary anywhere in the serialised body', async () => {
    for (const text of [
      'https://example.com/',
      'https://bankleumi.co.il.evil.ru/login',
      'https://bit.ly/3xYzAbC',
      'אין כאן קישור בכלל',
    ]) {
      const result = await check(text);
      const serialised = JSON.stringify(result).toLowerCase();
      for (const word of RISK_VOCABULARY) {
        assert.ok(
          !serialised.includes(word),
          `"${word}" appeared in the response for: ${text}`,
        );
      }
    }
  });

  it('has no riskLevel field, even as null', async () => {
    const result = await check('https://example.com/');
    assert.ok(!('riskLevel' in result));
    assert.ok(!('summary' in result));
    for (const url of result.urls) {
      assert.ok(!('riskLevel' in url));
    }
  });

  it('stamps the engine and policy versions, and a server clock', async () => {
    const result = await check('https://example.com/');
    assert.equal(result.policyVersion, URL_CHECK_POLICY_VERSION);
    assert.equal(result.engineVersion, 'url-engine-m1');
    assert.equal(result.requestId, REQUEST_ID);
    assert.ok(!Number.isNaN(Date.parse(result.checkedAt)));
  });

  it('omits the engine fields that are developer diagnostics', async () => {
    // `basis` is English prose and may name the host; `unparsedSample` is a
    // diagnostic. Neither belongs on the wire (spec §3.2).
    const result = await check('ht!tp://[not a url');
    const serialised = JSON.stringify(result);
    assert.ok(!serialised.includes('basis'));
    assert.ok(!serialised.includes('unparsedSample'));
  });

  it('never reports no_evidence_found as an empty finding list', async () => {
    // Absence is explicit, so the client cannot read silence as "clean".
    const result = await check('https://example.com/');
    assert.ok(result.urls.length > 0);
    for (const url of result.urls) {
      assert.ok(
        url.findings.length > 0,
        'a URL must never come back with an empty findings array',
      );
    }
  });
});

describe('every awkward URL shape is answered, not errored (requirement 10)', () => {
  const CASES: Array<{ text: string; why: string; expect: string }> = [
    {
      text: 'ht!tp://[not a url',
      why: 'malformed: no parser accepts it',
      expect: 'url_parse_failed',
    },
    {
      text: 'javascript:alert(1)',
      why: 'unsupported scheme',
      expect: 'unsupported_scheme',
    },
    {
      text: 'https://аррӏе.com/login',
      why: 'Cyrillic homograph: IDNA punycodes it before analysis',
      expect: 'punycode_host',
    },
    {
      text: 'https://bit.ly/3xYzAbC',
      why: 'shortened: destination not visible without following it',
      expect: 'destination_not_visible',
    },
    {
      text: 'https://192.0.2.10/login',
      why: 'raw IP literal rather than a name',
      expect: 'raw_ip_host',
    },
    {
      text: 'https://alice:secret@example.com/private',
      why: 'userinfo: the displayed prefix is not the host contacted',
      expect: 'userinfo_present',
    },
    {
      text: 'https://bankleumi.co.il.evil.ru/login',
      why: 'a whole domain embedded in the subdomain',
      expect: 'embedded_domain_in_subdomain',
    },
    {
      text: 'http://example.com/',
      why: 'plain http',
      expect: 'insecure_scheme',
    },
  ];

  for (const testCase of CASES) {
    it(testCase.why, async () => {
      const result = await check(testCase.text);
      assert.ok(
        codesOf(result).includes(testCase.expect),
        `expected ${testCase.expect}, got: ${codesOf(result).join(', ')}`,
      );
    });
  }

  it('reports the real registrable domain, not the one the reader sees', async () => {
    // The single most useful fact this endpoint produces.
    const result = await check('https://bankleumi.co.il.evil.ru/login');
    assert.equal(result.urls[0]?.registrableDomain, 'evil.ru');
    assert.equal(result.urls[0]?.host, 'bankleumi.co.il.evil.ru');
    assert.equal(result.urls[0]?.publicSuffix, 'ru');
  });

  it('returns an empty urls array when the text holds no usable URL', async () => {
    // A complete answer, not an error: the input was valid and there is
    // nothing to check. Saying so in words is the client's job.
    for (const text of [
      'אין כאן קישור בכלל',
      'call me on 03-5673800',
      'ת.ד. 29036 תל אביב',
    ]) {
      const result = await check(text);
      assert.deepEqual(result.urls, [], `expected no URLs for: ${text}`);
    }
  });

  it('analyses several URLs in one submission', async () => {
    const result = await check(
      'https://example.com/ and https://evil.ru/ and http://bit.ly/x',
    );
    assert.equal(result.urls.length, 3);
    assert.deepEqual(
      result.urls.map((url) => url.index),
      [0, 1, 2],
    );
  });

  it('reports the per-message cap rather than truncating silently', async () => {
    const many = Array.from(
      { length: 25 },
      (_, i) => `https://example${i}.com/`,
    ).join(' ');
    // Comfortably inside the 2048-character cap.
    assert.ok(many.length <= MAX_CHECK_URL_TEXT_LENGTH);
    const result = await check(many);
    assert.ok(
      result.messageFindings.some((f) => f.code === 'too_many_urls'),
      'expected the cap to surface as a message-level finding',
    );
  });
});

describe('the registry stays silent while unreviewed (requirement 8)', () => {
  it('produces no attribution for a listed bank domain', async () => {
    // 0 of 15 domains have cleared human review, so the engine must not state
    // whose domain this is — PRD FR-07: "without a verifying source no
    // determination will be displayed that the domain belongs to a
    // particular organisation".
    const result = await check('https://www.fibi.co.il/private');
    const kinds = result.urls.flatMap((url) =>
      url.findings.map((f) => f.kind),
    );
    assert.ok(
      !kinds.includes('attribution'),
      'a provisional record produced an attribution',
    );
    assert.ok(codesOf(result).includes('brand_registry_coverage'));
  });

  it('accuses nothing of imitating a brand', async () => {
    // The rn/m homograph of Bank Leumi. The algorithm handles it, but the
    // anchor has not cleared the gates, so no accusation is made.
    const result = await check('https://bankleurni.co.il/');
    const kinds = result.urls.flatMap((url) =>
      url.findings.map((f) => f.kind),
    );
    assert.ok(!kinds.includes('attribution'));
    assert.ok(!codesOf(result).includes('brand_confusable_host'));
  });
});
