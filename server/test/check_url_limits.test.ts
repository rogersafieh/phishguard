// T415: the link-check rate-limit buckets (FR-24, NFR-15 as amended).
//
// The central claim: an AI-free check is metered SEPARATELY from analysis and
// incurs no AI-provider cost. It is NOT free of all cost — it consumes Workers
// request quota, CPU time and Durable Object operations — which is exactly why
// the third assertion below matters. Three things must hold, and each is
// asserted here rather than left to the reading of the code:
//
//   1. the check addresses `urlcheck:`-prefixed Durable Object instances, so
//      it cannot drain a user's paid-analysis allowance;
//   2. it reserves no AI cost budget — the cost DO is never even resolved;
//   3. it is still bounded, because an endpoint with no AI cost still consumes
//      a finite hosting allowance and is still an abuse surface.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { createWorker } from '../src/router.ts';
import type { AnalyzeProvider } from '../src/providers/types.ts';
import {
  URL_CHECK_BUCKET_PREFIX,
  URL_CHECK_INSTALL_LIMIT,
  URL_CHECK_INSTALL_WINDOW_MS,
  URL_CHECK_IP_LIMIT,
  URL_CHECK_IP_WINDOW_MS,
  enforceLimits,
  enforceUrlCheckLimits,
} from '../src/middleware/limits.ts';
// From sliding_window.ts rather than the Durable Object module: the DO module
// carries a runtime `cloudflare:workers` import that Node cannot load.
import {
  INSTALL_LIMIT,
  INSTALL_WINDOW_MS,
} from '../src/durable/sliding_window.ts';
import { ApiError } from '../src/errors.ts';
import { bucketEnv, fakeEnv, fakeExecutionContext } from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);
const IP = '203.0.113.7';

function forbiddenProvider(): AnalyzeProvider {
  throw new Error('createProvider must not be called for a link check.');
}

/// POSTs one link check through the real router against `env`.
async function checkOnce(
  env: ReturnType<typeof bucketEnv>,
  requestId: string,
): Promise<Response> {
  const request = new Request('https://proxy.example/v1/check-url', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'X-Install-Token': TOKEN,
      'cf-connecting-ip': IP,
    },
    body: JSON.stringify({
      requestId,
      text: 'https://example.com/',
      clientVersion: '1.0.0',
    }),
  });
  const worker = createWorker({ createProvider: forbiddenProvider });
  return await worker.fetch(request, env.env, fakeExecutionContext());
}

function uuid(n: number): string {
  return `9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3${n.toString().padStart(3, '0')}`;
}

describe('the link-check bucket is separate from the analysis bucket', () => {
  it('addresses urlcheck-prefixed instances on both namespaces', async () => {
    const env = bucketEnv();
    await checkOnce(env, uuid(1));

    const install = env.names.find((entry) => entry.namespace === 'install');
    const ip = env.names.find((entry) => entry.namespace === 'ip');
    assert.equal(install?.name, `${URL_CHECK_BUCKET_PREFIX}${TOKEN}`);
    assert.equal(ip?.name, `${URL_CHECK_BUCKET_PREFIX}${IP}`);
    // Not the bare names the analyze path uses.
    assert.notEqual(install?.name, TOKEN);
    assert.notEqual(ip?.name, IP);
  });

  it('passes its own limit and window, not the analyze values', async () => {
    const env = bucketEnv();
    await checkOnce(env, uuid(2));

    const install = env.checks.find((c) => c.namespace === 'install');
    assert.deepEqual(install?.override, {
      limit: URL_CHECK_INSTALL_LIMIT,
      windowMs: URL_CHECK_INSTALL_WINDOW_MS,
    });
    const ip = env.checks.find((c) => c.namespace === 'ip');
    assert.deepEqual(ip?.override, {
      limit: URL_CHECK_IP_LIMIT,
      windowMs: URL_CHECK_IP_WINDOW_MS,
    });
  });

  it('an exhausted ANALYSIS allowance still permits a link check', async () => {
    // The requirement, stated as a test: a user who has used all ten analyses
    // can still check a link, because the two allowances are different
    // windows. Driven at the limiter level rather than through `enforceLimits`,
    // because that also reserves cost and `bucketEnv` forbids touching the
    // cost DO.
    const env = bucketEnv();
    const install = env.env.INSTALL_LIMITER;

    // Drain the bare-named install bucket — the analyze one.
    for (let i = 0; i < INSTALL_LIMIT; i += 1) {
      const decision = await install.get(install.idFromName(TOKEN)).check();
      assert.equal(decision.allowed, true);
    }
    const exhausted = await install.get(install.idFromName(TOKEN)).check();
    assert.equal(exhausted.allowed, false, 'the analyze bucket should be spent');

    // The link check is unaffected, and goes all the way through the router.
    const response = await checkOnce(env, uuid(50));
    assert.equal(response.status, 200);
  });

  it('does not consume the analysis allowance', async () => {
    // Driven at the limiter level, because `enforceLimits` also reserves cost
    // and `bucketEnv` deliberately forbids touching the cost DO.
    const env = bucketEnv();

    // Spend the entire link-check allowance.
    for (let i = 0; i < URL_CHECK_INSTALL_LIMIT; i += 1) {
      await enforceUrlCheckLimits(env.env, TOKEN, IP);
    }
    await assert.rejects(
      () => enforceUrlCheckLimits(env.env, TOKEN, IP),
      (error: unknown) => {
        assert.ok(error instanceof ApiError);
        assert.equal(error.code, 'RATE_LIMITED');
        return true;
      },
    );

    // The analyze install bucket is untouched: its own window still allows a
    // full INSTALL_LIMIT of requests.
    const install = env.env.INSTALL_LIMITER;
    for (let i = 0; i < INSTALL_LIMIT; i += 1) {
      const decision = await install.get(install.idFromName(TOKEN)).check();
      assert.equal(
        decision.allowed,
        true,
        `analyze request ${i + 1} was refused after link checks`,
      );
    }
  });
});

