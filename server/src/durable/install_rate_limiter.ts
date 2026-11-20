// T038: per-install rate limiter Durable Object. Addressed by
// env.INSTALL_LIMITER.idFromName(installToken) — one instance per install
// token. The Workers runtime serialises invocations per instance, so the
// read-filter-write below is atomic with no cross-request race (research §11.1).

import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../types.ts';
import { evaluateSlidingWindow, type LimitDecision } from './sliding_window.ts';

/// Window length: 600 s (PRD NFR-15).
export const INSTALL_WINDOW_MS = 600_000;
/// Requests allowed per window.
export const INSTALL_LIMIT = 10;

const STORAGE_KEY = 'ts';

export class InstallRateLimiter extends DurableObject<Env> {
  /// Records this request against the per-install window, returning whether it
  /// is allowed. Persists the updated timestamp list only when allowed.
  async check(): Promise<LimitDecision> {
    const now = Date.now();
    const stored = (await this.ctx.storage.get<number[]>(STORAGE_KEY)) ?? [];
    const { decision, next } = evaluateSlidingWindow(
      stored,
      now,
      INSTALL_WINDOW_MS,
      INSTALL_LIMIT,
    );
    if (decision.allowed) {
      await this.ctx.storage.put(STORAGE_KEY, next);
    }
    return decision;
  }
}
