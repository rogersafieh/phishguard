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
