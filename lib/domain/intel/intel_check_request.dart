/// The FR-25 request body (contract `IntelCheckRequest`; Feature 005, D10).
///
/// Exactly three fields. The hostname is a `Hostname`, which only on-device
/// normalisation can produce, so no path, query, fragment, userinfo, port or
/// message text can be placed in a request — by construction, not by
/// convention (spec FR-25.3, AC-05-3).
///
/// Not sent anywhere before M4 (T570–T572); the flow is hidden until G9.
library;

import 'package:phishguard/domain/intel/hostname/hostname.dart';

/// One FR-25 request, minted per single-use consent.
final class IntelCheckRequest {
  /// Creates a request for one consented hostname.
  const IntelCheckRequest({
    required this.requestId,
    required this.hostname,
    required this.clientVersion,
  });

  /// A fresh UUIDv4, minted with the consent.
  final String requestId;

  /// The one hostname the user saw and approved.
  final Hostname hostname;

  /// The app version, `major.minor.patch(+build)`.
  final String clientVersion;

  /// The JSON body. Its only user-derived value is [hostname].
  Map<String, String> toJson() => {
    'requestId': requestId,
    'hostname': hostname.value,
    'clientVersion': clientVersion,
  };
}
