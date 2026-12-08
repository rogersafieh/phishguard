// Feature 011 (FR-03, FR-05, PRD Amendment 008): the screenshot check in the
// real app, over a fake platform.
//
// The claims: choosing is not reading; the text is shown as unverified, with
// links as read and uncertain words marked; the text goes to the ordinary
// input and the ordinary consent step, and nothing is sent before the user
// confirms (`FakeAnalysisApi.sentBodies` is the witness).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/ocr/screenshot_channel.dart';
import 'package:phishguard/data/sharing/shared_text_channel.dart';
import 'package:phishguard/domain/ocr/ocr_reading.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';

import '../../support/fake_screenshot.dart';
import '../../support/harness.dart';

const String _message =
    'דחוף: החבילה שלך מעוכבת. לתשלום היכנסו ל-https://parcel-\n'
    'pay.example/il עוד היום';

/// A share channel that delivers pictures as well as text.
class _FakeShares implements SharedTextChannel {
  final StreamController<SharedIntake> _controller =
      StreamController<SharedIntake>.broadcast();

  @override
  Stream<SharedIntake> get incoming => _controller.stream;

  @override
  Future<SharedIntake?> takePending() async => null;

  void emit(SharedIntake intake) => _controller.add(intake);

  Future<void> dispose() => _controller.close();
}

