/// Application-facing error types.
///
/// Each variant maps 1:1 to an error `code` the proxy can return (see
/// `specs/001-text-paste-analysis/contracts/errors.md`). The UI switches on
/// the variant (never on a server-provided English message) and renders a
/// Hebrew string. No variant carries request/response bodies, pasted text,
/// URLs, or secrets (Constitution III, VI; NFR-07).
library;

/// Base type for all recoverable application errors.
sealed class AppError implements Exception {
  /// Const base constructor.
  const AppError();
}

/// The request could not reach the service (no connection, DNS, TLS, reset).
final class NetworkError extends AppError {
  /// Creates a [NetworkError].
  const NetworkError();
}

/// The request or the upstream analysis exceeded its time budget.
final class TimeoutError extends AppError {
  /// Creates a [TimeoutError].
  const TimeoutError();
}

/// The service returned a payload that did not match the risk-report schema.
///
/// Per NFR-12 such a response MUST surface as a failure, never a report.
final class SchemaInvalidError extends AppError {
  /// Creates a [SchemaInvalidError].
  const SchemaInvalidError();
}

/// The analysis was declined by the provider's safety classifier even after
/// the server's one-shot fallback. Surfaced to the user as an honest failure.
final class RefusedError extends AppError {
  /// Creates a [RefusedError].
  const RefusedError();
}

/// The upstream model call failed (non-2xx, or an inherently failed call).
///
/// Maps the proxy's `UPSTREAM_ERROR` code, which `contracts/errors.md`
/// specifies as `failed(UpstreamError)`. Distinct from [InternalError]: the
/// proxy itself worked, the model call did not.
final class UpstreamError extends AppError {
  /// Creates an [UpstreamError].
  const UpstreamError();
}

/// The analysis service is deployed without the configuration it needs.
///
/// Maps the proxy's `NOT_CONFIGURED` code (HTTP 503). Retrying cannot help
/// until an operator fixes the deployment, and nothing was sent to any model —
/// the proxy refuses before contacting one.
final class NotConfiguredError extends AppError {
  /// Creates a [NotConfiguredError].
  const NotConfiguredError();
}

/// A usage limit was exceeded (per-install, per-IP, or global cost ceiling).
final class RateLimitedError extends AppError {
  /// Creates a [RateLimitedError] with the suggested wait before retrying.
  const RateLimitedError({this.retryAfter});

  /// How long to wait before the request may be retried, if the server said.
  final Duration? retryAfter;
}

/// The in-flight analysis was cancelled by the user.
final class CancelledError extends AppError {
  /// Creates a [CancelledError].
  const CancelledError();
}

/// The install token was missing or malformed (HTTP 401).
final class UnauthorizedError extends AppError {
  /// Creates an [UnauthorizedError].
  const UnauthorizedError();
}

/// The request was rejected as malformed (HTTP 400): bad input, out-of-range
/// length, or an input prompt over the server's token ceiling.
final class BadRequestError extends AppError {
  /// Creates a [BadRequestError].
  const BadRequestError();
}

/// An unexpected server-side failure (HTTP 5xx) or an unclassified error.
final class InternalError extends AppError {
  /// Creates an [InternalError].
  const InternalError();
}
