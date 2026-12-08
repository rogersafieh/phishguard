// T076 + T078: the cost ceiling releases its reservations on every exit path,
// and the ceiling itself cannot be overshot.
//
// SCOPE — READ THIS BEFORE TRUSTING THE WORD "CONCURRENT".
// The reservation tests below apply operations to the PURE state machine in
// `durable/cost_logic.ts`, one after another. That models a Durable Object
// faithfully, because a DO serialises its own execution: Cloudflare's input
// gates deliver no new event while the object is running JS or awaiting
// storage, so concurrent `reserve()` callers are applied in some sequential
// order — exactly what is simulated here. What these tests therefore prove is
// that NO sequential order can overshoot the ceiling.
//
// They do NOT prove that the Workers runtime actually serialises, that storage
// is durable, or that `blockConcurrencyWhile` behaves as documented. Those are
// runtime guarantees and remain T116. T077 (the miniflare burst test against a
// real InstallRateLimiter) is likewise still open — see the note in tasks.md.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  CEILING_FALLBACK_CENTS,
  initialState,
  nextUtcMidnightIso,
  normalizeState,
  reconcile,
  reserve,
  RESERVATION_TTL_MS,
} from '../src/durable/cost_logic.ts';
import { MAX_COST_CENTS } from '../src/providers/budget.ts';
import { createWorker } from '../src/router.ts';
import { createMockProvider } from '../src/providers/mock.ts';
import type { AnalyzeProvider } from '../src/providers/types.ts';
import { usageToCents } from '../src/providers/pricing.ts';
import {
  drainWaitUntil,
  fakeEnv,
  fakeExecutionContext,
  type FakeEnvHandle,
} from './support/fake_env.ts';

const TOKEN = 'a'.repeat(40);
const REQUEST_ID = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';
const NOW = Date.UTC(2026, 10, 22, 12, 0, 0);

// --- T076: every exit path settles the reservation exactly once -------------

/// Drives one analyse through the real router with a mock provider.
async function analyse(options: {
  provider?: AnalyzeProvider;
  abort?: boolean;
}): Promise<FakeEnvHandle> {
  const handle = fakeEnv();
  const exec = fakeExecutionContext();
  const controller = new AbortController();

  const request = new Request('https://proxy.example/v1/analyze', {
    method: 'POST',
    headers: {
      'content-type': 'application/json',
      'X-Install-Token': TOKEN,
      'X-Client-Version': '1.0.0+1',
    },
    body: JSON.stringify({
      requestId: REQUEST_ID,
      text: 'דחוף! אמת את פרטי התשלום.',
      localeHint: 'he',
      clientVersion: '1.0.0+1',
    }),
    signal: controller.signal,
  });

  if (options.abort === true) {
    controller.abort();
  }

  const worker = createWorker({
    createProvider: () => options.provider ?? createMockProvider(),
    logSink: () => {},
  });

  await worker.fetch(request, handle.env, exec);
  await drainWaitUntil(exec);
  return handle;
}

describe('T076: reconcile runs on every exit path', () => {
  const usage = [
    { model: 'claude-haiku-5-5', inputTokens: 1500, outputTokens: 400 },
  ];

  it('settles once on successful completion', async () => {
    const handle = await analyse({
      provider: createMockProvider({ usage }),
    });

    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.requestId, REQUEST_ID);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(usage));
  });

  it('settles once when the upstream call times out', async () => {
    const timeout = Object.assign(new Error('timed out'), {
      name: 'TimeoutError',
    });
    const handle = await analyse({
      provider: createMockProvider({ usage, throws: timeout }),
    });

    // Billed usage from the attempt that did run is still settled.
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(usage));
  });

  it('settles once when the client disconnects (cancellation)', async () => {
    const aborted = Object.assign(new Error('aborted'), {
      name: 'AbortError',
    });
    const handle = await analyse({
      provider: createMockProvider({ usage: [], throws: aborted }),
      abort: true,
    });

    // Nothing billed, but the booking must still be released — otherwise it
    // holds budget until its 60 s expiry and throttles other users.
    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, 0);
  });

  it('settles once when the provider fails outright', async () => {
    const handle = await analyse({
      provider: createMockProvider({ usage, throws: new Error('boom') }),
    });
    assert.equal(handle.reconciled.length, 1);
  });

  it('settles once when the model output fails validation', async () => {
    const handle = await analyse({
      provider: createMockProvider({
        usage,
        report: { riskLevel: 'certain', reasons: [], recommendedActions: [] },
      }),
    });
    assert.equal(handle.reconciled.length, 1);
    assert.equal(handle.reconciled[0]?.actualCents, usageToCents(usage));
  });

  it('never settles a reservation it did not take', async () => {
    const handle = fakeEnv({ cost: { allowed: false, retryAfterMs: 1000 } });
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
        body: JSON.stringify({
          requestId: REQUEST_ID,
          text: 'הודעה',
          clientVersion: '1.0.0+1',
        }),
      }),
      handle.env,
      exec,
    );
    await drainWaitUntil(exec);

    assert.equal(response.status, 429);
    assert.equal(handle.reserved.length, 1);
    assert.equal(handle.reconciled.length, 0);
  });
});

