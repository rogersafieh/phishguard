// Feature 010 (T1011): LOCAL-ONLY Worker for testing the AI path end to end
// without an Anthropic account and without one billable request.
//
// It is the production Worker in every part but one: the same router
// (src/router.ts), the same middleware chain (auth, validation, configuration
// check, install and IP limiters, cost ceiling), the same Durable Objects, the
// same Claude provider (prompt, per-model settings, refusal retry, usage
// accounting) and the same response validation and stamping. The one
// difference: the Anthropic SDK client is pointed at a LOOPBACK stand-in
// (staging/ai-stub/anthropic_stub.mjs) instead of api.anthropic.com.
//
// Boundaries:
//  - The stand-in's address must be a loopback http(s) URL. Anything else is
//    refused before a client is built, so this entry can never reach
//    Anthropic, or anyone, even with a real key in its environment.
//  - It answers only requests addressed to loopback hosts. With `adb reverse`
//    the emulator and a USB-connected phone both reach it as 127.0.0.1.
//  - Its own config (staging/ai-stub/wrangler.toml): no routes, no
//    workers.dev subdomain, no account id. The key there is a placeholder.
//
// Run (from server/): see staging/ai-stub/README.md.

import Anthropic from '@anthropic-ai/sdk';
import { createWorker } from '../../src/router.ts';
import { createClaudeProvider } from '../../src/providers/claude.ts';
import { ApiError, errorResponse } from '../../src/errors.ts';
import type { Env } from '../../src/types.ts';
import { LOOPBACK_HOSTS, loopbackBaseUrl } from './loopback.ts';

export { InstallRateLimiter } from '../../src/durable/install_rate_limiter.ts';
export { IpRateLimiter } from '../../src/durable/ip_rate_limiter.ts';
export { CostCeiling } from '../../src/durable/cost_ceiling.ts';

export interface StubEnv extends Env {
  /// The loopback address of the Anthropic stand-in.
  ANTHROPIC_STUB_BASE_URL: string;
}

const app = createWorker({
  createProvider: (env: Env) => {
    const baseURL = loopbackBaseUrl((env as StubEnv).ANTHROPIC_STUB_BASE_URL);
    if (baseURL === null) {
      throw new ApiError('NOT_CONFIGURED', 'The local AI stand-in is not configured.');
    }
    // One SDK retry at most: the stand-in is local, and a slow retry loop
    // would only hide a failure the test should see.
    const client = new Anthropic({ apiKey: env.ANTHROPIC_API_KEY, baseURL, maxRetries: 1 });
    return createClaudeProvider(env.ANTHROPIC_API_KEY, (params, options) =>
      client.messages.create(params, options),
    );
  },
});

export default {
  fetch(request: Request, env: StubEnv, ctx: ExecutionContext): Promise<Response> {
    if (!LOOPBACK_HOSTS.has(new URL(request.url).hostname)) {
      return Promise.resolve(new Response(null, { status: 404 }));
    }
    // Refused here, before any limiter or cost booking, when the stand-in's
    // address is missing or not loopback.
    if (loopbackBaseUrl(env.ANTHROPIC_STUB_BASE_URL) === null) {
      return Promise.resolve(
        errorResponse(new ApiError('NOT_CONFIGURED', 'The local AI stand-in is not configured.'), '-'),
      );
    }
    return app.fetch(request, env, ctx);
  },
};
