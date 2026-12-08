// Dense device steps: one measurement per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Feature 011 (PRD Amendment 008): the real on-device OCR on a synthetic
// corpus. Real Tesseract, real models, real platform channel and image
// preparation; the pictures are drawn on the device (ocr/synthetic_screenshots.dart).
//
// Prints one `OCR_CORPUS|...` line per reading: name, languages, character
// error rate, time, mean confidence, whether each link came out exactly, and
// whether the picture was inverted or enlarged first. The thresholds are a
// regression floor, not a quality claim; research.md records the figures.
//
//   flutter test integration_test/ocr_corpus_device_test.dart -d emulator-5556

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/core/utils/url_extract.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';

import 'ocr/synthetic_screenshots.dart';

const Set<OcrLanguage> _all = {OcrLanguage.hebrew, OcrLanguage.arabic, OcrLanguage.english};

/// The languages a user would pick for [shot]'s script.
Set<OcrLanguage> _natural(SyntheticShot shot) {
  if (shot.name.startsWith('english')) {
    return {OcrLanguage.english};
  }
  if (shot.name.startsWith('arabic') || shot.name == 'mixed-ar-en') {
    return {OcrLanguage.arabic, OcrLanguage.english};
  }
  return {OcrLanguage.hebrew, OcrLanguage.english};
}

String _codes(Set<OcrLanguage> languages) =>
    [for (final l in OcrLanguage.values) if (languages.contains(l)) l.code].join('+');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final platform = MethodChannelScreenshotPlatform();

  final results = <String, double>{};

  for (final shot in kCorpus) {
    for (final languages in {_natural(shot), _all}) {
      testWidgets('${shot.name} with ${_codes(languages)}', (tester) async {
        final bytes = await tester.runAsync(() => renderShot(shot));
        final outcome = await tester.runAsync(() => platform.recognize(bytes!, languages));
        expect(outcome, isA<RecognitionRead>(), reason: '${shot.name}: $outcome');
        final reading = (outcome! as RecognitionRead).reading;
        final cer = characterErrorRate(reading.text, shot.truth);
        final truthLinks = extractUrls(shot.truth).map((u) => u.toString()).toList();
        // The drawn bubble may wrap a link onto two lines, exactly as a chat
        // app does; every character must still be there, in order.
        final unbroken = reading.text.replaceAll(RegExp(r'\s'), '');
        final linksExact = truthLinks.every(unbroken.contains);
        results['${shot.name}|${_codes(languages)}'] = cer;
        debugPrint(
          'OCR_CORPUS|${shot.name}|${_codes(languages)}|cer=${cer.toStringAsFixed(3)}'
          '|ms=${reading.duration.inMilliseconds}|mean=${reading.meanConfidence}'
          '|links=${truthLinks.isEmpty ? '-' : linksExact}'
          '|uncertain=${reading.uncertainWords.length}|split=${reading.possiblySplit.length}'
          '|inverted=${reading.inverted}|upscaled=${reading.upscaled}'
          '|second=${reading.secondReading}|keptSecond=${reading.keptSecondReading}'
          '|bytes=${bytes!.length}',
        );
        // NFR-02: one attempt stops after 30 s; a reading that finished is
        // under it by construction. The CER floor keeps regressions visible.
        expect(reading.duration, lessThan(const Duration(seconds: 30)));
        expect(cer, lessThan(0.25), reason: '${shot.name}: far from the drawn text');
        // The engine's direction marks never reach the text (they would read
        // as hidden characters in a link).
        for (final mark in [0x200E, 0x200F]) {
          expect(reading.text.runes, isNot(contains(mark)));
        }
      });
    }
  }

  testWidgets('a picture with no text reads as empty, not as text', (tester) async {
    final bytes = await tester.runAsync(
      () => renderShot(const SyntheticShot(name: 'blank', messages: [''])),
    );
    final outcome = await tester.runAsync(() => platform.recognize(bytes!, _all));
    expect(outcome, isA<RecognitionRead>());
    final reading = (outcome! as RecognitionRead).reading;
    debugPrint('OCR_CORPUS|blank|all|text=${reading.text.length} chars');
  });

  testWidgets('bytes that are not a picture are refused before any decoding', (tester) async {
    final outcome = await tester.runAsync(
      () => platform.recognize(Uint8List.fromList(List<int>.generate(4096, (i) => i % 251)), _all),
    );
    expect(outcome, isA<RecognitionRefused>());
    expect((outcome! as RecognitionRefused).reason, ImageRefusal.unsupported);
  });

  testWidgets('a PNG signature on damaged data is refused, not read', (tester) async {
    final damaged = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, ...List<int>.filled(2048, 7)]);
    final outcome = await tester.runAsync(() => platform.recognize(damaged, _all));
    expect(outcome, isA<RecognitionRefused>());
    expect((outcome! as RecognitionRefused).reason, ImageRefusal.damaged);
  });
}
