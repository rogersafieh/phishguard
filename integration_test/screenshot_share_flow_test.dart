// Dense device steps: one action per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Feature 011 on a device: the screenshot check and the shareable warning in
// the real app, with the REAL on-device OCR (Tesseract over the platform
// channel) and the REAL Android share sheet.
//
// Two stand-ins, both upstream of what is under test:
// * picking: the system photo picker is another app's UI, so `pick` returns a
//   synthetic screenshot drawn on the device (ocr/synthetic_screenshots.dart);
//   reading it is the real engine. The picker and a picture shared from
//   another app are exercised by hand with adb (quickstart.md, J-011-3/4).
// * analysis: FakeAnalysisApi, so nothing leaves the phone and no key or
//   billable request is involved.
//
//   flutter test integration_test/screenshot_share_flow_test.dart -d emulator-5556
// Add `--dart-define=LIVE_SHOTS=true` to print `LIVE_SHOT:<name>` and hold.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';
import 'package:phishguard/features/report/share_warning.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../test/support/harness.dart';
import 'ocr/synthetic_screenshots.dart';

const bool kShots = bool.fromEnvironment('LIVE_SHOTS');

/// Picks a picture drawn on the device; reads it with the real engine.
class _DrawnPicturePicker implements ScreenshotPlatform {
  _DrawnPicturePicker(this.bytes);

  final Uint8List bytes;
  final ScreenshotPlatform _real = MethodChannelScreenshotPlatform();

  @override
  Future<PickOutcome> pick() async => PickedOutcome(
        PickedPicture(bytes: bytes, width: 1080, height: 600),
      );

  @override
  Future<RecognitionOutcome> recognize(Uint8List bytes, Set<OcrLanguage> languages) =>
      _real.recognize(bytes, languages);

  @override
  Future<void> cancel() => _real.cancel();
}

/// The real share sheet, recording what it was given and whether it opened.
class _RecordingShareOut implements ShareOut {
  final ShareOut _real = const MethodChannelShareOut();
  final List<String> shared = <String>[];
  bool? opened;

