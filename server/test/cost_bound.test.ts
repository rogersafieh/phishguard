// Cost-safety regression tests.
//
// THE DEFECT THESE LOCK DOWN
// --------------------------
// `MAX_COST_CENTS` was a hand-written 4, derived on paper from
// INPUT_TOKEN_CEILING (8000) and max_tokens (2048). But what the route
// enforces is `estimateInputTokens() <= 8000`, and that estimator counts one
// token per non-ASCII CODE POINT. Claude tokenises byte-level BPE, so a
// 3-byte character can cost up to 3 tokens. A 5000-character body of 3-byte
// characters estimates at 5600 tokens (inside the cap) while really billing up
// to ~15000 — about 5.3c against a 4c reservation. Settled spend could
// therefore pass the configured daily ceiling.
//
// The reservation is now DERIVED from the live limits, and the assertions
// below fail if anyone raises the text cap, raises max_tokens, adds a third
// model attempt, or a model's price goes up without the reservation following.
//
// These are Node unit tests over pure functions. They say nothing about
// Durable Object concurrency — that remains T116.

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  ATTEMPT_MODELS,
  MAX_COST_CENTS,
  MAX_OUTPUT_TOKENS,
  MAX_REQUEST_INPUT_TOKENS,
  MAX_UTF8_BYTES_PER_UNIT,
  PROMPT_OVERHEAD_TOKEN_BOUND,
  utf8Length,
  worstCaseCents,
  worstCaseInputTokens,
} from '../src/providers/budget.ts';
import {
  estimateInputTokens,
  INPUT_TOKEN_CEILING,
  PROMPT_SCAFFOLD_BYTES,
} from '../src/providers/claude.ts';
import { usageToCents } from '../src/providers/pricing.ts';
import type { UsageRecord } from '../src/providers/types.ts';
import { MAX_TEXT_LENGTH } from '../src/schemas/analyze_request.ts';
import {
  CEILING_FALLBACK_CENTS,
  initialState,
  reconcile,
  reserve,
} from '../src/durable/cost_logic.ts';

/// The most a single request can really bill: every permitted attempt, each
/// with the maximum input the contract accepts and a full `max_tokens` of
/// output.
function worstCaseUsage(): UsageRecord[] {
  return ATTEMPT_MODELS.map((model) => ({
    model,
    inputTokens: MAX_REQUEST_INPUT_TOKENS,
    outputTokens: MAX_OUTPUT_TOKENS,
  }));
}

describe('MAX_COST_CENTS bounds the maximum billable cost', () => {
  it('is a whole number of cents', () => {
    assert.ok(Number.isInteger(MAX_COST_CENTS));
    assert.ok(MAX_COST_CENTS > 0);
  });

  it('covers the worst case over every permitted attempt', () => {
    assert.ok(MAX_COST_CENTS >= worstCaseCents(MAX_REQUEST_INPUT_TOKENS));
  });

  it('covers the actual reconciled cost of worst-case usage', () => {
    // The invariant that matters: what reconcile() adds to spentCents can
    // never exceed what reserve() withheld for it.
    assert.ok(usageToCents(worstCaseUsage()) <= MAX_COST_CENTS);
  });

  it('is not wastefully loose (within one cent of the worst case)', () => {
    assert.ok(MAX_COST_CENTS - worstCaseCents(MAX_REQUEST_INPUT_TOKENS) < 1);
  });

  it('would NOT have been satisfied by the previous flat 4c reservation', () => {
    // Documents the fixed defect: keep this failing-if-reverted.
    assert.ok(usageToCents(worstCaseUsage()) > 4);
  });

  it('still covers usage attributed to an unrecognised model id', () => {
    const rogue: UsageRecord[] = [
      {
        model: 'some-unreleased-model',
        inputTokens: MAX_REQUEST_INPUT_TOKENS,
        outputTokens: MAX_OUTPUT_TOKENS,
      },
    ];
    assert.ok(usageToCents(rogue) <= MAX_COST_CENTS);
  });
});

describe('the input-token bound cannot under-count', () => {
  it('bounds UTF-8 bytes, which bounds byte-level BPE tokens', () => {
    for (const sample of ['abc', 'שלום עולם', '日本語', '😀🤖', '']) {
      assert.ok(worstCaseInputTokens(sample) >= utf8Length(sample));
    }
  });

  it('allows 3 UTF-8 bytes per UTF-16 code unit', () => {
    // A BMP character is 1 code unit / 3 bytes; an astral character is
    // 2 units / 4 bytes, i.e. 2 bytes per unit. 3 bounds both.
    for (const sample of ['日', '😀', 'א', 'a']) {
      assert.ok(
        utf8Length(sample) <= sample.length * MAX_UTF8_BYTES_PER_UNIT,
      );
    }
  });

  it('covers the largest body the contract accepts', () => {
    const largest = '日'.repeat(MAX_TEXT_LENGTH);
    assert.equal(largest.length, MAX_TEXT_LENGTH);
    assert.ok(worstCaseInputTokens(largest) <= MAX_REQUEST_INPUT_TOKENS);
  });

  it('exceeds estimateInputTokens, which under-counts multi-byte scripts', () => {
    // The reason the T046 cap is NOT the basis of the cost bound: this body
    // passes the 8000-token cap while really billing roughly three times the
    // estimate.
    const largest = '日'.repeat(MAX_TEXT_LENGTH);
    assert.ok(estimateInputTokens(largest) < INPUT_TOKEN_CEILING);
    assert.ok(worstCaseInputTokens(largest) > estimateInputTokens(largest));
  });

  it('keeps the live prompt scaffolding inside its declared bound', () => {
    // Fails if the system prompt or tool schema grows past the allowance the
    // cost bound assumes, instead of silently invalidating it.
    assert.ok(PROMPT_SCAFFOLD_BYTES <= PROMPT_OVERHEAD_TOKEN_BOUND);
  });
});

describe('the global ceiling holds under worst-case settlement', () => {
  it('never settles more spend than the configured ceiling', () => {
    const now = Date.UTC(2026, 10, 20, 12, 0, 0);
    let state = initialState(CEILING_FALLBACK_CENTS, now);

    // Reserve until the ceiling refuses one more request.
    const accepted: string[] = [];
    for (let i = 0; i < 1000; i += 1) {
      const requestId = `req-${i}`;
      const next = reserve(state, now, { requestId, maxCents: MAX_COST_CENTS });
      if (!next.decision.allowed) {
        break;
      }
      state = next.state;
      accepted.push(requestId);
    }
    assert.ok(accepted.length > 0);
    assert.ok(
      state.reservedCents + MAX_COST_CENTS > state.ceilingCents,
      'should have reserved up to the ceiling',
    );

    // Every one of them then bills the worst case it possibly could.
    const actualCents = usageToCents(worstCaseUsage());
    for (const requestId of accepted) {
      state = reconcile(state, now, { requestId, actualCents });
    }

    assert.equal(state.reservations.length, 0);
    assert.equal(state.reservedCents, 0);
    assert.ok(
      state.spentCents <= state.ceilingCents,
      `settled ${state.spentCents}c against a ${state.ceilingCents}c ceiling`,
    );
  });
});