void main() {
  late FakeScreenshotPlatform platform;
  late FakeAnalysisApi api;

  setUp(() {
    platform = FakeScreenshotPlatform()
      ..nextReading = RecognitionRead(
        readingOf(_message, uncertain: {'ל-https://parcel-'}),
      );
    api = FakeAnalysisApi();
  });

  List<Override> overrides() => <Override>[
    screenshotPlatformProvider.overrideWithValue(platform),
    ...offlineSafeOverrides(api: api),
  ];

  Future<GoRouter> openScreenshot(WidgetTester tester) async {
    final router = await pumpApp(tester, overrides: overrides());
    await tapScrolled(tester, find.byKey(const Key('home-check-screenshot')));
    expect(currentPath(router), '/screenshot');
    return router;
  }

  testWidgets('home opens the check; the privacy notice comes first', (
    tester,
  ) async {
    await openScreenshot(tester);
    expect(find.text(he.screenshotPrivacyNotice), findsOneWidget);
    expect(find.byKey(const Key('screenshot-choose')), findsOneWidget);
    expect(platform.picks, 0);
  });

  testWidgets('choosing a picture does not read it', (tester) async {
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    expect(platform.picks, 1);
    expect(find.byKey(const Key('screenshot-read')), findsOneWidget);
    expect(find.byKey(const Key('screenshot-preview')), findsOneWidget);
    expect(platform.readings, 0);
  });

  testWidgets('the review: unverified, links as read, uncertain words', (
    tester,
  ) async {
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-read')));

    expect(find.byKey(const Key('screenshot-unverified')), findsOneWidget);
    expect(find.text(he.screenshotUnverifiedNotice), findsOneWidget);
    // Both halves of the wrapped link, exactly as read, and the warning that
    // they may be one address; nothing was joined.
    final links = find.byKey(const Key('screenshot-links'));
    expect(
      find.descendant(
        of: links,
        matching: find.textContaining('ל-https://parcel-'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: links,
        matching: find.textContaining('pay.example/il'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('screenshot-split-link')), findsOneWidget);
    expect(find.byKey(const Key('screenshot-uncertain')), findsOneWidget);
    // Hebrew only: no Arabic notice; a good reading: no poor-quality notice.
    expect(find.byKey(const Key('screenshot-arabic')), findsNothing);
    expect(find.byKey(const Key('screenshot-poor')), findsNothing);
    // Links are text, never something to tap (Constitution III).
    expect(
      find.descendant(of: links, matching: find.byType(InkWell)),
      findsNothing,
    );
  });

  testWidgets('Arabic and a hard picture are each called out', (tester) async {
    platform.nextReading = RecognitionRead(
      readingOf('عاجل: طردك محتجز في الجمارك', meanConfidence: 41),
    );
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-read')));
    expect(find.byKey(const Key('screenshot-arabic')), findsOneWidget);
    expect(find.byKey(const Key('screenshot-poor')), findsOneWidget);
  });

  testWidgets('the text goes to the input and the usual consent; '
      'nothing is sent before confirming', (tester) async {
    final router = await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-read')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-use-text')));

    expect(currentPath(router), '/input');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, readingOf(_message).text);
    expect(find.byKey(const Key('input-from-screenshot')), findsOneWidget);
    expect(find.byKey(const Key('input-compare-picture')), findsOneWidget);

    await tapScrolled(
      tester,
      find.widgetWithText(FilledButton, he.inputContinueAction),
    );
    expect(find.byKey(const Key('consent-picture-not-sent')), findsOneWidget);
    expect(api.sentBodies, isEmpty);
    expect(platform.readings, 1);
  });

  testWidgets('a refused picture explains itself and offers typing', (
    tester,
  ) async {
    platform.nextPick = const PickRefused(ImageRefusal.tooLarge);
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    expect(find.text(he.screenshotProblemTooLarge), findsOneWidget);
    expect(find.byKey(const Key('screenshot-retry')), findsNothing);
    expect(find.byKey(const Key('screenshot-type-instead')), findsOneWidget);
  });

  testWidgets('no text found: the picture stays, typing is offered', (
    tester,
  ) async {
    platform.nextReading = RecognitionRead(readingOf(''));
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-read')));
    expect(find.text(he.screenshotProblemNoText), findsOneWidget);
    expect(find.byKey(const Key('screenshot-choose-another')), findsOneWidget);
  });

  testWidgets('a timed-out reading can be tried again', (tester) async {
    platform.nextReading = const RecognitionTimedOut();
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-read')));
    expect(find.text(he.screenshotProblemTimedOut), findsOneWidget);
    platform.nextReading = RecognitionRead(readingOf('שלום'));
    await tapScrolled(tester, find.byKey(const Key('screenshot-retry')));
    expect(find.byKey(const Key('screenshot-unverified')), findsOneWidget);
    expect(platform.readings, 2);
  });

  testWidgets('stopping a reading returns to the chosen picture', (
    tester,
  ) async {
    platform.holdReading = true;
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tester.tap(find.byKey(const Key('screenshot-read')));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('screenshot-reading')), findsOneWidget);
    await tester.tap(find.byKey(const Key('screenshot-cancel')));
    await tester.pumpAndSettle();
    expect(platform.cancels, 1);
    expect(find.byKey(const Key('screenshot-read')), findsOneWidget);
  });

  testWidgets('the chosen languages reach the engine', (tester) async {
    await openScreenshot(tester);
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    await tapScrolled(tester, find.byKey(const Key('ocr-language-ara')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-read')));
    expect(platform.lastLanguages, {OcrLanguage.hebrew, OcrLanguage.english});
  });

  testWidgets('typing instead drops the picture', (tester) async {
    late ProviderContainer container;
    final router = createAppRouter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides(),
        child: Consumer(
          builder: (context, ref, _) {
            container = ProviderScope.containerOf(context);
            return PhishGuardApp(router: router);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapScrolled(tester, find.byKey(const Key('home-check-screenshot')));
    await tapScrolled(tester, find.byKey(const Key('screenshot-choose')));
    expect(container.read(screenshotSessionProvider).picture, isNotNull);
    await tapScrolled(tester, find.byKey(const Key('screenshot-type-instead')));
    expect(currentPath(router), '/input');
    expect(container.read(screenshotSessionProvider), isA<ScreenshotIdle>());
  });

  testWidgets('a picture shared into the app opens the check, unread', (
    tester,
  ) async {
    final shares = _FakeShares();
    addTearDown(shares.dispose);
    final router = createAppRouter();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sharedTextChannelProvider.overrideWithValue(shares),
          ...overrides(),
        ],
        child: PhishGuardApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    shares.emit(SharedImageIntake(id: 1, picture: tinyPicture()));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/screenshot');
    expect(find.byKey(const Key('screenshot-read')), findsOneWidget);
    expect(platform.readings, 0);
    expect(api.sentBodies, isEmpty);

    shares.emit(
      const SharedImageIntake(id: 2, refusal: ImageRefusal.unsupported),
    );
    await tester.pumpAndSettle();
    expect(find.text(he.screenshotProblemUnsupported), findsOneWidget);
  });
}
