// Shared, runtime-agnostic sliding-window logic used by both rate-limiter
// Durable Objects. Kept pure (no storage, no `cloudflare:workers` import) so it
// can be unit-tested directly; the DO classes are thin persistence wrappers.

/// Outcome of a limiter check. `retryAfterMs` is present only on rejection.
export interface LimitDecision {
  allowed: boolean;
  retryAfterMs?: number;
}

/// Parses a positive integer from an env string, falling back when it is unset,
/// non-numeric, or non-positive. Used for env-injected limits/ceilings whose
/// production values arrive via owner tasks (T012/T013) at publish time.
export function parsePositiveInt(
  raw: string | undefined,
  fallback: number,
): number {
  const parsed = Number.parseInt(raw ?? '', 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

/// Evaluates a sliding window against `stored` timestamps (Unix ms).
///
/// Returns the decision and the timestamp list to persist. `next` already drops
/// timestamps older than `windowMs`, and appends `now` only when allowed — so a
/// rejected request never extends the window (research §11.1).
export function evaluateSlidingWindow(
  stored: readonly number[],
  now: number,
  windowMs: number,
  limit: number,
): { decision: LimitDecision; next: number[] } {
  const live = stored.filter((ts) => now - ts < windowMs);
  if (live.length >= limit) {
    const oldest = live[0] ?? now;
    const retryAfterMs = Math.max(0, windowMs - (now - oldest));
    return { decision: { allowed: false, retryAfterMs }, next: live };
  }
  return { decision: { allowed: true }, next: [...live, now] };
}
