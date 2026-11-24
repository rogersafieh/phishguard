// T038: per-install rate limiter Durable Object. Addressed by
// env.INSTALL_LIMITER.idFromName(installToken) — one instance per install
// token. The Workers runtime serialises invocations per instance, so the
// read-filter-write below is atomic with no cross-request race (research §11.1).

import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../types.ts';
import {
  INSTALL_LIMIT,
  INSTALL_WINDOW_MS,
  evaluateSlidingWindow,
  type LimitDecision,
  type WindowOverride,
} from './sliding_window.ts';

// Re-exported so the window this class applies stays discoverable from the
// class itself. They are DEFINED in sliding_window.ts because that module is
// free of `cloudflare:workers` and so can be read by the Node test runner.
export { INSTALL_LIMIT, INSTALL_WINDOW_MS };
export type { WindowOverride };

const STORAGE_KEY = 'ts';

export class InstallRateLimiter extends DurableObject<Env> {
  /// Records this request against the per-install window, returning whether it
  /// is allowed. Persists the updated timestamp list only when allowed.
  ///
  /// With no argument this is exactly the NFR-15 analysis limiter, so every
  /// existing caller is unaffected.
  async check(override: WindowOverride = {}): Promise<LimitDecision> {
    const now = Date.now();
    const stored = (await this.ctx.storage.get<number[]>(STORAGE_KEY)) ?? [];
    const { decision, next } = evaluateSlidingWindow(
      stored,
      now,
      override.windowMs ?? INSTALL_WINDOW_MS,
      override.limit ?? INSTALL_LIMIT,
    );
    if (decision.allowed) {
      await this.ctx.storage.put(STORAGE_KEY, next);
    }
    return decision;
  }
}
