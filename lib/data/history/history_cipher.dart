/// AES-256-GCM encryption of the history file (Feature 012, research R2).
///
/// Format: `[version 0x01][12-byte nonce][ciphertext][16-byte tag]`.
library;

import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Thrown when stored bytes can't be decrypted (wrong key, tampering, or a
/// corrupt file). Carries no content.
class HistoryDecryptError implements Exception {
  /// Creates a [HistoryDecryptError].
  const HistoryDecryptError();
}

/// Encrypts and decrypts the history plaintext.
class HistoryCipher {
  static const int _version = 1;
  static const int _nonceLength = 12;
  static const int _macLength = 16;
  final AesGcm _algorithm = AesGcm.with256bits();

  /// Encrypts [plaintext] with [key].
  Future<Uint8List> encrypt(List<int> plaintext, List<int> key) async {
    final box = await _algorithm.encrypt(
      plaintext,
      secretKey: SecretKey(key),
      nonce: _algorithm.newNonce(),
    );
    return Uint8List.fromList(<int>[
      _version,
      ...box.nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
  }

  /// Decrypts [data] with [key], or throws [HistoryDecryptError].
  Future<List<int>> decrypt(List<int> data, List<int> key) async {
    if (data.length < 1 + _nonceLength + _macLength || data[0] != _version) {
      throw const HistoryDecryptError();
    }
    final nonce = data.sublist(1, 1 + _nonceLength);
    final cipherText = data.sublist(1 + _nonceLength, data.length - _macLength);
    final mac = Mac(data.sublist(data.length - _macLength));
    try {
      return await _algorithm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: SecretKey(key),
      );
    } on SecretBoxAuthenticationError {
      throw const HistoryDecryptError();
    }
  }
}
