// Route-level tests for POST /v1/analyze (T043/T044/T045 + the T102 path),
// driven through the real router with a MOCK provider and fake DO namespaces.
// No Anthropic call is ever made and no API key is needed.
//
// These do NOT exercise the Workers runtime: the limiter/cost namespaces are
// fakes, so nothing here speaks to Durable Object concurrency (T116).

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createWorker } from '../src/router.ts';
import { createMockProvider } from '../src/providers/mock.ts';
import type { AnalyzeProvider } from '../src/providers/types.ts';
import { usageToCents } from '../src/providers/pricing.ts';
import { RiskReportSchema } from '../src/schemas/risk_report.ts';
import { LANGUAGE_SCOPE_LIMITATION_HE } from '../src/routes/analyze.ts';
import {
  drainWaitUntil,
  fakeEnv,
  fakeExecutionContext,
  type FakeEnvHandle,
} from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);
const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';
const HEBREW_PHISH = 'דחוף! החבילה שלך ממתינה. אמת את פרטי התשלום.';

function validBody(overrides: Record<string, unknown> = {}): unknown {
  return {
    requestId: REQUEST_ID,
    text: HEBREW_PHISH,
    localeHint: 'he',
    clientVersion: '1.0.0+1',
    ...overrides,
  };
}

interface PostOptions {
  provider?: AnalyzeProvider;
  env?: FakeEnvHandle;
  token?: string | null;
  rawBody?: string;
  logs?: Array<Record<string, unknown>>;
}

async function post(
  body: unknown,
  options: PostOptions = {},
): Promise<{ response: Response; handle: FakeEnvHandle }> {
  const handle = options.env ?? fakeEnv();
  const exec = fakeExecutionContext();

  const headers = new Headers({
    'content-type': 'application/json',
    'X-Client-Version': '1.0.0+1',
  });
  const token = options.token === undefined ? TOKEN : options.token;
  if (token !== null) {
    headers.set('X-Install-Token', token);
  }

  const request = new Request('https://proxy.example/v1/analyze', {
    method: 'POST',
    headers,
    body: options.rawBody ?? JSON.stringify(body),
  });

  const worker = createWorker({
    createProvider: () => options.provider ?? createMockProvider(),
    logSink: (record) => options.logs?.push(record),
  });

  const response = await worker.fetch(request, handle.env, exec);
  await drainWaitUntil(exec);
  return { response, handle };
}

async function errorCode(response: Response): Promise<string> {
  const json = (await response.json()) as { error: { code: string } };
  return json.error.code;
}

describe('POST /v1/analyze — happy path', () => {
  it('returns a schema-valid RiskReport with server-stamped fields', async () => {
    const { response } = await post(validBody());
    assert.equal(response.status, 200);
    assert.equal(response.headers.get('content-type'), 'application/json');

    const report = await response.json();
    const parsed = RiskReportSchema.safeParse(report);
    assert.equal(parsed.success, true);
    assert.equal(parsed.data?.requestId, REQUEST_ID);
    assert.equal(parsed.data?.policyVersion, '1.0.0');
    assert.equal(parsed.data?.modelVersion, 'claude-haiku-5-5');
    assert.ok(Number.isFinite(Date.parse(parsed.data?.analyzedAt ?? '')));
  });

  it('settles the reservation exactly once with the billed usage', async () => {
    const usage = [
      { model: 'claude-haiku-5-5', inputTokens: 1200, outputTokens: 300 },
    ];
    const { handle } = await post(validBody(), {
      provider: createMockProvider({ usage }),
    });

    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.requestId, REQUEST_ID);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(usage));
  });
});

