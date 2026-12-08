// Test doubles for the screenshot check (Feature 011). Not a test file.
//
// Nothing here touches a picker, a file or the OCR engine: the fake answers
// with whatever the test sets, and records what it was asked.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';
import 'package:phishguard/features/report/share_warning.dart';

/// A valid 1x1 PNG, so `Image.memory` has something real to decode.
final Uint8List kTinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

/// A picture as the platform would hand it over.
PickedPicture tinyPicture() =>
    PickedPicture(bytes: kTinyPng, width: 1, height: 1);

/// A reading with [text], every word certain unless listed in [uncertain].
OcrReading readingOf(
  String text, {
  Set<String> uncertain = const <String>{},
  int meanConfidence = 92,
  Set<OcrLanguage> languages = const {
    OcrLanguage.hebrew,
    OcrLanguage.arabic,
    OcrLanguage.english,
  },
}) {
  return OcrReading(
    text: text,
    words: [
      for (final word in text.split(RegExp(r'\s+')))
        if (word.isNotEmpty)
          OcrWord(text: word, confidence: uncertain.contains(word) ? 40 : 95),
    ],
    meanConfidence: meanConfidence,
    duration: const Duration(milliseconds: 300),
    languages: languages,
  );
}

/// A [ScreenshotPlatform] the test drives.
class FakeScreenshotPlatform implements ScreenshotPlatform {
  /// What the next [pick] returns.
  PickOutcome nextPick = PickedOutcome(tinyPicture());

  /// What the next [recognize] returns, unless [holdReading] is set.
  RecognitionOutcome nextReading = RecognitionRead(
    readingOf('שלום, זו הודעת בדיקה'),
  );

  /// When true, [recognize] waits until [finishReading] or [cancel].
  bool holdReading = false;

  Completer<RecognitionOutcome>? _held;

  /// Calls made.
  int picks = 0;

  /// Calls made.
  int readings = 0;

  /// Calls made.
  int cancels = 0;

  /// The languages of the last [recognize] call.
  Set<OcrLanguage>? lastLanguages;

  @override
  Future<PickOutcome> pick() async {
    picks++;
    return nextPick;
  }

  @override
  Future<RecognitionOutcome> recognize(
    Uint8List bytes,
    Set<OcrLanguage> languages,
  ) {
    readings++;
    lastLanguages = Set.of(languages);
    if (holdReading) {
      return (_held = Completer<RecognitionOutcome>()).future;
    }
    return Future.value(nextReading);
  }

  /// Ends a held reading with [outcome] (or [nextReading]).
  void finishReading([RecognitionOutcome? outcome]) {
    final held = _held;
    _held = null;
    held?.complete(outcome ?? nextReading);
  }

  @override
  Future<void> cancel() async {
    cancels++;
    final held = _held;
    _held = null;
    held?.complete(const RecognitionCancelled());
  }
}

/// A [ShareOut] that records what it was asked to share.
class FakeShareOut implements ShareOut {
  /// Creates a [FakeShareOut] that reports [opens] as the outcome.
  FakeShareOut({this.opens = true});

  /// Whether the share sheet "opened".
  final bool opens;

  /// Every text handed over.
  final List<String> shared = <String>[];

  @override
  Future<bool> shareText(String text, {required String title}) async {
    shared.add(text);
    return opens;
  }
}
