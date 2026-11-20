// T033: Worker entrypoint. itty-router mounts the middleware chain
// cors → auth → limits → analyze and converts any thrown error to the
// ErrorEnvelope shape (contracts/analyze.openapi.yaml). Exports `fetch` plus
// the Durable Object classes that wrangler.toml binds (T042).
//
// The `analyze` terminal handler is a foundation placeholder: the business
// logic is T043 (Phase 3/US1), out of this phase's scope. The cors/auth/limits
// middleware and the error/logging edges are the real, tested foundation.

import { Router, cors, type IRequest } from 'itty-router';
import type { Env } from './types.ts';
import { ApiError, errorResponse } from './errors.ts';
import { logRequest } from './middleware/logging.ts';
import { requireInstallToken } from './middleware/auth.ts';
import {
  enforceLimits,
  releaseReservation,
  type ReservationToken,
} from './middleware/limits.ts';

export { InstallRateLimiter } from './durable/install_rate_limiter.ts';
export { IpRateLimiter } from './durable/ip_rate_limiter.ts';
export { CostCeiling } from './durable/cost_ceiling.ts';

interface AppContext {
  requestId: string;
  installToken: string;
  clientIp: string;
  reservation?: ReservationToken;
}
type AppRequest = IRequest & { app: AppContext };
type Args = [Env, ExecutionContext];

const { preflight, corsify } = cors({
  origin: '*',
  allowMethods: ['POST', 'OPTIONS'],
  allowHeaders: ['content-type', 'x-install-token', 'x-client-version'],
});

function withContext(request: AppRequest): void {
  request.app = {
    // requestId stays '-' until T045 validates the body and sets it; logging
    // and the error envelope use whatever is present.
    requestId: '-',
    installToken: '',
    clientIp: request.headers.get('cf-connecting-ip') ?? '-',
  };
}

const router = Router<AppRequest, Args>({
  before: [preflight, withContext],
  finally: [corsify],
  catch: (err: unknown, request: AppRequest) =>
    errorResponse(err, request.app?.requestId ?? '-'),
});

router.post<AppRequest, Args>(
  '/v1/analyze',
  (request: AppRequest) => {
    request.app.installToken = requireInstallToken(request);
  },
  async (request: AppRequest, env: Env) => {
    request.app.reservation = await enforceLimits(
      env,
      request.app.installToken,
      request.app.clientIp,
      request.app.requestId,
    );
  },
  async (request: AppRequest, env: Env, ctx: ExecutionContext) => {
    const { reservation } = request.app;
    try {
      // T043 (Phase 3/US1) implements the real analyse here.
      throw new ApiError(
        'INTERNAL',
        'Analyze route not implemented yet (T043).',
      );
    } finally {
      // Every exit path settles the reservation, so a failed/incomplete
      // request cannot hold budget until its 60 s expiry. No upstream call was
      // made here, so nothing was spent → 0 cents. T043 keeps this try/finally
      // and passes the summed usage of both attempts instead of 0
      // (see releaseReservation's contract in middleware/limits.ts).
      if (reservation !== undefined) {
        ctx.waitUntil(releaseReservation(env, reservation, 0));
      }
    }
  },
);

router.all<AppRequest, Args>('*', () => {
  throw new ApiError('BAD_REQUEST', 'Unknown route.');
});

export default {
  async fetch(
    request: Request,
    env: Env,
    ctx: ExecutionContext,
  ): Promise<Response> {
    const startedAt = Date.now();
    const response = await router.fetch(request, env, ctx);
    const requestId = (request as Partial<AppRequest>).app?.requestId ?? '-';
    logRequest({
      requestId,
      durationMs: Date.now() - startedAt,
      status: response.status,
    });
    return response;
  },
};
