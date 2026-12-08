// Feature 010 (T1042): the cost ceiling's two operations, reserve and
// reconcile, with spending alerts applied after them.
//
// Runtime-agnostic: storage, settings and alert delivery are injected, so the
// whole sequence is tested in Node (test/spend_alerts.test.ts). The CostCeiling
// Durable Object (cost_ceiling.ts) only supplies its storage and environment.
//
// The spending decisions are cost_logic.ts, unchanged: alerts read the state
// after a decision and never feed back into one. With SPEND_ALERT_PERCENTS
// unset (the default) no alert is produced and the stored state is exactly
// what it was before this feature.

import {
  type CostState,
  initialState,
  normalizeState,
  reconcile,
  reserve,
  resolveCeilingCents,
} from './cost_logic.ts';
import type { LimitDecision } from './sliding_window.ts';
import {
  ceilingAlert,
  parseAlertPercents,
  type SpendAlert,
  thresholdAlert,
} from './spend_alerts.ts';

/// Where the day's cost state is kept (the Durable Object's storage).
export interface CostStore {
  get(): Promise<CostState | undefined>;
  put(state: CostState): Promise<void>;
}

/// The environment values the cost ceiling reads.
export interface CostCeilingSettings {
  readonly DAILY_CEILING_CENTS?: string;
  readonly SPEND_ALERT_PERCENTS?: string;
}

export interface CostCeilingDeps {
  readonly store: CostStore;
  readonly settings: CostCeilingSettings;
  /// Hands an alert on for delivery without waiting for it. Called only
  /// after the state that marks the alert as sent is stored, so an alert is
  /// never sent twice; it can be lost if delivery fails.
  readonly sendAlert: (alert: SpendAlert) => void;
  readonly now?: () => number;
}

async function load(deps: CostCeilingDeps, now: number): Promise<CostState> {
  const stored = await deps.store.get();
  const ceilingCents = resolveCeilingCents(deps.settings.DAILY_CEILING_CENTS);
  const base = stored ?? initialState(ceilingCents, now);
  // Keep the ceiling in sync with the (possibly updated) env value.
  return normalizeState({ ...base, ceilingCents }, now);
}

/// Reserves the worst-case cost for one request; refuses when the ceiling
/// would be passed. A refusal may produce the day's `ceiling_reached` alert.
export async function reserveCost(
  deps: CostCeilingDeps,
  input: { requestId: string; maxCents: number },
): Promise<LimitDecision> {
  const now = (deps.now ?? Date.now)();
  const loaded = await load(deps, now);
  const { state, decision } = reserve(loaded, now, input);
  const { state: next, alert } = decision.allowed
    ? { state, alert: null }
    : ceilingAlert(state, parseAlertPercents(deps.settings.SPEND_ALERT_PERCENTS));
  await deps.store.put(next);
  if (alert !== null) deps.sendAlert(alert);
  return decision;
}

/// Settles actual spend and releases the reservation. Passing a threshold
/// may produce a `spend_threshold` alert.
export async function reconcileCost(
  deps: CostCeilingDeps,
  input: { requestId: string; actualCents: number },
): Promise<void> {
  const now = (deps.now ?? Date.now)();
  const loaded = await load(deps, now);
  const settled = reconcile(loaded, now, input);
  const { state, alert } = thresholdAlert(
    settled,
    parseAlertPercents(deps.settings.SPEND_ALERT_PERCENTS),
  );
  await deps.store.put(state);
  if (alert !== null) deps.sendAlert(alert);
}
