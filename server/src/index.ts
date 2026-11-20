// Workers entry point. Wires the real Anthropic provider into the router and
// re-exports the Durable Object classes that wrangler.toml binds (T042).
//
// The provider is built per request so the API key is never held in module
// state; constructing the SDK client performs no I/O.

import type { Env } from './types.ts';
import { createWorker } from './router.ts';
import { createClaudeProvider } from './providers/claude.ts';

export { InstallRateLimiter } from './durable/install_rate_limiter.ts';
export { IpRateLimiter } from './durable/ip_rate_limiter.ts';
export { CostCeiling } from './durable/cost_ceiling.ts';

const app = createWorker({
  createProvider: (env: Env) => createClaudeProvider(env.ANTHROPIC_API_KEY),
});

export default {
  fetch(
    request: Request,
    env: Env,
    ctx: ExecutionContext,
  ): Promise<Response> {
    return app.fetch(request, env, ctx);
  },
};