// --- T078: the ceiling holds, expiry evicts, the day resets ----------------

describe('T078: no sequential order of reservations overshoots the ceiling', () => {
  it('admits reservations until the ceiling and then refuses', () => {
    let state = initialState(500, NOW);
    let admitted = 0;

    // 50 callers against a $5.00 ceiling, applied in sequence — the order a
    // Durable Object's input gates impose on concurrent callers.
    for (let i = 0; i < 50; i += 1) {
      const next = reserve(state, NOW, {
        requestId: `req-${i}`,
        maxCents: MAX_COST_CENTS,
      });
      if (next.decision.allowed) {
        state = next.state;
        admitted += 1;
      }
    }

    assert.equal(admitted, 50, '50 × 6c fits inside a 500c ceiling');
    assert.ok(state.spentCents + state.reservedCents <= state.ceilingCents);
  });

  it('holds the approved 50-cent test budget: 8 checks in flight, then refusal', () => {
    let state = initialState(CEILING_FALLBACK_CENTS, NOW);
    const outcomes: boolean[] = [];
    for (let i = 0; i < 10; i += 1) {
      const next = reserve(state, NOW, { requestId: `req-${i}`, maxCents: MAX_COST_CENTS });
      outcomes.push(next.decision.allowed);
      if (next.decision.allowed) {
        state = next.state;
      }
    }
    assert.equal(CEILING_FALLBACK_CENTS, 50);
    assert.deepEqual(outcomes, [true, true, true, true, true, true, true, true, false, false]);
    assert.ok(state.spentCents + state.reservedCents <= 50);
  });

  it('refuses the request that would breach the ceiling, not the one after', () => {
    // A tight ceiling makes the boundary explicit: 2 × 6c fits in 15c, the
    // third does not.
    let state = initialState(15, NOW);
    const outcomes: boolean[] = [];

    for (let i = 0; i < 4; i += 1) {
      const next = reserve(state, NOW, {
        requestId: `req-${i}`,
        maxCents: MAX_COST_CENTS,
      });
      outcomes.push(next.decision.allowed);
      if (next.decision.allowed) {
        state = next.state;
      }
    }

    assert.deepEqual(outcomes, [true, true, false, false]);
    assert.equal(state.reservedCents, 12);
  });

  it('a refused reservation books nothing and leaves state untouched', () => {
    let state = initialState(MAX_COST_CENTS, NOW);
    state = reserve(state, NOW, { requestId: 'a', maxCents: MAX_COST_CENTS })
      .state;
    const before = structuredClone(state);

    const refused = reserve(state, NOW, {
      requestId: 'b',
      maxCents: MAX_COST_CENTS,
    });

    assert.equal(refused.decision.allowed, false);
    assert.deepEqual(refused.state.reservations, before.reservations);
    assert.equal(refused.state.reservedCents, before.reservedCents);
  });

  it('settled spend never exceeds the ceiling even at worst-case cost', () => {
    let state = initialState(CEILING_FALLBACK_CENTS, NOW);
    const accepted: string[] = [];

    for (let i = 0; i < 1000; i += 1) {
      const next = reserve(state, NOW, {
        requestId: `req-${i}`,
        maxCents: MAX_COST_CENTS,
      });
      if (!next.decision.allowed) {
        break;
      }
      state = next.state;
      accepted.push(`req-${i}`);
    }

    // Every admitted request then bills the most it possibly could.
    for (const requestId of accepted) {
      state = reconcile(state, NOW, {
        requestId,
        actualCents: MAX_COST_CENTS,
      });
    }

    assert.equal(state.reservations.length, 0);
    assert.equal(state.reservedCents, 0);
    assert.ok(
      state.spentCents <= state.ceilingCents,
      `settled ${state.spentCents}c against ${state.ceilingCents}c`,
    );
  });

  it('frees capacity once a reservation settles for less than it booked', () => {
    // A ceiling of 13c holds two 6c bookings with 1c spare, so the effect of
    // settling cheaply is observable. (With a ceiling of exactly one booking,
    // ANY settled spend leaves under 6c of headroom and the next request is
    // still refused — correct, but it demonstrates nothing.)
    const ceiling = 2 * MAX_COST_CENTS + 1;
    let state = initialState(ceiling, NOW);
    state = reserve(state, NOW, { requestId: 'a', maxCents: MAX_COST_CENTS })
      .state;
    state = reserve(state, NOW, { requestId: 'b', maxCents: MAX_COST_CENTS })
      .state;
    assert.equal(state.reservedCents, 12);

    // Refused: a third booking would need 18c of a 13c ceiling.
    assert.equal(
      reserve(state, NOW, { requestId: 'c', maxCents: MAX_COST_CENTS })
        .decision.allowed,
      false,
    );

    // 'a' actually cost a fraction of a cent, which releases its 6c booking
    // and charges almost nothing — so 'c' now fits.
    state = reconcile(state, NOW, { requestId: 'a', actualCents: 0.05 });
    assert.equal(state.reservedCents, MAX_COST_CENTS);
    assert.equal(
      reserve(state, NOW, { requestId: 'c', maxCents: MAX_COST_CENTS })
        .decision.allowed,
      true,
    );
  });
});

