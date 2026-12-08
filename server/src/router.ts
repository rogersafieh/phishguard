// T033 (rewired for T043): the HTTP surface. itty-router mounts the chain
//   cors → auth → validate → config → limits → analyze
// and converts any thrown error to the ErrorEnvelope shape.
//
// Validation sits BEFORE the limiters (per T043's ordering) so a malformed
// request is rejected with 400 without consuming rate-limit quota or booking
// cost budget, and so the real `requestId` is known to the log line and the
// error envelope for every post-validation outcome.
//
// This module deliberately does NOT import the Durable Object classes, so it
// carries no `cloudflare:workers` import and can be driven directly by tests
// with a fake env and a mock provider. index.ts is the Workers entry that wires
// the real provider and re-exports the DO classes.

import { Router, cors, type IRequest } from 'itty-router';
import type { Env } from './types.ts';
import type { RequestContext } from './context.ts';
import { ApiError, errorResponse } from './errors.ts';
import { logRequest, type LogSink } from './middleware/logging.ts';
import { requireInstallToken } from './middleware/auth.ts';
import {
  requireProviderConfigured,
  requireServiceEnabled,
} from './middleware/config.ts';
import { enforceLimits, enforceUrlCheckLimits } from './middleware/limits.ts';
import { parseAnalyzeRequest } from './schemas/analyze_request.ts';
import { parseCheckUrlRequest } from './schemas/check_url_request.ts';
import { handleAnalyze } from './routes/analyze.ts';
import { handleCheckUrl } from './routes/check_url.ts';
import type { AnalyzeProvider } from './providers/types.ts';

export type AppRequest = IRequest & { app: RequestContext };
type Args = [Env, ExecutionContext];

export interface WorkerDeps {
  /// Builds the AI provider for a request. Injected so tests use a mock and
  /// never construct the Anthropic client or need an API key.
  createProvider: (env: Env) => AnalyzeProvider;
  /// Optional log sink; defaults to the privacy-safe console line.
  logSink?: LogSink;
}

export interface WorkerApp {
  fetch(
    request: Request,
    env: Env,
    ctx: ExecutionContext,
  ): Promise<Response>;
}

function withContext(request: AppRequest): void {
  request.app = {
    requestId: '-', // replaced by the validated body's UUIDv4.
    installToken: '',
    clientIp: request.headers.get('cf-connecting-ip') ?? '-',
  };
}

export function createWorker(deps: WorkerDeps): WorkerApp {
  const { preflight, corsify } = cors({
    origin: '*',
    allowMethods: ['POST', 'OPTIONS'],
    allowHeaders: ['content-type', 'x-install-token', 'x-client-version'],
  });

  const router = Router<AppRequest, Args>({
    before: [preflight, withContext],
    finally: [corsify],
    catch: (error: unknown, request: AppRequest) =>
      errorResponse(error, request.app?.requestId ?? '-'),
  });

  router.post<AppRequest, Args>(
    '/v1/analyze',
    // 1. auth: install-token presence/shape only.
    (request: AppRequest) => {
      request.app.installToken = requireInstallToken(request);
    },
    // 2. validate (T045): 400 before any quota or budget is consumed.
    async (request: AppRequest) => {
      const body = await parseAnalyzeRequest(request);
      request.app.body = body;
      request.app.requestId = body.requestId;
    },
    // 3. configuration precondition: a deployment with no Anthropic key can
    //    never succeed, so reject before any quota or budget is spent. Placed
    //    after validation so the error envelope and log line still carry the
    //    real requestId, and before the limiters so a misconfigured service
    //    does not burn a user's rate-limit allowance or leak a cost booking.
    // 3b. the kill switch (Feature 010): same placement and reasoning: an
    //     operator who switched the AI check off spends nothing more on it.
    (_request: AppRequest, env: Env) => {
      requireServiceEnabled(env);
      requireProviderConfigured(env);
    },
    // 4. limits (T041): install → IP → cost reservation.
    async (request: AppRequest, env: Env) => {
      request.app.reservation = await enforceLimits(
        env,
        request.app.installToken,
        request.app.clientIp,
        request.app.requestId,
      );
    },
    // 5. analyze (T043).
    async (request: AppRequest, env: Env, exec: ExecutionContext) =>
      handleAnalyze(request.app, request, env, exec, deps.createProvider(env)),
  );

  // FR-24: the AI-free structural link check. The chain is deliberately
  // SHORTER than /v1/analyze's, and the two missing stages are the point:
  //
  //   - NO `requireProviderConfigured`. This route must serve a deployment
  //     that has no ANTHROPIC_API_KEY at all — that is the whole reason it
  //     exists. Adding that stage here would reintroduce the single point of
  //     failure FR-24 was created to remove.
  //   - NO AI cost reservation. `enforceUrlCheckLimits` charges the two
  //     `urlcheck:`-prefixed sliding windows and nothing else, so a link check
  //     can neither spend the AI budget nor drain a user's analysis allowance
  //     (NFR-15 as amended). Those two windows are what bound its real
  //     infrastructure cost.
  //
  // Validation stays BEFORE the limiters, as on /v1/analyze, so a malformed
  // request is rejected without consuming quota and the real requestId reaches
  // the log line and the error envelope.
  router.post<AppRequest, Args>(
    '/v1/check-url',
    (request: AppRequest) => {
      request.app.installToken = requireInstallToken(request);
    },
    async (request: AppRequest) => {
      const body = await parseCheckUrlRequest(request);
      request.app.checkUrlBody = body;
      request.app.requestId = body.requestId;
    },
    async (request: AppRequest, env: Env) => {
      await enforceUrlCheckLimits(
        env,
        request.app.installToken,
        request.app.clientIp,
      );
    },
    (request: AppRequest) => handleCheckUrl(request.app),
  );

  router.all<AppRequest, Args>('*', () => {
    throw new ApiError('BAD_REQUEST', 'Unknown route.');
  });

  return {
    async fetch(
      request: Request,
      env: Env,
      ctx: ExecutionContext,
    ): Promise<Response> {
      const startedAt = Date.now();
      const response = await router.fetch(request, env, ctx);
      const requestId = (request as Partial<AppRequest>).app?.requestId ?? '-';
      logRequest(
        {
          requestId,
          durationMs: Date.now() - startedAt,
          status: response.status,
        },
        deps.logSink,
      );
      return response;
    },
  };
}
