// T540: integrity of what the device test and the native build depend on.
//
// 1. The vectors embedded for the emulator test are byte-identical to the
//    contract (regenerate with `dart run tool/embed_hostname_vectors.dart`).
// 2. The vendored ada sources match the SHA-256s recorded in
//    third_party/ada/README.md (security review S27): a modified copy fails.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/intel/ada_licence.dart';

import '../../../integration_test/intel/hostname_vectors_embedded.dart';

void main() {
  test('the embedded vectors are byte-identical to the contract', () {
    final contract = File(
      'specs/005-threat-intelligence/contracts/hostname-vectors.v2.json',
    ).readAsStringSync();
    expect(hostnameVectorsJson, contract);
  });

  test('the vendored ada files match their recorded SHA-256s', () {
    final readme = File('third_party/ada/README.md').readAsStringSync();
    final rows = RegExp(r'\| `([^`]+)` \| `([0-9a-f]{64})` \|')
        .allMatches(readme)
        .map((m) => (file: m.group(1)!, sha: m.group(2)!))
        .toList();
    expect(rows.map((r) => r.file), [
      'ada.cpp',
      'ada.h',
      'ada_c.h',
      'LICENSE-MIT',
      'LICENSE-APACHE',
    ]);
    for (final row in rows) {
      final bytes = File('third_party/ada/${row.file}').readAsBytesSync();
      expect(sha256.convert(bytes).toString(), row.sha, reason: row.file);
    }
  });

  test('the vendored ada is the reference version 3.4.4', () {
    final header = File('third_party/ada/ada.h').readAsStringSync();
    expect(header, contains('#define ADA_VERSION "3.4.4"'));
  });

  test('the library exports exactly the five functions Dart binds (S27)', () {
    final map = File('android/app/src/main/cpp/phishguard_url.map')
        .readAsStringSync()
        .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
    final exported = RegExp(r'\b(ada_\w+);').allMatches(map).map((m) => m[1]);
    final binding = File('lib/data/intel/ada_host_parser.dart')
        .readAsStringSync();
    final bound = RegExp(r"lookupFunction<\w+, \w+>\(\s*'(ada_\w+)'")
        .allMatches(binding)
        .map((m) => m[1]);
    expect(exported.toSet(), bound.toSet());
    expect(bound.toSet(), {
      'ada_parse',
      'ada_is_valid',
      'ada_get_hostname',
      'ada_get_host_type',
      'ada_free',
    });
  });

  test('the registered ada notice is LICENSE-MIT verbatim', () {
    final licence = File('third_party/ada/LICENSE-MIT')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    expect(adaMitLicence, licence);
  });

  test('the ada notice is in the app licence registry', () async {
    registerAdaLicence();
    final entries = await LicenseRegistry.licenses.toList();
    expect(
      entries.any((e) => e.packages.contains(adaLicencePackages.single)),
      isTrue,
    );
  });
}
