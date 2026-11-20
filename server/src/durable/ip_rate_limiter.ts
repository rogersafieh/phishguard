// T039: per-IP backup rate limiter Durable Object. Addressed by
// env.IP_LIMITER.idFromName(clientIp) — one instance per client IP. Catches
// bulk install-token rotation from a single network location (research §11.3).
// Same atomic sliding-window shape as InstallRateLimiter (§11.1).

import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../types.ts';
import {
  evaluateSlidingWindow,
  type LimitDecision,
  parsePositiveInt,
} from './sliding_window.ts';

/// Window length: 1 hour.
export const IP_WINDOW_MS = 3_600_000;
/// Fallback used only if IP_LIMIT_PER_HOUR is unset or unparseable.
export const IP_LIMIT_FALLBACK = 60;

const STORAGE_KEY = 'ts';

export class IpRateLimiter extends DurableObject<Env> {
  /// Records this request against the per-IP window, returning whether it is
  /// allowed. Persists the updated timestamp list only when allowed.
  //
  // Local-dev placeholder: IP_LIMIT_PER_HOUR (e.g. 60) comes from `.dev.vars`
  // until the production value lands via owner task T013 and is injected at
  // `wrangler publish` time. We never bake a production limit into source.
  async check(): Promise<LimitDecision> {
    const now = Date.now();
    const limit = parsePositiveInt(
      this.env.IP_LIMIT_PER_HOUR,
      IP_LIMIT_FALLBACK,
    );
    const stored = (await this.ctx.storage.get<number[]>(STORAGE_KEY)) ?? [];
    const { decision, next } = evaluateSlidingWindow(
      stored,
      now,
      IP_WINDOW_MS,
      limit,
    );
    if (decision.allowed) {
      await this.ctx.storage.put(STORAGE_KEY, next);
    }
    return decision;
  }
}
