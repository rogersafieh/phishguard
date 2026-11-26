/// Feature 006 (FR-26): loads a rule pack from bytes, fail-closed.
///
/// WHAT THE SHA-256 CHECK ESTABLISHES, AND WHAT IT DOES NOT. The pack's
/// SHA-256 is compared with a constant compiled into the app. That establishes
/// INTEGRITY: the bytes are exactly the pack this app build was built with, so
/// corruption, truncation or a mismatched pack and app are detected. It does
/// NOT authenticate a PUBLISHER: a checksum is not a signature, and a hash that
/// travels with (or is derived from) the data proves nothing about who made it.
/// The pack's authenticity rests on the pack shipping INSIDE the signed app
/// build. A pack delivered any other way (a download, a side-loaded file) would
/// need a real signature scheme and its own amendment; this loader must not be
/// used for one.
///
/// Checks, in order: size bound, SHA-256 of the raw bytes against the compiled
/// constant, UTF-8, JSON, then the strict schema validation. Any failure is a
/// [PackLoadFailure]; there is no partial pack. No file, network or platform
/// access here: the caller supplies the bytes.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';

/// Loads and validates a pack. [expectedSha256] is the constant compiled into
/// the app (an integrity check, not publisher authentication; see the library
/// documentation). [allowSynthetic] is false in production builds, so a
/// synthetic
/// (test) pack can never be loaded as genuine campaign intelligence.
PackLoadResult loadRulePack(
  Uint8List bytes, {
  required String expectedSha256,
  bool allowSynthetic = false,
}) {
  if (bytes.isEmpty) return const PackLoadFailure(PackProblem.emptyPack);
  if (bytes.length > maxPackBytes) {
    return const PackLoadFailure(PackProblem.overBound, 'bytes');
  }
  final actual = sha256.convert(bytes).toString();
  if (actual != expectedSha256.toLowerCase()) {
    return const PackLoadFailure(PackProblem.hashMismatch);
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(utf8.decode(bytes));
  } on Object {
    return const PackLoadFailure(PackProblem.malformed);
  }
  return validateRulePack(decoded, allowSynthetic: allowSynthetic);
}

/// The SHA-256 of [bytes], lowercase hex (for building a pack's constant).
String sha256Hex(Uint8List bytes) => sha256.convert(bytes).toString();
