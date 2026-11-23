// Test doubles for the Worker environment. Not a test file (node --test only
// picks up *.test.ts), just shared scaffolding.
//
// The Durable Object namespaces are fakes: they record what the route asked for
// and return canned decisions. They do NOT emulate the Workers runtime, so no
// test built on them says anything about DO serialisation or durability (T116).

import type { LimitDecision } from '../../src/durable/sliding_window.ts';
import type { Env } from '../../src/types.ts';

export interface ReconcileCall {
  requestId: string;
  actualCents: number;
}

export interface FakeEnvHandle {
  env: Env;
  /// Every CostCeiling.reconcile call the route made, in order.
  reconciled: ReconcileCall[];
  /// Every CostCeiling.reserve call the limits stage made, in order.
  reserved: Array<{ requestId: string; maxCents: number }>;
}

const ALLOW: LimitDecision = { allowed: true };

/// Builds a fake env. By default all three limiters allow the request.
export function fakeEnv(
  overrides: {
    install?: LimitDecision;
    ip?: LimitDecision;
    cost?: LimitDecision;
    /// Overrides the placeholder key; pass `''` for a misconfigured service.
    apiKey?: string;
  } = {},
): FakeEnvHandle {
  const reconciled: ReconcileCall[] = [];
  const reserved: Array<{ requestId: string; maxCents: number }> = [];

  const namespace = (decision: LimitDecision): unknown => {
    const stub = {
      check: async (): Promise<LimitDecision> => decision,
      reserve: async (input: {
        requestId: string;
        maxCents: number;
      }): Promise<LimitDecision> => {
        reserved.push(input);
        return decision;
      },
      reconcile: async (input: ReconcileCall): Promise<void> => {
        reconciled.push(input);
      },
    };
    return { idFromName: (_name: string) => ({}), get: (_id: unknown) => stub };
  };

  const env = {
    INSTALL_LIMITER: namespace(overrides.install ?? ALLOW),
    IP_LIMITER: namespace(overrides.ip ?? ALLOW),
    COST_CEILING: namespace(overrides.cost ?? ALLOW),
    // A placeholder, NOT a real key: route tests inject a mock provider, so
    // this is only here to satisfy the configuration precondition
    // (middleware/config.ts). `fakeEnv({ apiKey: '' })` exercises the
    // misconfigured path.
    ANTHROPIC_API_KEY: overrides.apiKey ?? 'test-placeholder-not-a-real-key',
    DAILY_CEILING_CENTS: '500',
    IP_LIMIT_PER_HOUR: '60',
    DISABLED: 'false',
    ALERT_WEBHOOK_URL: '',
  } as unknown as Env;

  return { env, reconciled, reserved };
}

/// A minimal ExecutionContext that runs `waitUntil` work eagerly and lets the
/// test await it (the real runtime defers it past the response).
export interface FakeExecutionContext extends ExecutionContext {
  settled: Promise<unknown>[];
}

export function fakeExecutionContext(): FakeExecutionContext {
  const settled: Promise<unknown>[] = [];
  return {
    settled,
    waitUntil(promise: Promise<unknown>): void {
      settled.push(promise);
    },
    passThroughOnException(): void {},
  } as unknown as FakeExecutionContext;
}

/// Awaits everything the handler scheduled with waitUntil.
export async function drainWaitUntil(ctx: FakeExecutionContext): Promise<void> {
  await Promise.all(ctx.settled);
}
