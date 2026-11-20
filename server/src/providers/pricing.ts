// Token-usage → cost conversion for cost reconciliation (research §10 rates).
// Pure and runtime-agnostic so it is directly unit-testable.

import type { UsageRecord } from './types.ts';

export interface ModelRate {
  /// USD per million input tokens.
  inputPerMTok: number;
  /// USD per million output tokens.
  outputPerMTok: number;
}

/// Published rates for the models this proxy may call (research §10). Both
/// are in the ≤ 100K-token price band, which our ≤ 5000-char inputs always are.
export const MODEL_RATES: Record<string, ModelRate> = {
  'claude-haiku-5-5': { inputPerMTok: 0.1, outputPerMTok: 0.5 },
  'claude-sonnet-5-5': { inputPerMTok: 2.0, outputPerMTok: 10.0 },
};

/// Rate applied to an unrecognised model id: the most expensive known rate, so
/// an unexpected model over-bills rather than under-bills and the ceiling still
/// fails safe.
export const UNKNOWN_MODEL_RATE: ModelRate = {
  inputPerMTok: 2.0,
  outputPerMTok: 10.0,
};

export function rateFor(model: string): ModelRate {
  return MODEL_RATES[model] ?? UNKNOWN_MODEL_RATE;
}

/// Converts the usage of EVERY attempt (Haiku primary plus any Sonnet retry)
/// into cents.
///
/// Returns FRACTIONAL cents on purpose. `CostState.spentCents` is a plain
/// number, and a typical analyse costs well under one cent — rounding each
/// request up to a whole cent would over-count real spend by ~30x and trip the
/// daily ceiling long before the money was actually spent. Reservations stay
/// whole-cent worst-case (`MAX_COST_CENTS`), so in-flight exposure is still
/// bounded conservatively; only the settled figure is exact.
export function usageToCents(records: readonly UsageRecord[]): number {
  let usd = 0;
  for (const record of records) {
    const rate = rateFor(record.model);
    usd += (record.inputTokens / 1_000_000) * rate.inputPerMTok;
    usd += (record.outputTokens / 1_000_000) * rate.outputPerMTok;
  }
  return usd * 100;
}
