// Per-request context threaded through the middleware chain. Each stage fills
// in its own field; nothing here holds the submitted text beyond the validated
// body, which lives only for the duration of the request (never persisted).

import type { ReservationToken } from './middleware/limits.ts';
import type { AnalyzeRequestBody } from './schemas/analyze_request.ts';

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
  /// Set by the limits stage; must be settled exactly once.
  reservation?: ReservationToken;
}
