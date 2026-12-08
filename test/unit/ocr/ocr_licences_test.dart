// Feature 011: the OCR components' licences reach the app's licence page.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/ocr/ocr_licences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each component is listed, with libjpeg acknowledged first', () async {
    registerOcrLicences(bundle: rootBundle);
    final entries = await LicenseRegistry.licenses.toList();
    final packages = {for (final e in entries) ...e.packages};

    for (final names in kOcrLicencePackages.values) {
      expect(packages, containsAll(names));
    }

    final libjpeg = entries.firstWhere(
      (e) => e.packages.contains('libjpeg (Independent JPEG Group) 9f'),
    );
    final text = libjpeg.paragraphs.map((p) => p.text).join('\n');
    expect(text, startsWith(kIjgAcknowledgement));

    final apache = entries.firstWhere(
      (e) => e.packages.contains('Tesseract OCR 5.5.1'),
    );
    expect(
      apache.paragraphs.map((p) => p.text).join('\n'),
      contains('Apache License'),
    );
  });
}
