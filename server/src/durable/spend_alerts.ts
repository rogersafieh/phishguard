// Feature 010 (T1042): privacy-preserving AI spending alerts.
//
// Pure decisions over the cost-ceiling state (cost_logic.ts), so they are
// unit-tested without the Workers runtime. The CostCeiling Durable Object
// applies them after each settle and each refused reservation, and hands any
// alert to the delivery (alerts/spend_alert_delivery.ts).
//
// What an alert can say: which UTC day, which threshold, how much was spent
// and the ceiling. Nothing else: no request id, install token, IP address,
// model output or message text exists in an alert, by construction.
//
// Off by default. SPEND_ALERT_PERCENTS unset or empty means no alert is ever
// produced. Alerts change nothing about spending itself: the hard daily
// ceiling (reserve) and the kill switch (DISABLED) decide exactly as before.

import type { CostState } from './cost_logic.ts';

/// The most thresholds honoured; extra ones are dropped (highest last).
export const MAX_ALERT_PERCENTS = 5;

/// One alert, as delivered. Every field is listed here and nothing else is
/// ever added (tested).
export interface SpendAlert {
  /// `spend_threshold`: settled spend passed `percent` of the ceiling.
  /// `ceiling_reached`: a check was refused because its worst-case cost,
  /// with the spend settled and in flight, would pass the ceiling.
  readonly kind: 'spend_threshold' | 'ceiling_reached';
  /// The UTC day the spend belongs to, YYYY-MM-DD.
  readonly day: string;
  /// The threshold passed; 100 for `ceiling_reached`.
  readonly percent: number;
  /// Settled spend that day, in cents, to two decimals.
  readonly spentCents: number;
  /// The daily ceiling, in cents.
  readonly ceilingCents: number;
}

/// The alert state kept with the day's spend. Optional on [CostState] so
/// state stored before this feature still loads; the daily reset
/// (`initialState`) drops it, so each day starts with no alert sent.
export interface SpendAlertState {
  alertedPercents?: number[];
  ceilingAlerted?: boolean;
}

/// Parses SPEND_ALERT_PERCENTS: whole numbers from 1 to 100, comma-separated,
/// for example "50,80". Anything else in the list is ignored; unset, empty or
/// nothing valid means alerts are off.
export function parseAlertPercents(raw: string | undefined): number[] {
  if (raw === undefined) return [];
  const values = new Set<number>();
  for (const part of raw.split(',')) {
    const token = part.trim();
    if (!/^\d{1,3}$/.test(token)) continue;
    const value = Number(token);
    if (value >= 1 && value <= 100) values.add(value);
  }
  return [...values].sort((a, b) => a - b).slice(0, MAX_ALERT_PERCENTS);
}

/// The UTC day a state's spend belongs to (the day before its reset).
export function spendDay(state: CostState): string {
  return new Date(Date.parse(state.resetAtUtc) - 1).toISOString().slice(0, 10);
}

/// Spend to two decimals of a cent: what an alert reports and what the
/// thresholds compare, so a sum of fractional cents that lands a hair under a
/// threshold through floating point still counts, and an alert never shows a
/// figure below its own threshold.
function reportedCents(state: CostState): number {
  return Math.round(state.spentCents * 100) / 100;
}

function alertOf(
  kind: SpendAlert['kind'],
  state: CostState,
  percent: number,
): SpendAlert {
  return {
    kind,
    day: spendDay(state),
    percent,
    spentCents: reportedCents(state),
    ceilingCents: state.ceilingCents,
  };
}

type AlertingState = CostState & SpendAlertState;

/// After a settle: the alert for the highest threshold newly passed today,
/// if any. Every threshold passed is marked, so each is announced at most
/// once a day, and one jump past several sends one alert.
export function thresholdAlert(
  state: AlertingState,
  percents: readonly number[],
): { state: AlertingState; alert: SpendAlert | null } {
  if (percents.length === 0 || state.ceilingCents <= 0) {
    return { state, alert: null };
  }
  const already = new Set(state.alertedPercents ?? []);
  const spent = reportedCents(state);
  const passed = percents.filter((p) => spent >= (state.ceilingCents * p) / 100);
  const fresh = passed.filter((p) => !already.has(p));
  if (fresh.length === 0) return { state, alert: null };
  const alertedPercents = [...new Set([...already, ...passed])].sort(
    (a, b) => a - b,
  );
  return {
    state: { ...state, alertedPercents },
    alert: alertOf('spend_threshold', state, Math.max(...fresh)),
  };
}

/// After a refused reservation: one `ceiling_reached` alert a day, when
/// alerts are on.
export function ceilingAlert(
  state: AlertingState,
  percents: readonly number[],
): { state: AlertingState; alert: SpendAlert | null } {
  if (percents.length === 0 || state.ceilingAlerted === true) {
    return { state, alert: null };
  }
  return {
    state: { ...state, ceilingAlerted: true },
    alert: alertOf('ceiling_reached', state, 100),
  };
}
