// Feature 011: the vendored OCR engine and models are the reviewed ones.
//
// The bytes on disk must match the SHA-256 table in
// third_party/tesseract/README.md, and the hashes the app checks on the phone
// before it loads a model (TessData.kt) must be the same ones. A changed file
// or a hash updated in one place only fails here, before it reaches an APK.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/ocr/ocr_licences.dart';

const String _readme = 'third_party/tesseract/README.md';
const String _tessData =
    'android/app/src/main/kotlin/com/example/phishguard/TessData.kt';

const Map<String, String> _files = {
  'tesseract4android-4.9.0.aar': 'android/app/libs/tesseract4android-4.9.0.aar',
  'heb.traineddata': 'android/app/src/main/assets/tessdata/heb.traineddata',
  'ara.traineddata': 'android/app/src/main/assets/tessdata/ara.traineddata',
  'eng.traineddata': 'android/app/src/main/assets/tessdata/eng.traineddata',
};

/// `| `name` | size | `hash` |` rows of the README's table.
Map<String, ({int size, String hash})> _readmeTable() {
  final row = RegExp(r'^\| `([^`]+)` \| ([\d,]+) \| `([0-9a-f]{64})` \|$');
  return {
    for (final line in File(_readme).readAsLinesSync())
      if (row.firstMatch(line.trim()) case final m?)
        m.group(1)!: (
          size: int.parse(m.group(2)!.replaceAll(',', '')),
          hash: m.group(3)!,
        ),
  };
}

void main() {
  final table = _readmeTable();

  test('the README lists every vendored file', () {
    expect(table.keys.toSet(), _files.keys.toSet());
  });

  for (final MapEntry(key: name, value: path) in _files.entries) {
    test('$name matches the reviewed size and SHA-256', () {
      final bytes = File(path).readAsBytesSync();
      expect(bytes.length, table[name]!.size);
      expect(sha256.convert(bytes).toString(), table[name]!.hash);
    });
  }

  test('the phone checks the same model hashes before loading', () {
    final source = File(_tessData).readAsStringSync();
    for (final code in ['heb', 'ara', 'eng']) {
      final m = RegExp('"$code" to "([0-9a-f]{64})"').firstMatch(source);
      expect(m, isNotNull, reason: code);
      expect(m!.group(1), table['$code.traineddata']!.hash, reason: code);
    }
  });

  test('every licence the app shows is a vendored, non-empty file', () {
    for (final asset in kOcrLicencePackages.keys) {
      expect(File(asset).readAsStringSync().trim(), isNotEmpty, reason: asset);
    }
  });
}
