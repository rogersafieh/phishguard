// Cost-safety bounds for one analyse request.
//
// WHY THIS MODULE EXISTS
// ----------------------
// `CostCeiling` reserves budget BEFORE the upstream call and settles the real
// spend afterwards. That only keeps actual spend under the configured daily
// ceiling if the reservation is a genuine UPPER BOUND on what the request can
// bill. Everything needed to prove that bound lives here and is DERIVED from
// the live limits, so raising the text cap, `max_tokens`, or a model price
// moves the reservation with it instead of silently invalidating it
// (test/cost_bound.test.ts enforces the invariant).
//
// This module is deliberately free of any `@anthropic-ai/sdk` import so the
// limiter middleware can depend on it without pulling the SDK into that path.

import { MAX_TEXT_LENGTH } from '../schemas/analyze_request.ts';
import { rateFor } from './pricing.ts';

/// Primary model for an analysis (research §10).
export const PRIMARY_MODEL = 'claude-haiku-5-5';
/// The single permitted retry model, used only on a classifier refusal.
export const FALLBACK_MODEL = 'claude-sonnet-5-5';

/// Every model attempt one request may bill, in order. The provider makes at
/// most one call per entry, so the worst-case cost is the sum over this list.
/// Keep it in sync with `createClaudeProvider`; test/refusal_retry.test.ts
/// asserts the provider never calls anything outside it.
export const ATTEMPT_MODELS: readonly string[] = [
  PRIMARY_MODEL,
  FALLBACK_MODEL,
];

/// `max_tokens` sent on every attempt. This is a HARD cap on billable output:
/// the API stops generating at it, and adaptive thinking tokens count toward
/// it, so no attempt can bill more output than this.
export const MAX_OUTPUT_TOKENS = 2048;

/// Hard upper bound on the tokens the fixed scaffolding can contribute: our
/// system prompt, the tool definition with its full schema and the message
/// framing (PROMPT_SCAFFOLD_BYTES, about 2,400 bytes since Feature 010 gave
/// the tool its real schema), plus the instructions the API itself adds when
/// tools are present (TOOL_USE_SYSTEM_ALLOWANCE). Asserted against the live
/// strings in test/cost_bound.test.ts, so growing the prompt past it fails
/// the build rather than quietly breaking the cost bound. At 3,200 the
/// per-request reservation is still 6 cents (it would become 7 above 3,331).
export const PROMPT_OVERHEAD_TOKEN_BOUND = 3200;

/// Tokens allowed for the tool-use instructions the API adds to the system
/// prompt when tools are sent. Anthropic documents a few hundred tokens for
/// recent models; 600 leaves room. Checked by test/report_tool_schema.test.ts.
export const TOOL_USE_SYSTEM_ALLOWANCE = 600;

/// Maximum UTF-8 bytes one UTF-16 code unit can occupy.
///
/// `z.string().max()` counts UTF-16 code units. A BMP code point is 1 unit and
/// at most 3 UTF-8 bytes; an astral code point is 2 units and 4 bytes, i.e.
/// 2 bytes per unit. So 3 bounds both cases.
export const MAX_UTF8_BYTES_PER_UNIT = 3;

/// UTF-8 byte length of [text].
export function utf8Length(text: string): number {
  return new TextEncoder().encode(text).length;
}

/// Provable upper bound on the input tokens an attempt carrying [text] can
/// bill.
///
/// Claude tokenises byte-level BPE, whose vocabulary contains every single
/// byte, so a sequence of N UTF-8 bytes can never produce more than N tokens.
/// Counting bytes therefore cannot under-count, which is exactly what a cost
/// bound needs — unlike `estimateInputTokens` (claude.ts), which counts one
/// token per non-ASCII CODE POINT and does under-count multi-byte scripts.
export function worstCaseInputTokens(text: string): number {
  return utf8Length(text) + PROMPT_OVERHEAD_TOKEN_BOUND;
}

/// Same bound expressed from a text length in UTF-16 code units, for the
/// largest body the contract permits.
export function worstCaseInputTokensForLength(units: number): number {
  return units * MAX_UTF8_BYTES_PER_UNIT + PROMPT_OVERHEAD_TOKEN_BOUND;
}

/// Upper bound, in cents, on what one request carrying [inputTokens] of input
/// can bill across EVERY permitted attempt, each generating the full
/// `max_tokens` of output. `rateFor` resolves an unrecognised model id to the
/// most expensive known rate, so an unexpected model cannot escape this bound.
export function worstCaseCents(inputTokens: number): number {
  let usd = 0;
  for (const model of ATTEMPT_MODELS) {
    const rate = rateFor(model);
    usd += (inputTokens / 1_000_000) * rate.inputPerMTok;
    usd += (MAX_OUTPUT_TOKENS / 1_000_000) * rate.outputPerMTok;
  }
  return usd * 100;
}

/// Input-token bound for the largest body the contract accepts.
export const MAX_REQUEST_INPUT_TOKENS =
  worstCaseInputTokensForLength(MAX_TEXT_LENGTH);

/// What one analyse reserves against the global daily ceiling.
///
/// Derived, not chosen: the worst case over both attempts at the maximum
/// permitted input size and full output, rounded UP to whole cents. Flat
/// rather than per-request so the reserve path stays a single value; at the
/// $5.00/day fallback ceiling it still allows ~83 analyses in flight at once,
/// far above anything this MVP sees, and reconciliation returns the unspent
/// difference as soon as the request settles.
export const MAX_COST_CENTS = Math.ceil(
  worstCaseCents(MAX_REQUEST_INPUT_TOKENS),
);
