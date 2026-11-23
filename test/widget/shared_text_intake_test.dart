// T214: AC-01…AC-10 of `specs/002-shared-text-intake/spec.md` (FR-23).
//
// These mount the REAL app widget (`PhishGuardApp`), not a hand-rolled tree, so
// the wiring in `app.dart` is under test too — a listener that was never
// mounted would pass a hand-rolled test and fail on a device.
//
// The claim every test here ultimately protects: sharing a message into
// PhishGuard is not sending it. `FakeAnalysisApi.sentBodies` is the witness.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/sharing/shared_text_channel.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../support/harness.dart';

/// A [SharedTextChannel] the test drives: [pending] is the cold-launch share,
/// [emit] is a warm-launch one.
class FakeSharedTextChannel implements SharedTextChannel {
  /// The share the platform parked before Dart was listening, if any.
  SharedTextIntake? pending;

  final StreamController<SharedTextIntake> _controller =
      StreamController<SharedTextIntake>.broadcast();

  /// How many times the app asked for a parked share.
  int takeCalls = 0;

  @override
  Stream<SharedTextIntake> get incoming => _controller.stream;

  @override
  Future<SharedTextIntake?> takePending() async {
    takeCalls++;
    final parked = pending;
    pending = null;
    return parked;
  }

  /// Delivers a share to the running app.
  void emit(SharedTextIntake intake) => _controller.add(intake);

  /// Closes the stream.
  Future<void> dispose() => _controller.close();
}

/// Everything a test needs to drive and inspect one app instance.
typedef Harness = ({
  GoRouter router,
  FakeSharedTextChannel channel,
  FakeAnalysisApi api,
});

