// Pure state transitions for the global cost ceiling (research §11.2). No
// storage, no `cloudflare:workers` import — so it is unit-testable directly.
// The CostCeiling Durable Object (cost_ceiling.ts) is a thin wrapper over these.

import { type LimitDecision, parsePositiveInt } from './sliding_window.ts';

/// One in-flight cost reservation.
export interface Reservation {
  requestId: string;
  reservedCents: number;
  expiresAt: number; // Unix ms; now + RESERVATION_TTL_MS at reserve time.
}

/// The authoritative daily spend state.
export interface CostState {
  ceilingCents: number;
  spentCents: number;
  reservedCents: number; // always == sum(reservations.reservedCents)
  reservations: Reservation[];
  resetAtUtc: string; // ISO 8601; next UTC midnight.
}

/// Hard expiry on each reservation: long enough for the 30 s end-to-end budget
/// plus retry, short enough that a leaked reservation self-heals (research §11.2).
export const RESERVATION_TTL_MS = 60_000;
/// Fallback ceiling if DAILY_CEILING_CENTS is unset/unparseable: 50 cents, the
/// owner's approved budget for the first AI tests (2026-12-08). It was $5.00;
/// a missing or mistyped setting now falls back to the smallest approved
/// budget rather than to a larger one.
export const CEILING_FALLBACK_CENTS = 50;

/// Resolves the ceiling from the environment.
//
// DAILY_CEILING_CENTS comes from `.dev.vars` (or `--var`) locally, and from the
// Worker's settings once deployed (owner task T012). We never bake a
// production ceiling into source.
export function resolveCeilingCents(raw: string | undefined): number {
  return parsePositiveInt(raw, CEILING_FALLBACK_CENTS);
}

/// Next UTC midnight after `now`, as an ISO string.
export function nextUtcMidnightIso(now: number): string {
  const d = new Date(now);
  return new Date(
    Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() + 1),
  ).toISOString();
}

/// Builds a fresh state for a new day / first use.
export function initialState(ceilingCents: number, now: number): CostState {
  return {
    ceilingCents,
    spentCents: 0,
    reservedCents: 0,
    reservations: [],
    resetAtUtc: nextUtcMidnightIso(now),
  };
}

/// Applies the daily reset (if due) and evicts expired reservations, then
/// recomputes `reservedCents` from the survivors. Idempotent.
export function normalizeState(state: CostState, now: number): CostState {
  if (now >= Date.parse(state.resetAtUtc)) {
    return initialState(state.ceilingCents, now);
  }
  const reservations = state.reservations.filter((r) => r.expiresAt > now);
  const reservedCents = reservations.reduce(
    (sum, r) => sum + r.reservedCents,
    0,
  );
  return { ...state, reservations, reservedCents };
}

/// Reserve-before-call. Rejects when the reservation would breach the ceiling.
export function reserve(
  state: CostState,
  now: number,
  input: { requestId: string; maxCents: number },
): { state: CostState; decision: LimitDecision } {
  const s = normalizeState(state, now);
  if (s.spentCents + s.reservedCents + input.maxCents > s.ceilingCents) {
    const retryAfterMs = Math.max(0, Date.parse(s.resetAtUtc) - now);
    return { state: s, decision: { allowed: false, retryAfterMs } };
  }
  const reservation: Reservation = {
    requestId: input.requestId,
    reservedCents: input.maxCents,
    expiresAt: now + RESERVATION_TTL_MS,
  };
  return {
    state: {
      ...s,
      reservations: [...s.reservations, reservation],
      reservedCents: s.reservedCents + input.maxCents,
    },
    decision: { allowed: true },
  };
}

/// Reconcile-after-call. Releases the request's reservation and settles the
/// actual spend. Safe when the reservation already expired (its amount was
/// released by eviction); the actual spend is still recorded.
///
/// Releases exactly ONE booking per call. The analyze contract permits two
/// concurrent requests to carry the same `requestId` across isolates (no
/// cross-isolate de-duplication), and each makes its own billed upstream call,
/// so each books and must settle its own reservation — removing every match
/// would free a sibling request's still-in-flight booking.
export function reconcile(
  state: CostState,
  now: number,
  input: { requestId: string; actualCents: number },
): CostState {
  const s = normalizeState(state, now);
  const idx = s.reservations.findIndex(
    (r) => r.requestId === input.requestId,
  );
  const reservations =
    idx === -1
      ? s.reservations
      : [...s.reservations.slice(0, idx), ...s.reservations.slice(idx + 1)];
  const reservedCents = reservations.reduce(
    (sum, r) => sum + r.reservedCents,
    0,
  );
  return {
    ...s,
    reservations,
    reservedCents,
    spentCents: s.spentCents + Math.max(0, input.actualCents),
  };
}