describe('POST /v1/analyze — request validation (T045)', () => {
  const badBodies: Array<[string, unknown]> = [
    ['empty text', validBody({ text: '' })],
    ['whitespace-only text', validBody({ text: '   \n\t  ' })],
    ['5001-character text', validBody({ text: 'א'.repeat(5001) })],
    ['missing text', { requestId: REQUEST_ID, clientVersion: '1.0.0+1' }],
    ['non-uuid requestId', validBody({ requestId: 'not-a-uuid' })],
    [
      'non-v4 uuid requestId',
      validBody({ requestId: '9f4a1e02-3c14-1b9b-8a7a-9d7c0b2d3e1f' }),
    ],
    ['bad clientVersion', validBody({ clientVersion: 'v1' })],
    ['bad localeHint', validBody({ localeHint: 'hebrew' })],
    ['unknown extra field', validBody({ probability: 0.9 })],
  ];

  for (const [name, body] of badBodies) {
    it(`rejects ${name} with 400 BAD_REQUEST`, async () => {
      const { response } = await post(body);
      assert.equal(response.status, 400);
      assert.equal(await errorCode(response), 'BAD_REQUEST');
    });
  }

  it('rejects malformed JSON with 400', async () => {
    const { response } = await post(undefined, { rawBody: '{not json' });
    assert.equal(response.status, 400);
    assert.equal(await errorCode(response), 'BAD_REQUEST');
  });

  it('accepts text at the 5000-character boundary', async () => {
    const { response } = await post(validBody({ text: 'א'.repeat(5000) }));
    assert.equal(response.status, 200);
  });

  it('defaults localeHint to he when omitted', async () => {
    const body = { requestId: REQUEST_ID, text: HEBREW_PHISH, clientVersion: '1.0.0+1' };
    const { response } = await post(body);
    assert.equal(response.status, 200);
  });

  it('rejects before booking any rate-limit quota or cost budget', async () => {
    const handle = fakeEnv();
    const { response } = await post(validBody({ text: '' }), { env: handle });
    assert.equal(response.status, 400);
    // Validation runs before the limiters, so nothing was reserved or settled.
    assert.equal(handle.reserved.length, 0);
    assert.equal(handle.reconciled.length, 0);
  });

  it('rejects oversized text before any upstream call (T046/T072)', async () => {
    // The 5000-character cap is the first of the two input limits; it must
    // reject without reaching the provider, reserving budget, or billing.
    let called = false;
    const neverCalled: AnalyzeProvider = {
      analyzeText: async () => {
        called = true;
        throw new Error('provider must not be reached');
      },
    };
    const handle = fakeEnv();
    const { response } = await post(validBody({ text: 'א'.repeat(5001) }), {
      provider: neverCalled,
      env: handle,
    });

    assert.equal(response.status, 400);
    assert.equal(await errorCode(response), 'BAD_REQUEST');
    assert.equal(called, false);
    assert.equal(handle.reserved.length, 0);
    assert.equal(handle.reconciled.length, 0);
  });

  it('reconciles no more than it reserved on the happy path', async () => {
    // The cost invariant at the route level: settled cents never exceed the
    // reservation. cost_bound.test.ts proves it for the worst case.
    const { handle } = await post(validBody({ text: 'א'.repeat(5000) }));
    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 1);
    const reserved = handle.reserved[0]?.maxCents ?? 0;
    assert.ok((handle.reconciled[0]?.actualCents ?? 0) <= reserved);
  });
});

describe('POST /v1/analyze — auth and routing', () => {
  it('rejects a missing install token with 401', async () => {
    const { response } = await post(validBody(), { token: null });
    assert.equal(response.status, 401);
    assert.equal(await errorCode(response), 'UNAUTHORIZED');
  });

  it('rejects a malformed install token with 401 before parsing the body', async () => {
    const handle = fakeEnv();
    const { response } = await post(validBody(), { token: 'short', env: handle });
    assert.equal(response.status, 401);
    assert.equal(handle.reserved.length, 0);
  });

  it('rejects an unknown route with 400', async () => {
    const worker = createWorker({
      createProvider: () => createMockProvider(),
      logSink: () => {},
    });
    const handle = fakeEnv();
    const response = await worker.fetch(
      new Request('https://proxy.example/nope', { method: 'POST' }),
      handle.env,
      fakeExecutionContext(),
    );
    assert.equal(response.status, 400);
  });
});

describe('POST /v1/analyze — rate limiting', () => {
  it('returns 429 with retryAfterMs when a limiter rejects', async () => {
    const handle = fakeEnv({ install: { allowed: false, retryAfterMs: 420_000 } });
    const { response } = await post(validBody(), { env: handle });

    assert.equal(response.status, 429);
    assert.equal(response.headers.get('retry-after'), '420');
    const json = (await response.json()) as {
      error: { code: string; retryAfterMs: number };
    };
    assert.equal(json.error.code, 'RATE_LIMITED');
    assert.equal(json.error.retryAfterMs, 420_000);
    // Nothing was booked, so nothing needs settling.
    assert.equal(handle.reconciled.length, 0);
  });
});