void main() {
  const sharedA = 'שלום, חשבונך נחסם. אמת את זהותך כאן: bit.ly/xyz';
  const sharedB = 'הזמנתך ממתינה לתשלום מכס. שלם כאן: dhl-israel-pay.com';

  SharedTextIntake intake(
    int id,
    String text, {
    SharedTextSource source = SharedTextSource.share,
  }) =>
      SharedTextIntake(id: id, text: text, source: source);

  /// Mounts the real app with a fake share channel.
  ///
  /// [settle] is false while a progress spinner is on screen: its animation
  /// never ends, so `pumpAndSettle` would wait for ever.
  Future<Harness> pumpSharingApp(
    WidgetTester tester, {
    SharedTextIntake? pending,
    String initialLocation = '/home',
    FakeAnalysisApi? api,
    bool settle = true,
  }) async {
    final channel = FakeSharedTextChannel()..pending = pending;
    addTearDown(channel.dispose);
    final fakeApi = api ?? FakeAnalysisApi();
    final router = createAppRouter(initialLocation: initialLocation);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sharedTextChannelProvider.overrideWithValue(channel),
          ...offlineSafeOverrides(api: fakeApi),
        ],
        child: PhishGuardApp(router: router),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 50));
    }

    return (router: router, channel: channel, api: fakeApi);
  }

  /// Scrolls [finder] into view and taps it WITHOUT settling afterwards.
  ///
  /// The harness's `tapScrolled` settles, which hangs when the tap starts a
  /// gated analysis: the progress spinner animates for ever.
  Future<void> tapThenPump(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 50));
  }

  /// The text currently in the one visible field.
  String fieldText(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller?.text ?? '';

  group('AC-01 cold launch', () {
    testWidgets('a parked share opens the editable input with the text',
        (tester) async {
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedA);
      // The whole point: arriving is not sending.
      expect(h.api.sentBodies, isEmpty);
    });

    testWidgets('a normal launch still opens Home and asks the platform once',
        (tester) async {
      final h = await pumpSharingApp(tester);

      expect(currentPath(h.router), '/home');
      expect(h.channel.takeCalls, 1);
      expect(find.text(he.homeTitle), findsWidgets);
    });
  });

  group('AC-02 warm launch', () {
    testWidgets('a share arriving on Home routes to the input', (tester) async {
      final h = await pumpSharingApp(tester);

      h.channel.emit(intake(1, sharedA));
      await tester.pumpAndSettle();

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedA);
      expect(h.api.sentBodies, isEmpty);
    });
  });

  group('AC-03 a second share replaces the first', () {
    testWidgets('the field holds the newest text', (tester) async {
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));
      expect(fieldText(tester), sharedA);

      h.channel.emit(intake(2, sharedB));
      await tester.pumpAndSettle();

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedB);
      expect(h.api.sentBodies, isEmpty);
    });
  });

  group('AC-04 a share arriving while the consent step is open', () {
    testWidgets('leaves consent for the input, holding the new text',
        (tester) async {
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));

      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();
      expect(currentPath(h.router), '/consent');

      h.channel.emit(intake(2, sharedB));
      await tester.pumpAndSettle();

      // The consent screen for A is gone, not merely covered: `go` resets the
      // stack, so there is no screen left that could confirm an upload of A.
      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedB);
      expect(h.api.sentBodies, isEmpty);
    });

    testWidgets('a confirmation after it can only ever send the new text',
        (tester) async {
      // The guarantee in words: a consent decision is minted from the field's
      // live value at the moment of the tap, so there is no earlier decision
      // that could travel with the new text.
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));

      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();

      h.channel.emit(intake(2, sharedB));
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();
      await tapScrolled(
        tester,
        find.widgetWithText(FilledButton, he.consentConfirmAction),
      );

      expect(h.api.sentTexts, <String>[sharedB]);
      expect(h.api.sentTexts, isNot(contains(sharedA)));
    });
  });

  group('AC-05 a share arriving during an in-flight analysis', () {
    testWidgets('cancels it, shows no report, and never sends the new text',
        (tester) async {
      final api = FakeAnalysisApi()..gate = Completer<void>();
      final h = await pumpSharingApp(
        tester,
        pending: intake(1, sharedA),
        api: api,
      );

      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();
      await tapThenPump(
        tester,
        find.widgetWithText(FilledButton, he.consentConfirmAction),
      );
      // In flight: A has been uploaded under A's own consent.
      expect(api.sentTexts, <String>[sharedA]);
      expect(currentPath(h.router), '/report');

      h.channel.emit(intake(2, sharedB));
      await tester.pump(const Duration(milliseconds: 50));

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedB);
      // No second request: the new text was NOT sent under A's consent.
      expect(api.sentTexts, <String>[sharedA]);

      // Releasing the parked call must not resurrect a report for A.
      api.gate!.complete();
      await tester.pumpAndSettle();

      expect(currentPath(h.router), '/input');
      expect(find.text(he.reportTitle), findsNothing);
      expect(api.sentTexts, <String>[sharedA]);
    });
  });

  group('AC-06 duplicate delivery', () {
    testWidgets('an id already handled is ignored', (tester) async {
      // Proven by navigating away and re-delivering: if the duplicate were
      // handled, it would drag the user back to /input.
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));
      expect(currentPath(h.router), '/input');

      h.router.go('/home');
      await tester.pumpAndSettle();

      h.channel.emit(intake(1, sharedA));
      await tester.pumpAndSettle();

      expect(currentPath(h.router), '/home');
    });

    testWidgets('a genuinely new share after one is still handled',
        (tester) async {
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));
      h.router.go('/home');
      await tester.pumpAndSettle();

      h.channel.emit(intake(2, sharedB));
      await tester.pumpAndSettle();

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedB);
    });
  });

  group('AC-07 a blank share', () {
    testWidgets('does not disturb the draft or the route', (tester) async {
      const typed = 'טקסט שהמשתמש הקליד בעצמו';
      final h = await pumpSharingApp(tester, initialLocation: '/input');

      await tester.enterText(find.byType(TextField), typed);
      await tester.pumpAndSettle();

      h.channel.emit(intake(1, '   \n  '));
      await tester.pumpAndSettle();

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), typed);
      expect(h.api.sentBodies, isEmpty);
    });
  });

  group('AC-08 the text-selection action', () {
    testWidgets('delivers text the same way a share does', (tester) async {
      final h = await pumpSharingApp(
        tester,
        pending: intake(1, sharedA, source: SharedTextSource.processText),
      );

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedA);
      expect(h.api.sentBodies, isEmpty);
    });
  });

  group('AC-09 provenance', () {
    testWidgets('shared text is labelled as coming from another app',
        (tester) async {
      await pumpSharingApp(tester, pending: intake(1, sharedA));

      expect(find.text(he.inputFromSharedAppNotice), findsOneWidget);
      // The standing reassurance stays: still nothing sent.
      expect(find.text(he.inputNothingSentYetNotice), findsOneWidget);
    });

    testWidgets('typed text carries no provenance notice', (tester) async {
      await pumpSharingApp(tester, initialLocation: '/input');

      await tester.enterText(find.byType(TextField), 'הקלדה רגילה');
      await tester.pumpAndSettle();

      expect(find.text(he.inputFromSharedAppNotice), findsNothing);
    });

    testWidgets('clearing the field drops the notice with it', (tester) async {
      await pumpSharingApp(tester, pending: intake(1, sharedA));
      expect(find.text(he.inputFromSharedAppNotice), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, he.inputClearAction));
      await tester.pumpAndSettle();

      expect(find.text(he.inputFromSharedAppNotice), findsNothing);
    });
  });

  group('AC-10 the consent gate is unchanged', () {
    testWidgets('a shared message is only uploaded after an explicit confirm',
        (tester) async {
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));

      // Step 1: on the input screen. Nothing sent.
      expect(h.api.sentBodies, isEmpty);

      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();

      // Step 2: on the consent screen, text visible. Still nothing sent.
      expect(currentPath(h.router), '/consent');
      expect(fieldText(tester), sharedA);
      expect(h.api.sentBodies, isEmpty);

      await tapScrolled(
        tester,
        find.widgetWithText(FilledButton, he.consentConfirmAction),
      );

      // Step 3: and only now.
      expect(h.api.sentTexts, <String>[sharedA]);
    });

    testWidgets('cancelling consent for a shared message transmits nothing',
        (tester) async {
      final h = await pumpSharingApp(tester, pending: intake(1, sharedA));

      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();
      await tapScrolled(
        tester,
        find.widgetWithText(OutlinedButton, he.consentCancelAction),
      );

      expect(currentPath(h.router), '/input');
      expect(fieldText(tester), sharedA);
      expect(h.api.sentBodies, isEmpty);
    });

    testWidgets('an over-long shared text cannot be submitted (FR-23.9)',
        (tester) async {
      // Not truncated, not silently dropped: shown in full with the existing
      // FR-002 error, so the user can see what arrived and trim it themselves.
      final long = textOfLength(maxText + 1);
      await pumpSharingApp(tester, pending: intake(1, long));

      expect(fieldText(tester), long);
      expect(
        find.text(he.inputErrorTooLong(maxText)),
        findsWidgets,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, he.inputContinueAction),
            )
            .onPressed,
        isNull,
      );
    });
  });

  group('the English copy exists for the notice too', () {
    test('both locales define it (Constitution V)', () {
      expect(AppLocalizationsEn().inputFromSharedAppNotice, isNotEmpty);
      expect(he.inputFromSharedAppNotice, isNotEmpty);
    });
  });
}
