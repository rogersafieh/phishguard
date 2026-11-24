// Per-request context threaded through the middleware chain. Each stage fills
// in its own field; nothing here holds the submitted text beyond the validated
// body, which lives only for the duration of the request (never persisted).

import type { ReservationToken } from './middleware/limits.ts';
import type { AnalyzeRequestBody } from './schemas/analyze_request.ts';
import type { CheckUrlRequestBody } from './schemas/check_url_request.ts';

export interface RequestContext {
  /// '-' until the body is validated, then the client's UUIDv4. Used by the
  /// log line and the error envelope.
  requestId: string;
  /// Set by the auth stage (presence/shape only; not a credential).
  installToken: string;
  /// Cloudflare-provided client IP, or '-' when absent.
  clientIp: string;
  /// Set by the validation stage.
  body?: AnalyzeRequestBody;
  /// Set by the validation stage of `/v1/check-url` (FR-24). A separate field
  /// rather than a widened `body`, so a handler cannot accidentally receive
  /// the other route's shape and still typecheck.
  checkUrlBody?: CheckUrlRequestBody;
  /// Set by the limits stage; must be settled exactly once.
  ///
  /// NEVER set on the `/v1/check-url` path: that route books no cost budget
  /// because it makes no provider call (spec §3.3).
  reservation?: ReservationToken;
}