describe('POST /v1/analyze — never invents a verdict', () => {
  it('maps a provider failure to 502 UPSTREAM_ERROR and still settles', async () => {
    const handle = fakeEnv();
    const { response } = await post(validBody(), {
      env: handle,
      provider: createMockProvider({ throws: new Error('upstream exploded') }),
    });

    assert.equal(response.status, 502);
    assert.equal(await errorCode(response), 'UPSTREAM_ERROR');
    // Exactly one settle, even on the failure path.
    assert.equal(handle.reconciled.length, 1);
  });

  it('maps an aborted upstream to 502 UPSTREAM_TIMEOUT', async () => {
    const timeout = Object.assign(new Error('timed out'), {
      name: 'TimeoutError',
    });
    const { response } = await post(validBody(), {
      provider: createMockProvider({ throws: timeout }),
    });
    assert.equal(response.status, 502);
    assert.equal(await errorCode(response), 'UPSTREAM_TIMEOUT');
  });

  const invalidOutputs: Array<[string, unknown]> = [
    [
      'a numeric probability field',
      {
        riskLevel: 'high',
        reasons: [{ category: 'urgency', text: 'דחוף' }],
        recommendedActions: ['אל תלחצו'],
        probability: 0.97,
      },
    ],
    [
      'a riskLevel outside the four levels',
      {
        riskLevel: 'certain',
        reasons: [{ category: 'urgency', text: 'דחוף' }],
        recommendedActions: ['אל תלחצו'],
      },
    ],
    [
      'empty reasons',
      { riskLevel: 'high', reasons: [], recommendedActions: ['אל תלחצו'] },
    ],
    [
      'a model-authored requestId (server-authoritative)',
      {
        riskLevel: 'high',
        reasons: [{ category: 'urgency', text: 'דחוף' }],
        recommendedActions: ['אל תלחצו'],
        requestId: '00000000-0000-4000-8000-000000000000',
      },
    ],
    [
      'a URL finding that is not a bare hostname',
      {
        riskLevel: 'high',
        reasons: [{ category: 'url_structure', text: 'קישור חשוד' }],
        recommendedActions: ['אל תלחצו'],
        urlFindings: [{ host: 'https://evil.example/login', flags: [] }],
      },
    ],
    ['a non-object report', 'just a string'],
  ];

  for (const [name, report] of invalidOutputs) {
    it(`rejects ${name} with 502 SCHEMA_INVALID`, async () => {
      const { response } = await post(validBody(), {
        provider: createMockProvider({ report }),
      });
      assert.equal(response.status, 502);
      assert.equal(await errorCode(response), 'SCHEMA_INVALID');
    });
  }
});

describe('POST /v1/analyze — refusal becomes unknown (T044)', () => {
  it('returns an unknown report rather than an error, without leaking refusal', async () => {
    const { response } = await post(validBody(), {
      provider: createMockProvider({ refuseAlways: true }),
    });

    assert.equal(response.status, 200);
    const report = await response.json();
    const parsed = RiskReportSchema.safeParse(report);
    assert.equal(parsed.success, true);
    assert.equal(parsed.data?.riskLevel, 'unknown');
    assert.ok((parsed.data?.limitations ?? []).length > 0);

    // Must not hint at WHY (telling an attacker what trips a refusal helps
    // them). Checked over the user-facing strings only — `policyVersion` is a
    // legitimate server-stamped field, not a leak.
    const userFacing = [
      ...(parsed.data?.reasons ?? []).map((reason) => reason.text),
      ...(parsed.data?.recommendedActions ?? []),
      ...(parsed.data?.limitations ?? []),
    ]
      .join(' ')
      .toLowerCase();
    for (const leak of ['refus', 'סירוב', 'policy', 'classifier', 'safety']) {
      assert.ok(!userFacing.includes(leak.toLowerCase()), `leaked: ${leak}`);
    }
  });
});

describe('POST /v1/analyze — language scope (T102)', () => {
  const unsupported: Array<[string, string]> = [
    ['Russian', 'Ваш пакет задержан в таможне. Оплатите сбор по ссылке.'],
    ['Arabic', 'مرحبا بك! يرجى تأكيد حسابك على الرابط.'],
  ];

  for (const [name, text] of unsupported) {
    it(`${name} input yields unknown + the language-scope limitation`, async () => {
      // The model is free to claim "high"; the server must override.
      const { response } = await post(validBody({ text }), {
        provider: createMockProvider({
          report: {
            riskLevel: 'high',
            reasons: [{ category: 'urgency', text: 'דחוף' }],
            recommendedActions: ['אל תלחצו'],
          },
        }),
      });

      assert.equal(response.status, 200);
      const report = (await response.json()) as {
        riskLevel: string;
        limitations: string[];
      };
      assert.equal(report.riskLevel, 'unknown');
      assert.ok(report.limitations.includes(LANGUAGE_SCOPE_LIMITATION_HE));
    });
  }

  const supported: Array<[string, string]> = [
    ['Hebrew-only', HEBREW_PHISH],
    [
      'English-only',
      'URGENT: your parcel is held at customs. Pay the fee at https://example.com within 24 hours.',
    ],
    [
      'Hebrew + English + URL + emoji + numbers',
      '⚠️ חבילה דחופה 🚚 — שלם 15 ₪ עכשיו!! See http://a.co',
    ],
  ];

  for (const [name, text] of supported) {
    it(`${name} input keeps the model's level and adds no limitation`, async () => {
      const { response } = await post(validBody({ text }), {
        provider: createMockProvider({
          report: {
            riskLevel: 'high',
            reasons: [{ category: 'urgency', text: 'דחוף' }],
            recommendedActions: ['אל תלחצו'],
          },
        }),
      });

      assert.equal(response.status, 200);
      const report = (await response.json()) as {
        riskLevel: string;
        limitations?: string[];
      };
      assert.equal(report.riskLevel, 'high');
      assert.ok(
        !(report.limitations ?? []).includes(LANGUAGE_SCOPE_LIMITATION_HE),
      );
    });
  }
});

