/// Reactive online/offline status for the UI (FR-015).
///
/// A UX hint only: it drives the offline banner and blocks the "confirm
/// upload" action with a plain explanation. The authoritative signal at send
/// time is still a failed request, so a stale `true` here can never cause a
/// silent send — it only ever lets the user try.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';

/// Emits the current online state, then every subsequent change.
///
/// While the first value is still loading the UI treats the device as online,
/// so a slow connectivity probe never blocks composition.
final onlineStatusProvider = StreamProvider<bool>((ref) async* {
  final service = ref.watch(connectivityServiceProvider);
  yield await service.isOnline();
  yield* service.onlineChanges;
});

/// Convenience read: `true` unless connectivity has positively reported
/// offline. Pessimistic blocking is deliberately avoided (see library docs).
final isOfflineProvider = Provider<bool>((ref) {
  return ref.watch(onlineStatusProvider).maybeWhen(
        data: (online) => !online,
        orElse: () => false,
      );
});
