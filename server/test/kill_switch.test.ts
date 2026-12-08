// Feature 010, T1018: the AI kill switch. DISABLED = "true" refuses every
// analyse as NOT_CONFIGURED before quota, budget or provider; the link check
// keeps working; any other value leaves the service on.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError } from '../src/errors.ts';
import { requireServiceEnabled } from '../src/middleware/config.ts';
import { createWorker } from '../src/router.ts';
import { createMockProvider } from '../src/providers/mock.ts';
import type { Env } from '../src/types.ts';
import { drainWaitUntil, fakeEnv, fakeExecutionContext } from './support/fake_env.ts';

const TOKEN = 'k'.repeat(40);
const REQUEST_ID = '0b5c6a3e-1f2d-4c8b-9a7e-2d4f6a8b0c1e';

async function call(path: string, disabled: string, onProvider = () => {}) {
  const handle = fakeEnv({ disabled });
  const exec = fakeExecutionContext();
  const worker = createWorker({
    createProvider: () => {
      onProvider();
      return createMockProvider();
    },
    logSink: () => {},
  });
  const text = path === '/v1/analyze' ? 'דחוף! אמת את פרטי התשלום.' : 'https://example.com/x';
  const response = await worker.fetch(
    new Request(`https://proxy.example${path}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'X-Install-Token': TOKEN, 'X-Client-Version': '1.0.0' },
      body: JSON.stringify({
        requestId: REQUEST_ID,
        text,
        clientVersion: '1.0.0',
        ...(path === '/v1/analyze' ? { localeHint: 'he' } : {}),
      }),
    }),
    handle.env,
    exec,
  );
  await drainWaitUntil(exec);
  return { response, body: (await response.json()) as { error?: { code: string } }, handle };
}

describe('the AI kill switch', () => {
  for (const value of ['true', 'TRUE', ' true ']) {
    it(`"${value}" switches the AI check off`, () => {
      assert.throws(
        () => requireServiceEnabled({ DISABLED: value } as Env),
        (error: unknown) => error instanceof ApiError && error.code === 'NOT_CONFIGURED' && error.status === 503,
      );
    });
  }

  for (const value of ['false', '', 'yes', '1', 'ture', undefined]) {
    it(`${JSON.stringify(value)} leaves it on`, () => {
      assert.doesNotThrow(() => requireServiceEnabled({ DISABLED: value } as unknown as Env));
    });
  }

  it('refuses before quota, budget or provider', async () => {
    let built = false;
    const { response, body, handle } = await call('/v1/analyze', 'true', () => {
      built = true;
    });
    assert.equal(response.status, 503);
    assert.equal(body.error?.code, 'NOT_CONFIGURED');
    assert.equal(handle.reserved.length, 0);
    assert.equal(handle.reconciled.length, 0);
    assert.equal(built, false);
  });

  it('leaves the AI-free link check working', async () => {
    const { response } = await call('/v1/check-url', 'true');
    assert.equal(response.status, 200);
  });

  it('switched on, the AI check answers', async () => {
    const { response } = await call('/v1/analyze', 'false');
    assert.equal(response.status, 200);
  });
});
