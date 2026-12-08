// Test doubles for the Worker environment. Not a test file (node --test only
// picks up *.test.ts), just shared scaffolding.
//
// The Durable Object namespaces are fakes: they record what the route asked for
// and return canned decisions. They do NOT emulate the Workers runtime, so no
// test built on them says anything about DO serialisation or durability (T116).

import {
  evaluateSlidingWindow,
  type LimitDecision,
} from '../../src/durable/sliding_window.ts';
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
    /// The kill switch's value (Feature 010); `'false'` by default.
    disabled?: string;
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
    DISABLED: overrides.disabled ?? 'false',
    ALERT_WEBHOOK_URL: '',
  } as unknown as Env;

  return { env, reconciled, reserved };
}

// --- FR-24: a fake that can tell the buckets apart ---------------------------

export type NamespaceLabel = 'install' | 'ip' | 'cost';

export interface CheckCall {
  namespace: NamespaceLabel;
  /// The instance name the route addressed, e.g. `urlcheck:<token>`.
  name: string;
  /// The window override the route passed, if any.
  override: { limit?: number; windowMs?: number } | undefined;
}

export interface BucketEnvHandle {
  env: Env;
  /// Every `check()` call, in order, with the instance name and override.
  checks: CheckCall[];
  /// Names addressed on each namespace, in order.
  names: Array<{ namespace: NamespaceLabel; name: string }>;
}

/// Builds a fake env whose limiter namespaces keep REAL per-instance state.
///
/// `fakeEnv` above returns one shared stub for every name, which is fine for
/// the analyze tests but cannot show that two buckets are independent — the
/// central claim of FR-24's rate limiting. This fake runs the production
/// sliding-window function per instance name, honouring the caller's
/// `limit`/`windowMs` override, so "the analyze bucket is exhausted but a link
/// check still passes" is a real assertion rather than a stubbed one.
///
/// `COST_CEILING` **throws on any access**. That is deliberate: the test for
/// "an AI-free check never books cost budget" should fail loudly if the route
/// so much as resolves the namespace, rather than silently recording a call
/// nobody asserts on.
export function bucketEnv(
  options: { apiKey?: string; now?: () => number } = {},
): BucketEnvHandle {
  const checks: CheckCall[] = [];
  const names: Array<{ namespace: NamespaceLabel; name: string }> = [];
  const windows = new Map<string, number[]>();
  const clock = options.now ?? (() => Date.now());

  const limiterNamespace = (
    label: NamespaceLabel,
    defaults: { limit: number; windowMs: number },
  ): unknown => ({
    idFromName: (name: string) => {
      names.push({ namespace: label, name });
      return { name };
    },
    get: (id: { name: string }) => ({
      check: async (
        override?: { limit?: number; windowMs?: number },
      ): Promise<LimitDecision> => {
        checks.push({ namespace: label, name: id.name, override });
        const key = `${label}:${id.name}`;
        const stored = windows.get(key) ?? [];
        const { decision, next } = evaluateSlidingWindow(
          stored,
          clock(),
          override?.windowMs ?? defaults.windowMs,
          override?.limit ?? defaults.limit,
        );
        if (decision.allowed) {
          windows.set(key, next);
        }
        return decision;
      },
    }),
  });

  const forbidden = (): never => {
    throw new Error(
      'COST_CEILING was accessed. An AI-free link check must never reserve, ' +
        'reconcile or even resolve the cost-ceiling Durable Object.',
    );
  };

  const env = {
    INSTALL_LIMITER: limiterNamespace('install', {
      limit: 10,
      windowMs: 600_000,
    }),
    IP_LIMITER: limiterNamespace('ip', { limit: 60, windowMs: 3_600_000 }),
    COST_CEILING: {
      get idFromName(): never {
        return forbidden();
      },
      get get(): never {
        return forbidden();
      },
    },
    // Empty by default: FR-24 must work with NO provider key at all.
    ANTHROPIC_API_KEY: options.apiKey ?? '',
    DAILY_CEILING_CENTS: '500',
    IP_LIMIT_PER_HOUR: '60',
    DISABLED: overrides.disabled ?? 'false',
    ALERT_WEBHOOK_URL: '',
  } as unknown as Env;

  return { env, checks, names };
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
