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

import 'package:flutter/foundation.dart';

/// Accessors for compile-time environment configuration.
abstract final class Env {
  /// The base URL of the project-owned analysis proxy.
  ///
  /// Empty when `--dart-define=API_BASE_URL=...` was not supplied.
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Whether [apiBaseUrl] is an address this build may send to.
  ///
  /// When false, every request is refused before anything is sent and the
  /// app says the service is not configured (`NotConfiguredInterceptor`).
  static bool get isConfigured =>
      isAllowedBaseUrl(apiBaseUrl, release: kReleaseMode);

  /// Hosts a development build may reach over plain HTTP: the computer's
  /// loopback (on a phone, through `adb reverse`) and the emulator's alias for
  /// it. The same three as the debug and profile network security configs.
  static const Set<String> developmentHttpHosts = <String>{
    '127.0.0.1',
    'localhost',
    '10.0.2.2',
  };

  /// The rule behind [isConfigured] (Feature 010, T1020).
  ///
  /// Constitution III requires HTTPS for all client traffic. Android's network
  /// security config cannot enforce it here: Dart's HTTP client, which Dio
  /// uses, does not consult it, and a release build given an `http://`
  /// address was shown to send the message in plain text. So the app enforces
  /// it itself:
  ///  - a release build accepts `https://` only;
  ///  - a development build (debug, profile) also accepts `http://` to
  ///    [developmentHttpHosts], and nothing else;
  ///  - no build accepts an address with user information, or without a host.
  @visibleForTesting
  static bool isAllowedBaseUrl(String value, {required bool release}) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    if (uri.scheme == 'https') return true;
    return !release &&
        uri.scheme == 'http' &&
        developmentHttpHosts.contains(uri.host);
  }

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