describe('POST /v1/analyze — privacy', () => {
  it('never puts submitted text in the log line', async () => {
    const logs: Array<Record<string, unknown>> = [];
    const secret = 'SECRET-PASTED-NEEDLE-12345';
    await post(validBody({ text: `${HEBREW_PHISH} ${secret}` }), { logs });

    assert.equal(logs.length, 1);
    assert.deepEqual(Object.keys(logs[0] ?? {}).sort(), [
      'duration_ms',
      'requestId',
      'status',
    ]);
    assert.ok(!JSON.stringify(logs[0]).includes(secret));
    assert.equal(logs[0]?.requestId, REQUEST_ID);
  });

  it('never echoes submitted text in an error response', async () => {
    const secret = 'SECRET-PASTED-NEEDLE-12345';
    const { response } = await post(
      validBody({ text: `${secret} ${'א'.repeat(5000)}` }), // 400: too long
    );
    assert.equal(response.status, 400);
    const raw = await response.text();
    assert.ok(!raw.includes(secret));
  });

  it('redacts digit runs in an evidence snippet', async () => {
    const { response } = await post(validBody(), {
      provider: createMockProvider({
        report: {
          riskLevel: 'high',
          reasons: [
            {
              category: 'payment_request',
              text: 'בקשת תשלום',
              evidenceSnippet: 'כרטיס 4580123412341234 בתוקף',
            },
          ],
          recommendedActions: ['אל תלחצו'],
        },
      }),
    });

    assert.equal(response.status, 200);
    const report = (await response.json()) as {
      reasons: Array<{ evidenceSnippet?: string }>;
    };
    const snippet = report.reasons[0]?.evidenceSnippet ?? '';
    assert.ok(!snippet.includes('4580123412341234'));
    assert.ok(snippet.includes('•'));
  });
});

describe('POST /v1/analyze — reservation lifecycle', () => {
  const partial = [
    { model: 'claude-haiku-5-5', inputTokens: 1500, outputTokens: 500 },
  ];

  it('settles partial usage when the provider fails after billing', async () => {
    // The first attempt billed, then the call blew up: that usage must still
    // be settled, and settled only once.
    const handle = fakeEnv();
    const { response } = await post(validBody(), {
      env: handle,
      provider: createMockProvider({
        usage: partial,
        throws: new Error('upstream exploded'),
      }),
    });

    assert.equal(response.status, 502);
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(partial));
    assert.ok(usageToCents(partial) > 0);
  });

  it('settles usage billed across both attempts', async () => {
    const both = [
      { model: 'claude-haiku-5-5', inputTokens: 1500, outputTokens: 500 },
      { model: 'claude-sonnet-5-5', inputTokens: 1500, outputTokens: 500 },
    ];
    const handle = fakeEnv();
    await post(validBody(), {
      env: handle,
      provider: createMockProvider({
        usage: both,
        modelVersion: 'claude-sonnet-5-5',
      }),
    });

    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(both));
  });

  it('settles exactly once when the model output is invalid', async () => {
    // The output failed validation AFTER the upstream call billed: 502, and
    // the billed usage is still reconciled against the reservation.
    const handle = fakeEnv();
    const { response } = await post(validBody(), {
      env: handle,
      provider: createMockProvider({
        usage: partial,
        report: { riskLevel: 'certain', reasons: [], recommendedActions: [] },
      }),
    });

    assert.equal(response.status, 502);
    assert.equal(await errorCode(response), 'SCHEMA_INVALID');
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(partial));
  });

  it('settles zero when the request is cancelled before anything billed', async () => {
    const handle = fakeEnv();
    const aborted: AnalyzeProvider = {
      analyzeText: async () => {
        throw Object.assign(new Error('aborted'), { name: 'AbortError' });
      },
    };
    const { response } = await post(validBody(), {
      env: handle,
      provider: aborted,
    });

    assert.equal(response.status, 502); // no client disconnect → timeout code
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, 0);
  });

  it('never settles a reservation it did not take', async () => {
    const handle = fakeEnv({ cost: { allowed: false, retryAfterMs: 1000 } });
    const { response } = await post(validBody(), { env: handle });

    assert.equal(response.status, 429);
    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 0);
  });
});
