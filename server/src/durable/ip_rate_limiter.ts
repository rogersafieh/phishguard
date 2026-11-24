// T039: per-IP backup rate limiter Durable Object. Addressed by
// env.IP_LIMITER.idFromName(clientIp) — one instance per client IP. Catches
// bulk install-token rotation from a single network location (research §11.3).
// Same atomic sliding-window shape as InstallRateLimiter (§11.1).

import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../types.ts';
import {
  IP_LIMIT_FALLBACK,
  IP_WINDOW_MS,
  evaluateSlidingWindow,
  type LimitDecision,
  type WindowOverride,
  parsePositiveInt,
} from './sliding_window.ts';

// Defined in sliding_window.ts (Node-loadable); re-exported here so the window
// this class applies is discoverable from the class.
export { IP_LIMIT_FALLBACK, IP_WINDOW_MS };

const STORAGE_KEY = 'ts';

export class IpRateLimiter extends DurableObject<Env> {
  /// Records this request against the per-IP window, returning whether it is
  /// allowed. Persists the updated timestamp list only when allowed.
  //
  // Local-dev placeholder: IP_LIMIT_PER_HOUR (e.g. 60) comes from `.dev.vars`
  // until the production value lands via owner task T013 and is injected at
  // `wrangler publish` time. We never bake a production limit into source.
  /// With no argument this is exactly the analyze-path IP limiter, so every
  /// existing caller is unaffected. `override.limit` takes precedence over the
  /// env value, because FR-24's bucket is sized by the code that owns it
  /// rather than by the analyze deployment variable (T409).
  async check(override: WindowOverride = {}): Promise<LimitDecision> {
    const now = Date.now();
    const limit =
      override.limit ??
      parsePositiveInt(this.env.IP_LIMIT_PER_HOUR, IP_LIMIT_FALLBACK);
    const stored = (await this.ctx.storage.get<number[]>(STORAGE_KEY)) ?? [];
    const { decision, next } = evaluateSlidingWindow(
      stored,
      now,
      override.windowMs ?? IP_WINDOW_MS,
      limit,
    );
    if (decision.allowed) {
      await this.ctx.storage.put(STORAGE_KEY, next);
    }
    return decision;
  }
}
