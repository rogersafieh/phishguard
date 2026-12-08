// Deployment-configuration precondition.
//
// Without an Anthropic API key the analyse path cannot possibly succeed, and
// before this check it failed deep inside the provider — surfacing to the
// client as a generic 502/500 that reads "something failed on the service
// side". That is misleading (nothing was wrong with the service logic, and no
// model was ever contacted) and it wasted real resources on the way: the
// request had already consumed per-install and per-IP rate-limit quota and
// booked a cost reservation that then had to expire.
//
// So the check runs BEFORE the limiters: a misconfigured deployment rejects
// immediately, spends no quota, books no budget, and says plainly what is
// wrong.
//
// PRIVACY: this inspects only whether a secret is non-empty. It never reads,
// logs or returns the key, any part of it, its length, or any request content.
// The response carries a fixed string.

import { ApiError } from '../errors.ts';
import type { Env } from '../types.ts';

/// Throws `NOT_CONFIGURED` when the deployment has no usable Anthropic key.
///
/// Treats whitespace-only as missing: a `.dev.vars` line like
/// `ANTHROPIC_API_KEY=` yields an empty string rather than `undefined`, and
/// both mean the same thing operationally.
export function requireProviderConfigured(env: Env): void {
  // `env.ANTHROPIC_API_KEY` is typed as string but is genuinely absent when
  // the var is declared nowhere, so the nullish guard is load-bearing.
  const key: string | undefined = env.ANTHROPIC_API_KEY;
  if (key === undefined || key.trim() === '') {
    throw new ApiError(
      'NOT_CONFIGURED',
      'The analysis service is not configured.',
    );
  }
}

/// Feature 010 (T1018): the emergency kill switch for the AI check.
///
/// `DISABLED = "true"` (exactly; case and surrounding space ignored) refuses
/// every analyse with NOT_CONFIGURED before any quota or budget is touched and
/// before any provider is built, so switching it on stops all AI spend at once
/// without a redeploy (`wrangler secret put DISABLED` or a dashboard variable).
/// The client already says the check was not performed and that the message
/// was not passed to the model, which is exactly true. The AI-free link check
/// (FR-24) is deliberately unaffected: it is the fallback while AI is off.
///
/// Any other value, including unset, leaves the service on: a typo must not be
/// able to switch it off silently, and an unset variable is the normal state.
export function requireServiceEnabled(env: Env): void {
  const value: string | undefined = env.DISABLED;
  if (value !== undefined && value.trim().toLowerCase() === 'true') {
    throw new ApiError(
      'NOT_CONFIGURED',
      'The analysis service is switched off.',
    );
  }
}
