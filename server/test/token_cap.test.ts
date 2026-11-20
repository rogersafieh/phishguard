// T046/T072: the input-token ceiling. BOTH limits are preserved and enforced
// independently:
//
//   - 5000 characters (T045) is checked at the route, before auth-adjacent
//     work, any rate-limit quota, any cost reservation and any upstream call
//     (asserted in analyze.test.ts);
//   - 8000 ESTIMATED input tokens (T046) is checked inside the provider,
//     before it sends anything upstream (asserted below).
//
// With today's values the character cap is the binding one for estimated
// tokens, so the token cap is second-line defence rather than the usual
// rejection path — it is therefore tested directly at the provider, not
// through the route. It is NOT the basis of the cost reservation: the
// estimator under-counts multi-byte scripts, so the reservation is derived
// from a UTF-8 byte bound instead (see cost_bound.test.ts).

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import {
  assertWithinInputCeiling,
  createClaudeProvider,
  estimateInputTokens,
  INPUT_TOKEN_CEILING,
  PROMPT_OVERHEAD_TOKENS,
  type SendMessage,
} from '../src/providers/claude.ts';
import { ApiError } from '../src/errors.ts';
import { MAX_TEXT_LENGTH } from '../src/schemas/analyze_request.ts';

describe('estimateInputTokens', () => {
  it('counts the fixed prompt overhead for empty text', () => {
    assert.equal(estimateInputTokens(''), PROMPT_OVERHEAD_TOKENS);
  });

  it('counts ASCII at 4 characters per token', () => {
    assert.equal(
      estimateInputTokens('a'.repeat(400)),
      100 + PROMPT_OVERHEAD_TOKENS,
    );
  });

  it('counts non-ASCII at one token each', () => {
    // Roughly right for Hebrew; an under-count for 3-byte scripts, which is
    // why the cost reservation uses a byte bound instead (cost_bound.test.ts).
    assert.equal(
      estimateInputTokens('א'.repeat(100)),
      100 + PROMPT_OVERHEAD_TOKENS,
    );
  });

  it('counts astral code points once, not twice', () => {
    // An emoji is 2 UTF-16 units but a single code point.
    assert.equal(estimateInputTokens('😀'), 1 + PROMPT_OVERHEAD_TOKENS);
  });
});

describe('assertWithinInputCeiling', () => {
  it('accepts input at the ceiling', () => {
    const wide = 'א'.repeat(INPUT_TOKEN_CEILING - PROMPT_OVERHEAD_TOKENS);
    assert.doesNotThrow(() => assertWithinInputCeiling(wide));
  });

  it('rejects input above the ceiling with 400 BAD_REQUEST', () => {
    const tooWide = 'א'.repeat(INPUT_TOKEN_CEILING - PROMPT_OVERHEAD_TOKENS + 1);
    assert.throws(
      () => assertWithinInputCeiling(tooWide),
      (error: unknown) =>
        error instanceof ApiError &&
        error.code === 'BAD_REQUEST' &&
        error.status === 400,
    );
  });

  it('is the looser of the two limits at the current settings', () => {
    // Documents which limit binds first rather than asserting the token cap
    // fires through the route — at 5000 characters it cannot, by arithmetic.
    // If MAX_TEXT_LENGTH is ever raised past ~7400 this flips and the token
    // cap starts rejecting route traffic; both limits stay enforced either way.
    const maxEstimate = estimateInputTokens('א'.repeat(MAX_TEXT_LENGTH));
    assert.ok(maxEstimate < INPUT_TOKEN_CEILING);
    assert.ok(
      estimateInputTokens('א'.repeat(INPUT_TOKEN_CEILING)) >
        INPUT_TOKEN_CEILING,
      'the cap must still reject input that reaches it',
    );
  });
});

describe('provider input guard', () => {
  it('rejects before making any upstream call', async () => {
    let called = false;
    const send: SendMessage = async () => {
      called = true;
      throw new Error('must not be reached');
    };
    const provider = createClaudeProvider('unused-key', send);

    await assert.rejects(
      provider.analyzeText({
        requestId: 'rid',
        text: 'א'.repeat(INPUT_TOKEN_CEILING),
        signal: new AbortController().signal,
        usageSink: () => {},
      }),
      (error: unknown) =>
        error instanceof ApiError && error.code === 'BAD_REQUEST',
    );
    assert.equal(called, false);
  });
});
