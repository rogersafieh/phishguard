/// Where the history encryption key is kept (Feature 012, research R3).
library;

import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Holds the 256-bit key that encrypts the history file.
abstract interface class KeyStore {
  /// Returns the stored key, or null if there is none.
  Future<List<int>?> read();

  /// Generates, stores and returns a new random key, replacing any old one.
  Future<List<int>> rotate();
}

/// Generates a random 256-bit key.
List<int> newHistoryKey() {
  final random = Random.secure();
  return List<int>.generate(32, (_) => random.nextInt(256));
}

/// Keeps the key with `flutter_secure_storage`, which on Android encrypts it
/// with a key held in the Android Keystore. The key never leaves the phone.
class SecureKeyStore implements KeyStore {
  /// Creates a [SecureKeyStore].
  SecureKeyStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const String _name = 'history_key_v1';
  final FlutterSecureStorage _storage;

  @override
  Future<List<int>?> read() async {
    final value = await _storage.read(key: _name);
    return value == null ? null : base64Decode(value);
  }

  @override
  Future<List<int>> rotate() async {
    final key = newHistoryKey();
    await _storage.delete(key: _name);
    await _storage.write(key: _name, value: base64Encode(key));
    return key;
  }
}

/// A key store held in memory, for tests.
class InMemoryKeyStore implements KeyStore {
  List<int>? _key;

  @override
  Future<List<int>?> read() async => _key;

  @override
  Future<List<int>> rotate() async => _key = newHistoryKey();
}
