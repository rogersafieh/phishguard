// T041: composes the three limiters in order and returns a reservation token
// the route handler pairs with a later reconcile (T043). Any rejection becomes
// 429 RATE_LIMITED with the right retryAfterMs; the client is never told which
// limiter tripped (contracts/errors.md). Depends on T038–T040.
//
// This module imports the DO classes only as types (for stub typing), so it
// carries no runtime `cloudflare:workers` import and stays unit-testable with
// fake namespaces.

import type { Env } from '../types.ts';
import { ApiError } from '../errors.ts';
import type { LimitDecision } from '../durable/sliding_window.ts';
import { MAX_COST_CENTS } from '../providers/budget.ts';

/// Worst-case cost of one analyse (Haiku primary + Sonnet retry on refusal),
/// rounded up to the next cent. DERIVED in providers/budget.ts from the text
/// cap, `max_tokens` and the published rates — never hand-tuned here, because
/// under-reserving lets settled spend exceed the configured daily ceiling.
export { MAX_COST_CENTS };

/// Opaque handle returned on success; T043 reconciles against it after the
/// upstream call completes, fails, or is cancelled.
export interface ReservationToken {
  requestId: string;
  reservedCents: number;
}

/// Settles a reservation: moves `actualCents` into settled spend and releases
/// the booking. MUST be called exactly once for every token `enforceLimits`
/// returned, on EVERY exit path.
///
/// Contract for T043 (the analyze route):
///  1. wrap the upstream call in `try/finally`;
///  2. in the `finally`, call this from `ctx.waitUntil(...)` so it still runs
///     after the response is sent — including on client disconnect/cancel;
///  3. pass the SUM of both attempts' usage (Haiku + any Sonnet retry) as
///     `actualCents`, or 0 when no upstream call billed anything (rejected
///     early, cancelled before first byte, schema failure before the call);
///  4. never skip it on the error path — a reservation that is never settled
///     holds budget until its 60 s expiry is evicted by a later reserve
///     (research §11.2), which throttles other users in the meantime.
export async function releaseReservation(
  env: Env,
  token: ReservationToken,
  actualCents: number,
): Promise<void> {
  await env.COST_CEILING
    .get(env.COST_CEILING.idFromName('global'))
    .reconcile({ requestId: token.requestId, actualCents });
}

function rejectIfLimited(decision: LimitDecision): void {
  if (!decision.allowed) {
    throw new ApiError('RATE_LIMITED', 'Rate limit exceeded.', decision.retryAfterMs);
  }
}

/// Runs InstallRateLimiter.check() → IpRateLimiter.check() → CostCeiling
/// .reserve() in order, short-circuiting on the first rejection.
export async function enforceLimits(
  env: Env,
  installToken: string,
  clientIp: string,
  requestId: string,
): Promise<ReservationToken> {
  const install = await env.INSTALL_LIMITER
    .get(env.INSTALL_LIMITER.idFromName(installToken))
    .check();
  rejectIfLimited(install);

  const ip = await env.IP_LIMITER
    .get(env.IP_LIMITER.idFromName(clientIp))
    .check();
  rejectIfLimited(ip);

  const cost = await env.COST_CEILING
    .get(env.COST_CEILING.idFromName('global'))
    .reserve({ requestId, maxCents: MAX_COST_CENTS });
  rejectIfLimited(cost);

  return { requestId, reservedCents: MAX_COST_CENTS };
}
