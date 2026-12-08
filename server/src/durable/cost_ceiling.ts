// T040: global daily cost-ceiling Durable Object (singleton, addressed by
// idFromName("global")). Reserve-before-call / reconcile-after-call with
// stale-reservation eviction and a daily UTC-midnight reset (research §11.2).
// The per-instance serialisation of the runtime makes reserve/reconcile atomic.
//
// This class is a thin storage wrapper. The state transitions live in the
// pure, runtime-agnostic cost_logic.ts, and the operations with their
// spending alerts (Feature 010) in cost_ceiling_ops.ts; both are unit-tested
// without the Workers runtime.

import { DurableObject } from 'cloudflare:workers';
import type { Env } from '../types.ts';
import type { LimitDecision } from './sliding_window.ts';
import type { CostState } from './cost_logic.ts';
import {
  type CostCeilingDeps,
  reconcileCost,
  reserveCost,
} from './cost_ceiling_ops.ts';
import { deliverSpendAlert } from '../alerts/spend_alert_delivery.ts';

const STORAGE_KEY = 'state';

export class CostCeiling extends DurableObject<Env> {
  private deps(): CostCeilingDeps {
    return {
      store: {
        get: () => this.ctx.storage.get<CostState>(STORAGE_KEY),
        put: (state) => this.ctx.storage.put(STORAGE_KEY, state),
      },
      settings: this.env,
      // Off the request's path: a slow or failing webhook never delays a
      // check or its answer.
      sendAlert: (alert) =>
        this.ctx.waitUntil(deliverSpendAlert(alert, this.env.ALERT_WEBHOOK_URL)),
    };
  }

  /// Reserves the worst-case cost for one request. Returns a 429-shaped
  /// decision when the ceiling would be breached.
  async reserve(input: {
    requestId: string;
    maxCents: number;
  }): Promise<LimitDecision> {
    return reserveCost(this.deps(), input);
  }

  /// Settles actual spend and releases the reservation. Invoked by the caller
  /// from `ctx.waitUntil(...)` so it runs even after the response is sent.
  async reconcile(input: {
    requestId: string;
    actualCents: number;
  }): Promise<void> {
    return reconcileCost(this.deps(), input);
  }
}
