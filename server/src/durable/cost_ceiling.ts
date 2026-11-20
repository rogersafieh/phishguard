// T040: global daily cost-ceiling Durable Object (singleton, addressed by
// idFromName("global")). Reserve-before-call / reconcile-after-call with
// stale-reservation eviction and a daily UTC-midnight reset (research §11.2).
// The per-instance serialisation of the runtime makes reserve/reconcile atomic.
//
// This class is a thin storage wrapper; all state transitions live in the pure,
// runtime-agnostic cost_logic.ts (unit-tested without the Workers runtime).

import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../types.ts';
import type { LimitDecision } from './sliding_window.ts';
import {
  type CostState,
  initialState,
  normalizeState,
  reconcile,
  reserve,
  resolveCeilingCents,
} from './cost_logic.ts';

const STORAGE_KEY = 'state';

export class CostCeiling extends DurableObject<Env> {
  private async load(now: number): Promise<CostState> {
    const stored = await this.ctx.storage.get<CostState>(STORAGE_KEY);
    const ceilingCents = resolveCeilingCents(this.env.DAILY_CEILING_CENTS);
    const base = stored ?? initialState(ceilingCents, now);
    // Keep the ceiling in sync with the (possibly updated) env value.
    return normalizeState({ ...base, ceilingCents }, now);
  }

  /// Reserves the worst-case cost for one request. Returns a 429-shaped
  /// decision when the ceiling would be breached.
  async reserve(input: {
    requestId: string;
    maxCents: number;
  }): Promise<LimitDecision> {
    const now = Date.now();
    const loaded = await this.load(now);
    const { state, decision } = reserve(loaded, now, input);
    await this.ctx.storage.put(STORAGE_KEY, state);
    return decision;
  }

  /// Settles actual spend and releases the reservation. Invoked by the caller
  /// from `ctx.waitUntil(...)` so it runs even after the response is sent.
  async reconcile(input: {
    requestId: string;
    actualCents: number;
  }): Promise<void> {
    const now = Date.now();
    const loaded = await this.load(now);
    const state = reconcile(loaded, now, input);
    await this.ctx.storage.put(STORAGE_KEY, state);
  }
}
