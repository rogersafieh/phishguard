// Unit tests for the PURE cost-ceiling state transitions only. They do NOT
// exercise the Durable Object runtime: storage durability, per-instance
// serialisation and input-gate atomicity are properties of the Workers runtime
// and are only verifiable by a Workers-runtime integration test (see T116).

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  CEILING_FALLBACK_CENTS,
  initialState,
  nextUtcMidnightIso,
  reconcile,
  reserve,
  RESERVATION_TTL_MS,
  resolveCeilingCents,
} from '../src/durable/cost_logic.ts';

const T0 = Date.parse('2026-06-15T10:00:00.000Z');

describe('reserve', () => {
  it('allows within the ceiling and books the reservation', () => {
    const { state, decision } = reserve(initialState(500, T0), T0, {
      requestId: 'a',
      maxCents: 4,
    });
    assert.equal(decision.allowed, true);
    assert.equal(state.reservedCents, 4);
    assert.equal(state.reservations.length, 1);
    assert.equal(state.reservations[0]!.expiresAt, T0 + RESERVATION_TTL_MS);
  });

  it('rejects when the reservation would breach the ceiling', () => {
    const afterFirst = reserve(initialState(500, T0), T0, {
      requestId: 'a',
      maxCents: 400,
    }).state;
    const { decision } = reserve(afterFirst, T0, {
      requestId: 'b',
      maxCents: 200,
    });
    assert.equal(decision.allowed, false);
    assert.equal(decision.retryAfterMs, Date.parse(afterFirst.resetAtUtc) - T0);
  });

  it('evicts an expired reservation before deciding', () => {
    const booked = reserve(initialState(500, T0), T0, {
      requestId: 'stale',
      maxCents: 400,
    }).state;
    // Jump past the reservation's 60 s expiry; its cents should free up.
    const later = T0 + RESERVATION_TTL_MS + 1;
    const { state, decision } = reserve(booked, later, {
      requestId: 'fresh',
      maxCents: 400,
    });
    assert.equal(decision.allowed, true);
    assert.deepEqual(
      state.reservations.map((r) => r.requestId),
      ['fresh'],
    );
    assert.equal(state.reservedCents, 400);
  });

  it('resets spend and reservations at UTC midnight', () => {
    const spent = reconcile(
      reserve(initialState(500, T0), T0, { requestId: 'a', maxCents: 4 }).state,
      T0,
      { requestId: 'a', actualCents: 3 },
    );
    assert.equal(spent.spentCents, 3);

    const afterMidnight = Date.parse(spent.resetAtUtc) + 1;
    const { state } = reserve(spent, afterMidnight, {
      requestId: 'next-day',
      maxCents: 4,
    });
    assert.equal(state.spentCents, 0);
    assert.equal(state.reservations.length, 1);
    assert.ok(Date.parse(state.resetAtUtc) > afterMidnight);
  });
});

describe('reconcile', () => {
  it('releases the reservation and settles actual spend', () => {
    const booked = reserve(initialState(500, T0), T0, {
      requestId: 'a',
      maxCents: 4,
    }).state;
    const settled = reconcile(booked, T0, { requestId: 'a', actualCents: 2 });
    assert.equal(settled.reservations.length, 0);
    assert.equal(settled.reservedCents, 0);
    assert.equal(settled.spentCents, 2);
  });

  it('releases only ONE booking when two reservations share a requestId', () => {
    // The analyze contract permits duplicate requestIds across isolates; each
    // makes its own billed call, so one reconcile must not free the sibling.
    const first = reserve(initialState(500, T0), T0, {
      requestId: 'dup',
      maxCents: 4,
    }).state;
    const both = reserve(first, T0, { requestId: 'dup', maxCents: 4 }).state;
    assert.equal(both.reservedCents, 8);
    assert.equal(both.reservations.length, 2);

    const afterOne = reconcile(both, T0, { requestId: 'dup', actualCents: 3 });
    assert.equal(afterOne.reservations.length, 1); // sibling still booked
    assert.equal(afterOne.reservedCents, 4);
    assert.equal(afterOne.spentCents, 3);

    const afterTwo = reconcile(afterOne, T0, {
      requestId: 'dup',
      actualCents: 2,
    });
    assert.equal(afterTwo.reservations.length, 0);
    assert.equal(afterTwo.reservedCents, 0);
    assert.equal(afterTwo.spentCents, 5);
  });

  it('records spend even if the reservation already expired', () => {
    const booked = reserve(initialState(500, T0), T0, {
      requestId: 'a',
      maxCents: 4,
    }).state;
    const late = T0 + RESERVATION_TTL_MS + 1; // eviction already freed it
    const settled = reconcile(booked, late, {
      requestId: 'a',
      actualCents: 3,
    });
    assert.equal(settled.reservations.length, 0);
    assert.equal(settled.reservedCents, 0);
    assert.equal(settled.spentCents, 3);
  });

  it('clamps a negative actual spend to zero (e.g. cancel before any usage)', () => {
    const booked = reserve(initialState(500, T0), T0, {
      requestId: 'a',
      maxCents: 4,
    }).state;
    const settled = reconcile(booked, T0, { requestId: 'a', actualCents: -10 });
    assert.equal(settled.spentCents, 0);
    assert.equal(settled.reservedCents, 0);
  });
});

describe('helpers', () => {
  it('nextUtcMidnightIso returns the next UTC midnight', () => {
    assert.equal(nextUtcMidnightIso(T0), '2026-06-16T00:00:00.000Z');
  });

  it('resolveCeilingCents falls back on bad input to the approved 50-cent test budget', () => {
    assert.equal(CEILING_FALLBACK_CENTS, 50);
    assert.equal(resolveCeilingCents('500'), 500);
    assert.equal(resolveCeilingCents('50'), 50);
    assert.equal(resolveCeilingCents(undefined), 50);
    assert.equal(resolveCeilingCents(''), 50);
    assert.equal(resolveCeilingCents('0'), 50);
    assert.equal(resolveCeilingCents('fifty'), 50);
  });
});