describe('the link check books no AI cost budget', () => {
  it('never resolves the cost-ceiling namespace', async () => {
    // `bucketEnv().env.COST_CEILING` throws on any property access, so this
    // passing at all is the assertion.
    const env = bucketEnv();
    await enforceUrlCheckLimits(env.env, TOKEN, IP);
    assert.ok(
      !env.names.some((entry) => entry.namespace === 'cost'),
      'the cost namespace was addressed',
    );
  });

  it('the analyze path, by contrast, does reserve', async () => {
    // Guards against the opposite mistake: this change must not have removed
    // cost control from the path that actually spends money.
    const handle = fakeEnv();
    await enforceLimits(handle.env, TOKEN, IP, uuid(9));
    assert.equal(handle.reserved.length, 1);
    assert.ok((handle.reserved[0]?.maxCents ?? 0) > 0);
  });

  it('returns nothing to reconcile', async () => {
    const env = bucketEnv();
    const result = await enforceUrlCheckLimits(env.env, TOKEN, IP);
    assert.equal(result, undefined);
  });
});

describe('the bucket is generous but finite', () => {
  it('allows more than the analysis limit, having no AI-provider cost', () => {
    assert.ok(URL_CHECK_INSTALL_LIMIT > INSTALL_LIMIT);
  });

  it('keeps the same 10-minute window as NFR-15, for comparability', () => {
    assert.equal(URL_CHECK_INSTALL_WINDOW_MS, INSTALL_WINDOW_MS);
  });

  it('is bounded rather than unlimited', () => {
    // Because "no AI-provider cost" is not "no cost": each request spends
    // hosting request quota, CPU time and DO operations out of a finite daily
    // allowance. An unbounded bucket would be a denial-of-wallet surface even
    // with the AI path untouched.
    assert.ok(Number.isFinite(URL_CHECK_INSTALL_LIMIT));
    assert.ok(Number.isFinite(URL_CHECK_IP_LIMIT));
    assert.ok(URL_CHECK_INSTALL_LIMIT > 0);
    assert.ok(URL_CHECK_IP_LIMIT > 0);
  });

  it('rejects the request past the limit with a 429 and a wait', async () => {
    const env = bucketEnv();
    for (let i = 0; i < URL_CHECK_INSTALL_LIMIT; i += 1) {
      const response = await checkOnce(env, uuid(200 + i));
      assert.equal(response.status, 200, `request ${i + 1} should be allowed`);
    }
    const refused = await checkOnce(env, uuid(299));
    assert.equal(refused.status, 429);
    const body = (await refused.json()) as {
      error: { code: string; retryAfterMs?: number };
    };
    assert.equal(body.error.code, 'RATE_LIMITED');
    assert.ok((body.error.retryAfterMs ?? 0) > 0);
    assert.ok(refused.headers.has('retry-after'));
  });

  it('the IP bucket backstops install-token rotation', async () => {
    // A caller who mints a fresh token per request escapes the install bucket
    // but not the IP one.
    const env = bucketEnv();
    let allowed = 0;
    for (let i = 0; i < URL_CHECK_IP_LIMIT + 5; i += 1) {
      try {
        await enforceUrlCheckLimits(env.env, `rotating-${i}`.padEnd(40, 'x'), IP);
        allowed += 1;
      } catch {
        break;
      }
    }
    assert.equal(allowed, URL_CHECK_IP_LIMIT);
  });

  it('a malformed body is refused before any quota is spent', async () => {
    const env = bucketEnv();
    const request = new Request('https://proxy.example/v1/check-url', {
      method: 'POST',
      headers: {
        'content-type': 'application/json',
        'X-Install-Token': TOKEN,
      },
      body: '{"nope":true}',
    });
    const worker = createWorker({ createProvider: forbiddenProvider });
    const response = await worker.fetch(
      request,
      env.env,
      fakeExecutionContext(),
    );
    assert.equal(response.status, 400);
    assert.equal(
      env.checks.length,
      0,
      'validation must run before the limiters',
    );
  });
});
