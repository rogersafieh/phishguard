// Shared backend types: the Worker environment bindings and the error-code
// union. The Durable Object namespaces are typed with their RPC classes via
// `import type`, so this module pulls in no runtime `cloudflare:workers` import.

import type { InstallRateLimiter } from './durable/install_rate_limiter.ts';
import type { IpRateLimiter } from './durable/ip_rate_limiter.ts';
import type { CostCeiling } from './durable/cost_ceiling.ts';

/// The error codes the proxy may return (contracts/errors.md, analyze.openapi).
export type ErrorCode =
  | 'BAD_REQUEST'
  | 'UNAUTHORIZED'
  | 'RATE_LIMITED'
  | 'UPSTREAM_TIMEOUT'
  | 'UPSTREAM_ERROR'
  | 'SCHEMA_INVALID'
  | 'CANCELLED'
  | 'NOT_CONFIGURED'
  | 'INTERNAL';

/// Worker bindings + secrets. Secrets (e.g. ANTHROPIC_API_KEY) are injected at
/// runtime from `.dev.vars` locally and `wrangler secret put` in production —
/// never hardcoded, never in the client bundle (Constitution III, NFR-04).
export interface Env {
  INSTALL_LIMITER: DurableObjectNamespace<InstallRateLimiter>;
  IP_LIMITER: DurableObjectNamespace<IpRateLimiter>;
  COST_CEILING: DurableObjectNamespace<CostCeiling>;

  ANTHROPIC_API_KEY: string;
  // Whole cents; local-dev placeholder in .dev.vars, production via T012.
  DAILY_CEILING_CENTS: string;
  // Per-IP hourly limit; local-dev placeholder in .dev.vars, production via T013.
  IP_LIMIT_PER_HOUR: string;
  // "true" trips the emergency kill switch (every analyze returns an error).
  DISABLED: string;
  // Spending alerts (Feature 010), off unless set: whole percentages of the
  // daily ceiling, e.g. "50,80". See durable/spend_alerts.ts.
  SPEND_ALERT_PERCENTS?: string;
  // Optional https:// address a spending alert is POSTed to. A secret (set
  // with `wrangler secret put`), never logged.
  ALERT_WEBHOOK_URL: string;
}