describe('T078: stale reservations expire after 60 s', () => {
  it('evicts a reservation older than the TTL and frees its budget', () => {
    let state = initialState(MAX_COST_CENTS, NOW);
    state = reserve(state, NOW, {
      requestId: 'leaked',
      maxCents: MAX_COST_CENTS,
    }).state;
    assert.equal(state.reservations.length, 1);

    // Just before expiry it still holds the budget.
    const justBefore = NOW + RESERVATION_TTL_MS - 1;
    assert.equal(normalizeState(state, justBefore).reservations.length, 1);
    assert.equal(
      reserve(state, justBefore, { requestId: 'x', maxCents: MAX_COST_CENTS })
        .decision.allowed,
      false,
    );

    // Past expiry it is evicted and the budget is reusable.
    const justAfter = NOW + RESERVATION_TTL_MS + 1;
    const normalized = normalizeState(state, justAfter);
    assert.equal(normalized.reservations.length, 0);
    assert.equal(normalized.reservedCents, 0);
    assert.equal(
      reserve(state, justAfter, { requestId: 'x', maxCents: MAX_COST_CENTS })
        .decision.allowed,
      true,
    );
  });

  it('expiry does not erase spend that was already settled', () => {
    let state = initialState(CEILING_FALLBACK_CENTS, NOW);
    state = reserve(state, NOW, { requestId: 'a', maxCents: MAX_COST_CENTS })
      .state;
    state = reconcile(state, NOW, { requestId: 'a', actualCents: 3 });

    const later = normalizeState(state, NOW + RESERVATION_TTL_MS + 1);
    assert.equal(later.spentCents, 3);
  });

  it('a late reconcile for an already-evicted reservation still bills', () => {
    // The request finished after its booking expired. The booking is gone, so
    // there is nothing to release, but the money was spent and must be
    // recorded or the ceiling under-counts real cost.
    let state = initialState(CEILING_FALLBACK_CENTS, NOW);
    state = reserve(state, NOW, { requestId: 'slow', maxCents: MAX_COST_CENTS })
      .state;

    const afterExpiry = NOW + RESERVATION_TTL_MS + 1;
    state = reconcile(state, afterExpiry, {
      requestId: 'slow',
      actualCents: 2,
    });

    assert.equal(state.reservations.length, 0);
    assert.equal(state.spentCents, 2);
  });
});

describe('T078: the day resets at UTC midnight', () => {
  it('returns spentCents to zero on the first call after midnight', () => {
    let state = initialState(CEILING_FALLBACK_CENTS, NOW);
    state = reserve(state, NOW, { requestId: 'a', maxCents: MAX_COST_CENTS })
      .state;
    state = reconcile(state, NOW, { requestId: 'a', actualCents: 120 });
    assert.equal(state.spentCents, 120);

    const midnight = Date.parse(state.resetAtUtc);
    const afterReset = normalizeState(state, midnight);

    assert.equal(afterReset.spentCents, 0);
    assert.equal(afterReset.reservedCents, 0);
    assert.equal(afterReset.reservations.length, 0);
  });

  it('does not reset a millisecond before midnight', () => {
    let state = initialState(CEILING_FALLBACK_CENTS, NOW);
    state = reserve(state, NOW, { requestId: 'a', maxCents: MAX_COST_CENTS })
      .state;
    state = reconcile(state, NOW, { requestId: 'a', actualCents: 120 });

    const justBefore = Date.parse(state.resetAtUtc) - 1;
    assert.equal(normalizeState(state, justBefore).spentCents, 120);
  });

  it('rolls the reset stamp forward to the NEXT midnight', () => {
    const state = initialState(CEILING_FALLBACK_CENTS, NOW);
    const midnight = Date.parse(state.resetAtUtc);
    const afterReset = normalizeState(state, midnight);

    assert.equal(
      afterReset.resetAtUtc,
      nextUtcMidnightIso(midnight),
      'a reset must schedule the following day, not repeat today',
    );
    assert.ok(Date.parse(afterReset.resetAtUtc) > midnight);
  });

  it('a full ceiling becomes spendable again the next day', () => {
    let state = initialState(MAX_COST_CENTS, NOW);
    state = reserve(state, NOW, { requestId: 'a', maxCents: MAX_COST_CENTS })
      .state;
    state = reconcile(state, NOW, {
      requestId: 'a',
      actualCents: MAX_COST_CENTS,
    });
    assert.equal(
      reserve(state, NOW, { requestId: 'b', maxCents: MAX_COST_CENTS })
        .decision.allowed,
      false,
    );

    const tomorrow = Date.parse(state.resetAtUtc) + 1;
    assert.equal(
      reserve(state, tomorrow, { requestId: 'b', maxCents: MAX_COST_CENTS })
        .decision.allowed,
      true,
    );
  });
});
