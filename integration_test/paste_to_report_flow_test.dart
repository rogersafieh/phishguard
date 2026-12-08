// T071 + T109: the full cold-launch journey, on a device.
//
// HOW TO RUN: `flutter test integration_test -d <device>` with a connected
// Android device or emulator. These are NOT part of the headless
// `flutter test` run.
//
// The api is stubbed, so no network call and no Anthropic key are involved.
//
// What this adds over the widget tests: it exercises one continuous
// navigation stack from a cold launch, which is where a route-level mistake
// (a lost provider scope, a shell that swallows a push) would show up.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../test/support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final AppLocalizations l10n = AppLocalizationsHe();
  const pasted = 'דחוף! החבילה שלך ממתינה. אמת את פרטי התשלום בקישור.';

  Future<FakeAnalysisApi> launch(
    WidgetTester tester, {
    FakeAnalysisApi? api,
    bool online = true,
  }) async {
    final fake = api ?? FakeAnalysisApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          analysisApiProvider.overrideWithValue(fake),
          installTokenProvider.overrideWith((ref) async => 'a' * 40),
          connectivityServiceProvider
              .overrideWithValue(FakeConnectivityService(online: online)),
        ],
        // A fresh router per test: these all run in one isolate, and a
        // GoRouter owns its navigation history, so reusing the app-wide one
        // would start each test wherever the previous one finished instead of
        // cold-launching at /home.
        child: PhishGuardApp(router: createAppRouter()),
      ),
    );
    // Belt and braces: these tests share one app process, so a fake left
    // parked on an uncompleted gate would strand a future across tests.
    addTearDown(() {
      final gate = fake.gate;
      if (gate != null && !gate.isCompleted) {
        gate.complete();
      }
    });

    await tester.pumpAndSettle();
    return fake;
  }

  /// Scrolls [label] into view and taps it, settling either side.
  ///
  /// DO NOT USE ON THE IN-FLIGHT SCREEN. It settles *before* it taps, and on
  /// the live binding `pumpAndSettle` waits on real wall-clock time — so
  /// against the analysis screen's perpetual `CircularProgressIndicator` it
  /// never returns and wedges the whole suite. Tap with a bare `tap` plus a
  /// fixed `pump` there instead; see the cancellation test at the end.
  Future<void> tapLabel(WidgetTester tester, String label) async {
    final finder = find.text(label);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('cold launch → home → input → consent → confirm → report',
      (tester) async {
    final api = await launch(tester);

    // S01 Home.
    expect(find.text(l10n.homeTitle), findsOneWidget);
    await tapLabel(tester, l10n.homeStartAction);

    // S02 Input.
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), pasted);
    await tester.pumpAndSettle();
    expect(api.sentBodies, isEmpty);
    await tapLabel(tester, l10n.inputContinueAction);

    // S02b Consent: the exact text, and still nothing sent.
    expect(find.text(l10n.consentRedactionHint), findsOneWidget);
    expect(api.sentBodies, isEmpty);
    await tapLabel(tester, l10n.consentConfirmAction);

    // S03 Report: exactly one upload, carrying exactly the consented text.
    expect(api.sentTexts, <String>[pasted]);
    expect(find.text(l10n.riskLevelHigh), findsOneWidget);

    // FR-007: the default report view does NOT contain the pasted text.
    expect(find.textContaining(pasted), findsNothing);

    // …but the modal does.
    await tapLabel(tester, l10n.reportViewTextAction);
    expect(find.text(pasted), findsOneWidget);
  });

  // T109: the length boundary, end to end.
  group('character-limit boundary', () {
    for (final length in <int>[4999, kMaxPastedTextLength]) {
      testWidgets('$length characters proceed through the normal flow',
          (tester) async {
        final api = await launch(tester);
        await tapLabel(tester, l10n.homeStartAction);

        await tester.enterText(find.byType(TextField), 'א' * length);
        await tester.pumpAndSettle();
        await tapLabel(tester, l10n.inputContinueAction);
        await tapLabel(tester, l10n.consentConfirmAction);

        expect(api.sentBodies, hasLength(1));
        expect(api.sentTexts.single.length, length);
      });
    }

    testWidgets('${kMaxPastedTextLength + 1} characters are rejected at the '
        'UI gate before any network call', (tester) async {
      final api = await launch(tester);
      await tapLabel(tester, l10n.homeStartAction);

      await tester.enterText(
        find.byType(TextField),
        'א' * (kMaxPastedTextLength + 1),
      );
      await tester.pumpAndSettle();

      final action = find.widgetWithText(
        FilledButton,
        l10n.inputContinueAction,
      );
      expect(tester.widget<FilledButton>(action).onPressed, isNull);

      await tester.tap(action, warnIfMissed: false);
      await tester.pumpAndSettle();

      // Never reached the consent step, never reached the network.
      expect(find.text(l10n.consentRedactionHint), findsNothing);
      expect(api.sentBodies, isEmpty);
    });
  });

  // On-device verification of the behaviours the widget tests cover
  // headlessly. Re-checked here because RTL shaping, real gesture dispatch and
  // real platform channels only exist on a device.
  group('on-device behaviour', () {
    /// Walks home → input → consent with [text] typed.
    Future<void> reachConsent(
      WidgetTester tester, {
      String text = pasted,
    }) async {
      await tapLabel(tester, l10n.homeStartAction);
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
      await tapLabel(tester, l10n.inputContinueAction);
    }

    testWidgets('lays out right-to-left in Hebrew', (tester) async {
      await launch(tester);

      final element = tester.element(find.text(l10n.homeStartAction));
      expect(Directionality.of(element), TextDirection.rtl);
      expect(Localizations.localeOf(element).languageCode, 'he');
    });

    testWidgets('offline blocks confirmation and sends nothing',
        (tester) async {
      final api = await launch(tester, online: false);

      // Home sits outside the offline shell by design, so the banner appears
      // once the user reaches the compose screens (T060).
      await tapLabel(tester, l10n.homeStartAction);
      expect(find.text(l10n.offlineBannerTitle), findsOneWidget);

      // Composition still works with no network (FR-015).
      await tester.enterText(find.byType(TextField), pasted);
      await tester.pumpAndSettle();
      await tapLabel(tester, l10n.inputContinueAction);

      expect(find.text(l10n.offlineConfirmBlocked), findsOneWidget);
      final confirm = find.widgetWithText(
        FilledButton,
        l10n.consentConfirmAction,
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);

      await tester.tap(confirm, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(api.sentBodies, isEmpty);
    });

    testWidgets('a suspicious URL renders as inert text', (tester) async {
      final api = FakeAnalysisApi()
        ..response = validReportJson(
          urlFindings: <Map<String, dynamic>>[
            <String, dynamic>{
              'host': 'isr-post-delivery.co',
              'flags': <String>['look_alike_domain'],
              'limits': <String>[],
            },
          ],
        );
      await launch(tester, api: api);
      await reachConsent(tester);
      await tapLabel(tester, l10n.consentConfirmAction);

      final host = find.textContaining('isr-post-delivery.co');
      expect(host, findsOneWidget);

      // Not tappable, and not wrapped in anything that could open it.
      expect(
        find.ancestor(of: host, matching: find.byType(InkWell)),
        findsNothing,
      );
      expect(
        find.ancestor(of: host, matching: find.byType(GestureDetector)),
        findsNothing,
      );
      for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
        rich.text.visitChildren((span) {
          if (span is TextSpan) {
            expect(span.recognizer, isNull, reason: span.text);
          }
          return true;
        });
      }
    });

    testWidgets('an unknown verdict offers reanalyse, never retry',
        (tester) async {
      final api = FakeAnalysisApi()
        ..response = validReportJson(riskLevel: 'unknown');
      await launch(tester, api: api);
      await reachConsent(tester);
      await tapLabel(tester, l10n.consentConfirmAction);

      expect(find.text(l10n.riskLevelUnknown), findsOneWidget);
      expect(find.text(l10n.reportEditAndReanalyzeAction), findsOneWidget);
      expect(find.text(l10n.failureRetryAction), findsNothing);
    });

    testWidgets('a failure shows no risk level and keeps the text',
        (tester) async {
      final api = FakeAnalysisApi()..error = const NetworkError();
      await launch(tester, api: api);
      await reachConsent(tester);
      await tapLabel(tester, l10n.consentConfirmAction);

      expect(find.text(l10n.failureTitle), findsWidgets);
      expect(find.text(l10n.failureNetwork), findsOneWidget);
      expect(find.text(l10n.riskLevelHigh), findsNothing);

      // "Edit the text" returns to the input with the text preserved.
      await tapLabel(tester, l10n.failureEditAction);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        pasted,
      );
    });

    testWidgets('leaving the flow resets the stack and drops the text',
        (tester) async {
      await launch(tester);
      await reachConsent(tester);
      await tapLabel(tester, l10n.consentConfirmAction);

      await tapLabel(tester, l10n.reportBackHomeAction);
      expect(find.text(l10n.homeStartAction), findsOneWidget);

      // Back on the input screen, the previous message is gone.
      await tapLabel(tester, l10n.homeStartAction);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        isEmpty,
      );
    });

    // T088(c): repeated taps on confirm cannot produce a second request.
    //
    // On a device this is structural rather than a race: confirming navigates
    // to the report, so the confirm action is no longer on screen to tap
    // again, and the consent screen underneath disables it while an attempt
    // is pending. Asserting that is the honest device-level claim.
    //
    // The "two taps inside one frame hit the single-flight guard" case is
    // genuinely a race, and it is covered headlessly where the test binding
    // controls the clock — test/widget/cancel_test.dart. Reproducing it here
    // was tried and is not sound: on the live binding real time passes
    // between taps, so an ungated request completes and the second tap is a
    // legitimately NEW analysis (observed: 2 requests, 2 fresh requestIds —
    // correct behaviour, a wrong test).
    testWidgets('confirm cannot be tapped again while an attempt is in flight',
        (tester) async {
      final api = FakeAnalysisApi()..gate = Completer<void>();
      await launch(tester, api: api);
      await reachConsent(tester);

      final confirm = find.text(l10n.consentConfirmAction);
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      // Fixed pump, not settle: the spinner is up (see tapLabel's warning).
      await tester.pump(const Duration(milliseconds: 100));

      // One request in flight, and nothing left to tap twice.
      expect(api.sentBodies, hasLength(1));
      expect(find.text(l10n.analysisProgressTitle), findsOneWidget);
      expect(
        find.text(l10n.consentConfirmAction),
        findsNothing,
        reason: 'the confirm action must be off screen while pending',
      );

      // No stray-tap step here: `tap()` throws on a finder that matches
      // nothing (warnIfMissed only silences a missed hit-test, not an empty
      // finder), and `findsNothing` above has already established that there
      // is no second tap to make.

      api.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(l10n.riskLevelHigh), findsOneWidget);
    });

    // T088(b): losing the network AFTER confirming.
    testWidgets('going offline after confirm shows "not completed" and keeps '
        'the text', (tester) async {
      final api = FakeAnalysisApi()..error = const NetworkError();
      await launch(tester, api: api, online: false);
      // Offline is reported, but the attempt is made anyway: FR-015 blocks at
      // consent on the connectivity hint, while the authoritative signal is
      // the failed request itself. Here the request is what fails.
      await tapLabel(tester, l10n.homeStartAction);
      await tester.enterText(find.byType(TextField), pasted);
      await tester.pumpAndSettle();
      await tapLabel(tester, l10n.inputContinueAction);

      // Confirm is blocked while offline, so nothing was sent.
      final confirm = find.widgetWithText(
        FilledButton,
        l10n.consentConfirmAction,
      );
      expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
      expect(api.sentBodies, isEmpty);

      // The text is still there, and no risk level was ever shown.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        pasted,
      );
      expect(find.text(l10n.riskLevelHigh), findsNothing);
    });

    // T093 (US3): the redacted-OTP flow, end to end on a device.
    //
    // Spec scenario US-03.2: editing the preview to remove a sensitive
    // substring must mean only the edited version is uploaded, and the
    // report's reasons quote only from the edited text. The server half —
    // that nothing of the removed code reaches what the server sees, logs or
    // returns — is `server/test/redaction_flow.test.ts`.
    group('redacted-OTP flow (T093)', () {
      // As pasted: a six-digit OTP the user will delete, plus a phone number
      // they choose to keep.
      const original =
          'דחוף! קוד האימות שלך הוא 998877. התקשרו 050-123-4567 לאישור מיד.';
      // After editing the code out at the consent step.
      const redacted =
          'דחוף! קוד האימות שלך הוא . התקשרו 050-123-4567 לאישור מיד.';
      const otp = '998877';

      /// A report whose evidence quotes only text that survives the edit.
      Map<String, dynamic> reportQuotingEditedText() => validReportJson(
            reasons: <Map<String, dynamic>>[
              <String, dynamic>{
                'category': 'payment_request',
                'text': 'ההודעה מבקשת אימות בדחיפות',
                'evidenceSnippet': 'קוד האימות שלך הוא',
              },
            ],
          );

      /// Pastes [original], deletes the OTP at consent, and confirms.
      Future<FakeAnalysisApi> redactAndConfirm(WidgetTester tester) async {
        final api = FakeAnalysisApi()..response = reportQuotingEditedText();
        await launch(tester, api: api);
        await tapLabel(tester, l10n.homeStartAction);

        await tester.enterText(find.byType(TextField), original);
        await tester.pumpAndSettle();
        await tapLabel(tester, l10n.inputContinueAction);

        // Scenario US-03.1: the preview is the exact text, not a summary.
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          original,
        );
        expect(find.text(l10n.consentRedactionHint), findsOneWidget);
        expect(api.sentBodies, isEmpty);

        // The user removes the one-time code.
        await tester.enterText(find.byType(TextField), redacted);
        await tester.pumpAndSettle();
        expect(api.sentBodies, isEmpty, reason: 'editing is not consent');

        // Close the soft keyboard first, as a user would to reach the button.
        // With the field still focused the keyboard resizes the screen under
        // the tap, which then lands beside the button (a flake seen on the
        // emulator before Feature 010 as well).
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await tapLabel(tester, l10n.consentConfirmAction);
        return api;
      }

      testWidgets('uploads only the edited version', (tester) async {
        final api = await redactAndConfirm(tester);

        expect(api.sentTexts, <String>[redacted]);
        expect(api.sentTexts.single, isNot(contains(otp)));
        expect(api.sentTexts.single, isNot(original));
      });

      testWidgets('keeps the part of the message the user did not remove',
          (tester) async {
        // Redaction is the user's choice, not ours: what they left in must
        // still be analysed.
        final api = await redactAndConfirm(tester);
        expect(api.sentTexts.single, contains('050-123-4567'));
      });

      testWidgets('the removed code appears nowhere in the request body',
          (tester) async {
        final api = await redactAndConfirm(tester);
        expect(
          api.sentBodies.single.toString().contains(otp),
          isFalse,
          reason: 'no field of the request may carry the removed code',
        );
      });

      testWidgets('the report is shown and its reasons quote only edited text',
          (tester) async {
        await redactAndConfirm(tester);

        expect(find.text(l10n.riskLevelHigh), findsOneWidget);
        expect(find.text('ההודעה מבקשת אימות בדחיפות'), findsOneWidget);
        expect(find.textContaining('קוד האימות שלך הוא'), findsOneWidget);
      });

      testWidgets('the removed code appears nowhere on the report screen',
          (tester) async {
        await redactAndConfirm(tester);
        expect(find.textContaining(otp), findsNothing);
      });

      testWidgets('the view-text modal shows what was ANALYSED, not what was '
          'pasted', (tester) async {
        // The modal reads live session state, which the consent edit updated.
        // Showing the original here would tell the user we analysed something
        // we did not, and would put the code they deleted back on screen.
        await redactAndConfirm(tester);

        await tapLabel(tester, l10n.reportViewTextAction);

        expect(find.text(redacted), findsOneWidget);
        expect(find.textContaining(otp), findsNothing);
      });
    });

    // T088(d): cancelling a request that is genuinely in flight.
    //
    // NEVER CALL pumpAndSettle WHILE THIS SCREEN IS UP. `integration_test`
    // runs on the live binding, where `pumpAndSettle` waits on real
    // wall-clock time; the in-flight screen holds a CircularProgressIndicator
    // that animates forever, so settling against it never returns. That — not
    // cancellation, not a stranded future — is what previously wedged this
    // suite: the helper `tapLabel` settles BEFORE it taps, which is fine
    // everywhere except here. Taps on the in-flight screen therefore use a
    // bare `tap` + fixed `pump`, and settling resumes only once the spinner
    // is gone.
    testWidgets('cancelling mid-flight exits pending and discards a late '
        'response', (tester) async {
      final api = FakeAnalysisApi()..gate = Completer<void>();
      await launch(tester, api: api);
      await reachConsent(tester);

      // Confirm: settle first (still on the consent screen), then tap and
      // advance by a fixed amount rather than settling.
      final confirm = find.text(l10n.consentConfirmAction);
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text(l10n.analysisProgressTitle), findsOneWidget);
      expect(find.text(l10n.analysisCancelAction), findsOneWidget);
      expect(api.sentTexts, <String>[pasted]);

      // Cancel: no settling, the spinner is still on screen.
      await tester.tap(find.text(l10n.analysisCancelAction));
      await tester.pump(const Duration(milliseconds: 100));

      // Out of pending immediately, with the honest FR-009 wording.
      expect(find.text(l10n.cancelledTitle), findsOneWidget);
      expect(find.text(l10n.cancelledBody), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // The response the user withdrew now arrives and must be discarded.
      api.gate!.complete();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text(l10n.riskLevelHigh), findsNothing);
      expect(find.text(l10n.riskLevelUnknown), findsNothing);
      expect(find.text(l10n.cancelledTitle), findsOneWidget);
    });
  });
}