  @override
  Future<bool> shareText(String text, {required String title}) async {
    shared.add(text);
    return opened = await _real.shareText(text, title: title);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final AppLocalizations l10n = AppLocalizationsHe();

  Future<void> shot(WidgetTester tester, String name) async {
    if (!kShots) {
      return;
    }
    await tester.pumpAndSettle();
    debugPrint('LIVE_SHOT:$name');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  /// Pumps until [finder] shows, letting the platform work in real time.
  Future<void> waitFor(WidgetTester tester, Finder finder, {int seconds = 30}) async {
    for (var i = 0; i < seconds * 10; i++) {
      if (finder.evaluate().isNotEmpty) {
        return;
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    fail('timed out waiting for $finder');
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets(
      'J-011-1: a screenshot is read on the phone, reviewed, edited and only '
      'sent after consent; the report offers a fixed warning to share', (tester) async {
    const shotSpec = SyntheticShot(name: 'journey', messages: [kMixedHebrewEnglish], rtl: true);
    final bytes = (await tester.runAsync(() => renderShot(shotSpec)))!;
    final api = FakeAnalysisApi(
      response: validReportJson(
        reasons: <Map<String, dynamic>>[
          <String, dynamic>{'category': 'impersonation', 'text': 'מתחזה ל-Netflix ומפנה ל-netflix-billing.example'},
          <String, dynamic>{'category': 'url_structure', 'text': 'כתובת שאינה של Netflix'},
        ],
      ),
    );
    final share = _RecordingShareOut();

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          analysisApiProvider.overrideWithValue(api),
          installTokenProvider.overrideWith((ref) async => 'a' * 40),
          connectivityServiceProvider.overrideWithValue(FakeConnectivityService()),
          screenshotPlatformProvider.overrideWithValue(_DrawnPicturePicker(bytes)),
          shareOutProvider.overrideWithValue(share),
        ],
        child: PhishGuardApp(router: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();

    await tap(tester, find.byKey(const Key('home-check-screenshot')));
    await shot(tester, 'ocr-01-choose');
    await tap(tester, find.byKey(const Key('screenshot-choose')));
    expect(find.byKey(const Key('screenshot-read')), findsOneWidget);
    await shot(tester, 'ocr-02-chosen');

    // The real engine reads it.
    await tester.tap(find.byKey(const Key('screenshot-read')));
    await waitFor(tester, find.byKey(const Key('screenshot-unverified')));
    await tester.pumpAndSettle();
    await shot(tester, 'ocr-03-review');

    final review = find.byKey(const Key('screenshot-text'));
    expect(review, findsOneWidget);
    final links = find.byKey(const Key('screenshot-links'));
    expect(links, findsOneWidget);
    // The link wraps in the picture; the app says so and joins nothing.
    expect(find.byKey(const Key('screenshot-split-link')), findsOneWidget);
    expect(find.descendant(of: links, matching: find.textContaining('billing.example/login')), findsOneWidget);
    await tester.ensureVisible(links);
    await shot(tester, 'ocr-04-links');
    expect(api.sentBodies, isEmpty);

    // To the ordinary input: the text is there to edit.
    await tap(tester, find.byKey(const Key('screenshot-use-text')));
    final field = find.byType(TextField);
    final read = tester.widget<TextField>(field).controller!.text;
    expect(read, contains('billing.example/login'));
    expect(read.runes, isNot(contains(0x200E)));
    expect(read.runes, isNot(contains(0x200F)));
    expect(find.byKey(const Key('input-from-screenshot')), findsOneWidget);
    await shot(tester, 'ocr-05-input');

    // The user corrects the text before anything is sent.
    const corrected = 'החשבון שלך ב-Netflix הושעה. לעדכון פרטי התשלום היכנסו ל-https://netflix-billing.example/login עוד היום.';
    await tester.enterText(field, corrected);
    await tester.pumpAndSettle();

    await tap(tester, find.widgetWithText(FilledButton, l10n.inputContinueAction));
    expect(find.byKey(const Key('consent-picture-not-sent')), findsOneWidget);
    await shot(tester, 'ocr-06-consent');
    expect(api.sentBodies, isEmpty);

    await tap(tester, find.widgetWithText(FilledButton, l10n.consentConfirmAction));
    await waitFor(tester, find.byKey(const Key('share-warning-open')));
    // Exactly the corrected text was analysed; no picture, no OCR extras.
    expect(api.sentBodies, hasLength(1));
    expect(api.sentBodies.single['text'], corrected);
    expect(api.sentBodies.single.keys, isNot(contains('image')));
    await tester.ensureVisible(find.byKey(const Key('share-warning-open')));
    await shot(tester, 'share-01-report');

    // FR-16: preview the fixed text, then the real share sheet.
    await tap(tester, find.byKey(const Key('share-warning-open')));
    final preview = tester
        .widget<Text>(find.descendant(of: find.byKey(const Key('share-warning-text')), matching: find.byType(Text)))
        .data!;
    expect(isShareableWarning(preview), isTrue);
    expect(preview, isNot(contains('Netflix')));
    expect(preview, isNot(contains('netflix-billing')));
    expect(preview, contains(l10n.shareWarningAdviceImpersonation));
    expect(preview, contains(l10n.shareWarningAdviceLinks));
    await shot(tester, 'share-02-preview');

    await tester.tap(find.byKey(const Key('share-warning-confirm')));
    for (var i = 0; i < 30 && share.opened == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    }
    expect(share.shared, <String>[preview]);
    expect(share.opened, isTrue, reason: 'the Android share sheet opened');
    if (kShots) {
      // The system chooser is another app; give it time to come up.
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 5)));
      debugPrint('LIVE_SHOT:share-03-chooser');
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 6)));
    }
  });
}
