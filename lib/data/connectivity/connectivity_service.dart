/// Connectivity abstraction over `connectivity_plus` (7.x).
///
/// Used only as a UX hint (FR-015): it drives the offline indicator and
/// gates the "confirm upload" action. The authoritative offline signal at
/// send time is still an actual failed request. Hidden behind an interface so
/// tests can inject a fake.
library;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reports whether the device currently has a network connection.
abstract interface class ConnectivityService {
  /// Emits `true` when the device becomes online and `false` when offline.
  Stream<bool> get onlineChanges;

  /// Returns the current online state once.
  Future<bool> isOnline();
}

/// A [ConnectivityService] backed by the `connectivity_plus` plugin.
class ConnectivityPlusService implements ConnectivityService {
  /// Creates a [ConnectivityPlusService], optionally with an injected
  /// [Connectivity] for testing.
  ConnectivityPlusService([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Stream<bool> get onlineChanges =>
      _connectivity.onConnectivityChanged.map(_online);

  @override
  Future<bool> isOnline() async =>
      _online(await _connectivity.checkConnectivity());

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}

/// Provides the app-wide [ConnectivityService].
final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityPlusService(),
);
