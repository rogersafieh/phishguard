// Unit tests for the PURE sliding-window decision function only. They do NOT
// exercise the Durable Object runtime: the no-bypass-under-concurrency property
// comes from per-instance serialisation / input gates in the Workers runtime
// and is only verifiable by a Workers-runtime integration test (see T116).

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  evaluateSlidingWindow,
  parsePositiveInt,
} from '../src/durable/sliding_window.ts';

// Covers the logic shared by InstallRateLimiter (600 000 ms / 10) and
// IpRateLimiter (3 600 000 ms / env limit). Uses explicit window/limit values.
const WINDOW = 600_000;
const LIMIT = 10;

describe('evaluateSlidingWindow', () => {
  it('allows and appends when under the limit', () => {
    const now = 1_000_000;
    const { decision, next } = evaluateSlidingWindow([], now, WINDOW, LIMIT);
    assert.equal(decision.allowed, true);
    assert.deepEqual(next, [now]);
  });

  it('drops timestamps older than the window before counting', () => {
    const now = 1_000_000;
    const old = now - WINDOW - 1; // expired
    const recent = now - 1000; // live
    const { decision, next } = evaluateSlidingWindow(
      [old, recent],
      now,
      WINDOW,
      LIMIT,
    );
    assert.equal(decision.allowed, true);
    assert.deepEqual(next, [recent, now]); // expired dropped, now appended
  });

  it('rejects at the limit with a retryAfterMs and does NOT append', () => {
    const now = 1_000_000;
    const oldest = now - 100_000;
    const stored = Array.from({ length: LIMIT }, (_, i) => oldest + i * 10);
    const { decision, next } = evaluateSlidingWindow(
      stored,
      now,
      WINDOW,
      LIMIT,
    );
    assert.equal(decision.allowed, false);
    assert.equal(decision.retryAfterMs, WINDOW - (now - oldest));
    assert.equal(next.length, LIMIT); // unchanged; rejected request not recorded
  });
});

describe('parsePositiveInt', () => {
  it('parses a positive integer', () => {
    assert.equal(parsePositiveInt('60', 99), 60);
  });

  it('falls back for unset, non-numeric, zero, or negative input', () => {
    assert.equal(parsePositiveInt(undefined, 99), 99);
    assert.equal(parsePositiveInt('', 99), 99);
    assert.equal(parsePositiveInt('abc', 99), 99);
    assert.equal(parsePositiveInt('0', 99), 99);
    assert.equal(parsePositiveInt('-5', 99), 99);
  });
});
