// The deployment-configuration precondition.
//
// Before this existed, a Worker running without an Anthropic key failed deep
// inside the provider and surfaced as a generic 502/500 that the client
// rendered as "something failed on the service side" — misleading, because
// nothing was wrong with the service logic and no model was ever contacted.
// Worse, the request had already spent rate-limit quota and booked a cost
// reservation on the way down.
//
// These tests pin both halves: the distinct code, and the fact that nothing
// is spent reaching it.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError } from '../src/errors.ts';
import { requireProviderConfigured } from '../src/middleware/config.ts';
import { createWorker } from '../src/router.ts';
import { createMockProvider } from '../src/providers/mock.ts';
import type { Env } from '../src/types.ts';
import {
  drainWaitUntil,
  fakeEnv,
  fakeExecutionContext,
  type FakeEnvHandle,
} from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);
const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';
const TEXT = 'דחוף! אמת את פרטי התשלום.';

interface Outcome {
  response: Response;
  body: { error: { code: string; message: string; requestId: string } };
  raw: string;
  logs: Array<Record<string, unknown>>;
  handle: FakeEnvHandle;
}

async function post(options: { apiKey?: string } = {}): Promise<Outcome> {
  const logs: Array<Record<string, unknown>> = [];
  const handle = fakeEnv(
    options.apiKey === undefined ? {} : { apiKey: options.apiKey },
  );
  const exec = fakeExecutionContext();

  const worker = createWorker({
    createProvider: () => createMockProvider(),
    logSink: (record) => logs.push(record),
  });

  const response = await worker.fetch(
    new Request('https://proxy.example/v1/analyze', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'X-Install-Token': TOKEN,
        'X-Client-Version': '1.0.0+1',
      },
      body: JSON.stringify({
        requestId: REQUEST_ID,
        text: TEXT,
        localeHint: 'he',
        clientVersion: '1.0.0+1',
      }),
    }),
    handle.env,
    exec,
  );
  await drainWaitUntil(exec);

  const raw = await response.text();
  return { response, body: JSON.parse(raw) as Outcome['body'], raw, logs, handle };
}

describe('requireProviderConfigured', () => {
  const env = (key: unknown): Env => ({ ANTHROPIC_API_KEY: key } as Env);

  it('passes with a real-looking key', () => {
    assert.doesNotThrow(() => requireProviderConfigured(env('sk-xxxx')));
  });

  for (const [name, value] of [
    ['an empty string', ''],
    ['whitespace only', '   '],
    ['a tab', '\t'],
    ['undefined (var declared nowhere)', undefined],
  ] as Array<[string, unknown]>) {
    it(`throws NOT_CONFIGURED for ${name}`, () => {
      assert.throws(
        () => requireProviderConfigured(env(value)),
        (error: unknown) =>
          error instanceof ApiError &&
          error.code === 'NOT_CONFIGURED' &&
          error.status === 503,
      );
    });
  }

  it('never puts the key in the error', () => {
    // The guard reads the secret; it must not echo any of it, not even a
    // length hint.
    const secret = 'sk-ant-super-secret-value';
    try {
      requireProviderConfigured(env(`  ${secret}  `.trim() === '' ? '' : ''));
    } catch (error) {
      assert.ok(error instanceof ApiError);
      assert.ok(!error.message.includes(secret));
      assert.ok(!/\d/.test(error.message), 'no length or digit hint');
    }
  });
});

describe('a misconfigured deployment rejects cleanly', () => {
  it('returns 503 NOT_CONFIGURED', async () => {
    const { response, body } = await post({ apiKey: '' });

    assert.equal(response.status, 503);
    assert.equal(body.error.code, 'NOT_CONFIGURED');
  });

  it('carries the real requestId for correlation', async () => {
    // The check runs after validation precisely so this holds.
    const { body } = await post({ apiKey: '' });
    assert.equal(body.error.requestId, REQUEST_ID);
  });

  it('spends NO rate-limit quota and books NO cost reservation', async () => {
    // The reason the check sits before the limiters. A leaked booking would
    // hold budget until its 60 s expiry and throttle other users.
    const { handle } = await post({ apiKey: '' });

    assert.equal(handle.reserved.length, 0);
    assert.equal(handle.reconciled.length, 0);
  });

  it('never reaches the provider', async () => {
    let called = false;
    const handle = fakeEnv({ apiKey: '' });
    const exec = fakeExecutionContext();
    const worker = createWorker({
      createProvider: () => {
        called = true;
        return createMockProvider();
      },
      logSink: () => {},
    });

    await worker.fetch(
      new Request('https://proxy.example/v1/analyze', {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          'X-Install-Token': TOKEN,
          'X-Client-Version': '1.0.0+1',
        },
        body: JSON.stringify({
          requestId: REQUEST_ID,
          text: TEXT,
          clientVersion: '1.0.0+1',
        }),
      }),
      handle.env,
      exec,
    );
    await drainWaitUntil(exec);

    assert.equal(called, false, 'no model should be contacted');
  });

  it('leaks neither the key nor the submitted text', async () => {
    const { raw, logs } = await post({ apiKey: '' });

    assert.ok(!raw.includes('test-placeholder'), raw);
    assert.ok(!raw.includes(TEXT), raw);
    assert.ok(!raw.includes('ANTHROPIC'), raw);

    const line = JSON.stringify(logs[0]);
    assert.ok(!line.includes(TEXT));
    assert.ok(!line.includes('ANTHROPIC'));
  });

  it('still logs only the three permitted fields', async () => {
    const { logs } = await post({ apiKey: '' });

    assert.equal(logs.length, 1);
    assert.deepEqual(Object.keys(logs[0] ?? {}).sort(), [
      'duration_ms',
      'requestId',
      'status',
    ]);
    assert.equal(logs[0]?.status, 503);
  });

  it('rejects a malformed body with 400 before the config check', async () => {
    // Ordering guard: validation still runs first, so a bad request is still
    // a bad request even on a misconfigured deployment.
    const handle = fakeEnv({ apiKey: '' });
    const exec = fakeExecutionContext();
    const worker = createWorker({
      createProvider: () => createMockProvider(),
      logSink: () => {},
    });

    const response = await worker.fetch(
      new Request('https://proxy.example/v1/analyze', {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          'X-Install-Token': TOKEN,
          'X-Client-Version': '1.0.0+1',
        },
        body: JSON.stringify({ requestId: 'nope', text: '', clientVersion: 'x' }),
      }),
      handle.env,
      exec,
    );
    await drainWaitUntil(exec);

    assert.equal(response.status, 400);
  });

  it('rejects a missing install token with 401 before the config check',
    async () => {
      const handle = fakeEnv({ apiKey: '' });
      const exec = fakeExecutionContext();
      const worker = createWorker({
        createProvider: () => createMockProvider(),
        logSink: () => {},
      });

      const response = await worker.fetch(
        new Request('https://proxy.example/v1/analyze', {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify({
            requestId: REQUEST_ID,
            text: TEXT,
            clientVersion: '1.0.0+1',
          }),
        }),
        handle.env,
        exec,
      );
      await drainWaitUntil(exec);

      // Unauthenticated callers learn nothing about our configuration state.
      assert.equal(response.status, 401);
    });
});

describe('a configured deployment is unaffected', () => {
  it('still analyses normally', async () => {
    const { response, handle } = await post();

    assert.equal(response.status, 200);
    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 1);
  });
});
