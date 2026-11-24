// Shared, runtime-agnostic sliding-window logic used by both rate-limiter
// Durable Objects. Kept pure (no storage, no `cloudflare:workers` import) so it
// can be unit-tested directly; the DO classes are thin persistence wrappers.

/// Outcome of a limiter check. `retryAfterMs` is present only on rejection.
export interface LimitDecision {
  allowed: boolean;
  retryAfterMs?: number;
}

/// Per-call window overrides (T408).
///
/// Lets ONE Durable Object class serve several independent buckets: the caller
/// picks the bucket by instance name and its size by these values. Used by
/// FR-24's link check, which is metered separately from analysis because it
/// incurs no AI-provider cost — though it does consume hosting quota, which is
/// why its own bucket is still bounded (NFR-15 as amended).
///
/// Adding a new DO class would have been the alternative, and it would have
/// required a Wrangler migration — a deploy-time operation that the milestone
/// introducing this deliberately does not perform.
export interface WindowOverride {
  limit?: number;
  windowMs?: number;
}

// --- Default window sizes ----------------------------------------------------
//
// These live HERE, not in the Durable Object modules, because the DO modules
// carry a runtime `cloudflare:workers` import and therefore cannot be loaded
// by the Node test runner. A limit a Node test cannot read is a limit a Node
// test has to hardcode, which is how the real value and the asserted value
// drift apart. The DO modules re-export them, so they stay discoverable from
// the class that applies them.

/// Per-install window length: 600 s (PRD NFR-15).
export const INSTALL_WINDOW_MS = 600_000;
/// Per-install requests allowed per window (PRD NFR-15).
export const INSTALL_LIMIT = 10;

/// Per-IP window length: 1 hour.
export const IP_WINDOW_MS = 3_600_000;
/// Fallback used only if IP_LIMIT_PER_HOUR is unset or unparseable.
export const IP_LIMIT_FALLBACK = 60;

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
