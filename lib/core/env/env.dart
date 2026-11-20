/// Compile-time environment configuration.
///
/// Values are injected at build time via `--dart-define`. Example:
///
/// ```sh
/// flutter run --dart-define=API_BASE_URL=https://proxy.example.workers.dev
/// ```
///
/// The base URL points at the project-owned HTTPS proxy. The client never
/// talks to an AI provider directly and holds no provider credentials
/// (Constitution III).
library;

/// Accessors for compile-time environment configuration.
abstract final class Env {
  /// The base URL of the project-owned analysis proxy.
  ///
  /// Empty when `--dart-define=API_BASE_URL=...` was not supplied.
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Whether a non-empty [apiBaseUrl] was configured at build time.
  static bool get isConfigured => apiBaseUrl.isNotEmpty;

  /// Returns [apiBaseUrl], throwing a [StateError] when it was not configured.
  ///
  /// Call once at startup so a missing `--dart-define` fails fast and loudly
  /// instead of surfacing later as an opaque network error.
  static String requireApiBaseUrl() {
    if (apiBaseUrl.isEmpty) {
      throw StateError(
        'API_BASE_URL is not configured. Pass '
        '--dart-define=API_BASE_URL=<proxy-url> when building or running.',
      );
    }
    return apiBaseUrl;
  }
}
