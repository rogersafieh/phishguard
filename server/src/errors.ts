// Structured errors mapped to the ErrorEnvelope contract (contracts/errors.md,
// analyze.openapi.yaml#/components/schemas/ErrorEnvelope). Every failure leaves
// the Worker as this exact shape; nothing from the request/response body is
// ever placed in it.

import type { ErrorCode } from './types.ts';

const STATUS_BY_CODE: Record<ErrorCode, number> = {
  BAD_REQUEST: 400,
  UNAUTHORIZED: 401,
  RATE_LIMITED: 429,
  UPSTREAM_TIMEOUT: 502,
  UPSTREAM_ERROR: 502,
  SCHEMA_INVALID: 502,
  CANCELLED: 499,
  // 503: the deployment is missing a secret it needs, so the service is not
  // ready to serve. Distinct from 500 (a bug) and from 502 (upstream failed) —
  // retrying cannot help until an operator fixes the configuration.
  NOT_CONFIGURED: 503,
  INTERNAL: 500,
};

/// An error carrying a contract error code, its HTTP status, and (for
/// RATE_LIMITED only) a retry hint. Thrown by middleware/handlers and converted
/// to an ErrorEnvelope at the edge.
export class ApiError extends Error {
  readonly code: ErrorCode;
  readonly status: number;
  readonly retryAfterMs: number | undefined;

  constructor(code: ErrorCode, message: string, retryAfterMs?: number) {
    super(message);
    this.name = 'ApiError';
    this.code = code;
    this.status = STATUS_BY_CODE[code];
    this.retryAfterMs = retryAfterMs;
  }
}

export interface ErrorEnvelope {
  error: {
    code: ErrorCode;
    message: string;
    requestId: string;
    retryAfterMs?: number;
  };
}

/// Builds the envelope body + status for any thrown value. Non-ApiError values
/// are masked as INTERNAL so implementation details never leak to the client.
export function toEnvelope(
  err: unknown,
  requestId: string,
): { status: number; body: ErrorEnvelope } {
  const apiErr =
    err instanceof ApiError
      ? err
      : new ApiError('INTERNAL', 'Unexpected server error.');

  const body: ErrorEnvelope = {
    error: { code: apiErr.code, message: apiErr.message, requestId },
  };
  if (apiErr.code === 'RATE_LIMITED' && apiErr.retryAfterMs !== undefined) {
    body.error.retryAfterMs = apiErr.retryAfterMs;
  }
  return { status: apiErr.status, body };
}

/// Serialises a thrown value to a JSON `Response` in the ErrorEnvelope shape.
export function errorResponse(err: unknown, requestId: string): Response {
  const { status, body } = toEnvelope(err, requestId);
  const headers: Record<string, string> = {
    'content-type': 'application/json',
  };
  if (body.error.retryAfterMs !== undefined) {
    headers['retry-after'] = String(Math.ceil(body.error.retryAfterMs / 1000));
  }
  return new Response(JSON.stringify(body), { status, headers });
}
