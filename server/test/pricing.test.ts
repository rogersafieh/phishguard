import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  MODEL_RATES,
  rateFor,
  UNKNOWN_MODEL_RATE,
  usageToCents,
} from '../src/providers/pricing.ts';

describe('rateFor', () => {
  it('knows the two configured models (research §10 rates)', () => {
    assert.deepEqual(MODEL_RATES['claude-haiku-5-5'], {
      inputPerMTok: 0.1,
      outputPerMTok: 0.5,
    });
    assert.deepEqual(MODEL_RATES['claude-sonnet-5-5'], {
      inputPerMTok: 2.0,
      outputPerMTok: 10.0,
    });
  });

  it('bills an unrecognised model at the most expensive rate (fails safe)', () => {
    assert.deepEqual(rateFor('some-future-model'), UNKNOWN_MODEL_RATE);
  });
});

describe('usageToCents', () => {
  it('is zero for no usage (e.g. cancelled before the first byte)', () => {
    assert.equal(usageToCents([]), 0);
  });

  it('converts a single Haiku attempt', () => {
    // 1M in = $0.10 = 10 cents; 1M out = $0.50 = 50 cents.
    assert.ok(
      Math.abs(
        usageToCents([
          {
            model: 'claude-haiku-5-5',
            inputTokens: 1_000_000,
            outputTokens: 1_000_000,
          },
        ]) - 60,
      ) < 1e-9,
    );
  });

  it('sums both attempts across different models', () => {
    const cents = usageToCents([
      { model: 'claude-haiku-5-5', inputTokens: 1000, outputTokens: 200 },
      { model: 'claude-sonnet-5-5', inputTokens: 1000, outputTokens: 200 },
    ]);
    const expected =
      (1000 / 1e6) * 0.1 * 100 +
      (200 / 1e6) * 0.5 * 100 +
      (1000 / 1e6) * 2.0 * 100 +
      (200 / 1e6) * 10.0 * 100;
    assert.ok(Math.abs(cents - expected) < 1e-9);
  });

  it('keeps sub-cent precision instead of rounding each call up', () => {
    // A typical analyse costs far less than a cent; rounding up per request
    // would over-count real spend ~30x and trip the ceiling far too early.
    const cents = usageToCents([
      { model: 'claude-haiku-5-5', inputTokens: 1200, outputTokens: 300 },
    ]);
    assert.ok(cents > 0);
    assert.ok(cents < 1);
  });
});
