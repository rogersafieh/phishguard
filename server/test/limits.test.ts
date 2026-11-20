import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { ApiError } from '../src/errors.ts';
import type { LimitDecision } from '../src/durable/sliding_window.ts';
import {
  enforceLimits,
  MAX_COST_CENTS,
  releaseReservation,
} from '../src/middleware/limits.ts';
import type { Env } from '../src/types.ts';

// Records the reconcile calls the cost-ceiling stub receives.
const reconciled: Array<{ requestId: string; actualCents: number }> = [];

// Fake DO namespace: get(...).check() / .reserve() return a canned decision.
function fakeNamespace(decision: LimitDecision): unknown {
  const stub = {
    check: async (): Promise<LimitDecision> => decision,
    reserve: async (): Promise<LimitDecision> => decision,
    reconcile: async (input: {
      requestId: string;
      actualCents: number;
    }): Promise<void> => {
      reconciled.push(input);
    },
  };
  return { idFromName: (_name: string) => ({}), get: (_id: unknown) => stub };
}

const ALLOW: LimitDecision = { allowed: true };

function fakeEnv(
  install: LimitDecision,
  ip: LimitDecision,
  cost: LimitDecision,
): Env {
  return {
    INSTALL_LIMITER: fakeNamespace(install),
    IP_LIMITER: fakeNamespace(ip),
    COST_CEILING: fakeNamespace(cost),
    ANTHROPIC_API_KEY: '',
    DAILY_CEILING_CENTS: '500',
    IP_LIMIT_PER_HOUR: '60',
    DISABLED: 'false',
    ALERT_WEBHOOK_URL: '',
  } as unknown as Env;
}

describe('enforceLimits', () => {
  it('returns a reservation token when all three limiters allow', async () => {
    const token = await enforceLimits(
      fakeEnv(ALLOW, ALLOW, ALLOW),
      'install-tok',
      '203.0.113.5',
      'rid-1',
    );
    assert.deepEqual(token, {
      requestId: 'rid-1',
      reservedCents: MAX_COST_CENTS,
    });
  });

  it('throws RATE_LIMITED when the install limiter rejects', async () => {
    const env = fakeEnv({ allowed: false, retryAfterMs: 1234 }, ALLOW, ALLOW);
    await assert.rejects(
      enforceLimits(env, 'tok', 'ip', 'rid'),
      (err: unknown) =>
        err instanceof ApiError &&
        err.code === 'RATE_LIMITED' &&
        err.retryAfterMs === 1234,
    );
  });

  it('throws RATE_LIMITED when the IP limiter rejects', async () => {
    const env = fakeEnv(ALLOW, { allowed: false, retryAfterMs: 42 }, ALLOW);
    await assert.rejects(
      enforceLimits(env, 'tok', 'ip', 'rid'),
      ApiError,
    );
  });

  it('throws RATE_LIMITED when the cost ceiling rejects', async () => {
    const env = fakeEnv(ALLOW, ALLOW, { allowed: false, retryAfterMs: 777 });
    await assert.rejects(
      enforceLimits(env, 'tok', 'ip', 'rid'),
      (err: unknown) =>
        err instanceof ApiError &&
        err.code === 'RATE_LIMITED' &&
        err.retryAfterMs === 777,
    );
  });

  it('does not reserve cost when an earlier limiter rejects', async () => {
    reconciled.length = 0;
    // Install rejects first → the cost ceiling is never reached, so there is
    // no booking to leak. (Reserve is deliberately LAST in the chain.)
    await assert.rejects(
      enforceLimits(
        fakeEnv({ allowed: false, retryAfterMs: 1 }, ALLOW, ALLOW),
        'tok',
        'ip',
        'rid',
      ),
      ApiError,
    );
    assert.equal(reconciled.length, 0);
  });
});

describe('releaseReservation', () => {
  it('reconciles the booking with the actual spend', async () => {
    reconciled.length = 0;
    const env = fakeEnv(ALLOW, ALLOW, ALLOW);
    const token = await enforceLimits(env, 'tok', 'ip', 'rid-9');

    await releaseReservation(env, token, 3);

    assert.deepEqual(reconciled, [{ requestId: 'rid-9', actualCents: 3 }]);
  });

  it('settles 0 cents when nothing was billed', async () => {
    reconciled.length = 0;
    const env = fakeEnv(ALLOW, ALLOW, ALLOW);
    const token = await enforceLimits(env, 'tok', 'ip', 'rid-10');

    await releaseReservation(env, token, 0);

    assert.deepEqual(reconciled, [{ requestId: 'rid-10', actualCents: 0 }]);
  });
});
