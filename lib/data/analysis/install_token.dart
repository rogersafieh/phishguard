/// Per-install token management.
///
/// NOTE: the install token is NOT a credential. It is a random, opaque,
/// user-resettable value used only to bound casual runaway usage and correlate
/// a device's own rate-limit window server-side. It carries no identity and is
/// not used for cross-device tracking. It is stored in plain SharedPreferences
/// for this slice and will migrate to platform secure storage in the history
/// slice.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

/// SharedPreferences key under which the install token is persisted.
const String installTokenKey = 'install_token';

/// Reads or lazily creates the per-install token.
class InstallTokenStore {
  /// Creates an [InstallTokenStore] over the given preferences store.
  const InstallTokenStore(this._preferences);

  final SharedPreferences _preferences;

  /// Returns the existing token, or generates and persists a new 128-bit
  /// UUIDv4 token on first use. Idempotent: repeated calls return the same
  /// value for the lifetime of the install.
  Future<String> getOrCreate() async {
    final existing = _preferences.getString(installTokenKey);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }
    final token = const Uuid().v4();
    await _preferences.setString(installTokenKey, token);
    return token;
  }
}

/// Provides the per-install token, creating it on first access.
final installTokenProvider = FutureProvider<String>((ref) async {
  final preferences = await SharedPreferences.getInstance();
  return await InstallTokenStore(preferences).getOrCreate();
});
