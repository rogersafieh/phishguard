// T069: the consent gate. This is the one screen in the app that can cause a
// network upload, so these tests are the primary evidence for FR-003 and
// Constitution II: nothing leaves the device without an explicit tap.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';

import '../support/harness.dart';

void main() {
  const pasted = 'דחוף! החבילה שלך ממתינה. אמת את פרטי התשלום בקישור.';

  Finder confirmButton() =>
      find.widgetWithText(FilledButton, he.consentConfirmAction);

  /// Walks input → consent with [text] typed, returning the router and api.
  Future<(GoRouter, FakeAnalysisApi)> reachConsent(
    WidgetTester tester, {
    String text = pasted,
    bool online = true,
  }) async {
    final api = FakeAnalysisApi();
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api, online: online),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    expect(currentPath(router), '/consent');
    return (router, api);
  }

  testWidgets('shows the exact text that will be uploaded', (tester) async {
    await reachConsent(tester);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, pasted);
  });

  testWidgets('shows the Hebrew redaction reminder (FR-003, T091)',
      (tester) async {
    await reachConsent(tester);

    expect(find.text(he.consentRedactionHint), findsOneWidget);
    // It must name the categories explicitly, not gesture at "sensitive data".
    expect(he.consentRedactionHint, contains('סיסמאות'));
    expect(he.consentRedactionHint, contains('אשראי'));
    expect(he.consentRedactionHint, contains('OTP'));
  });

  testWidgets('discloses where the text is sent', (tester) async {
    await reachConsent(tester);

    expect(find.text(he.consentServiceTargetLabel), findsOneWidget);
    expect(find.text(he.consentServiceTargetValue), findsOneWidget);
  });

  testWidgets('confirm is not pre-ticked and nothing is sent on arrival',
      (tester) async {
    final (_, api) = await reachConsent(tester);

    // No checkbox or switch is pre-set, and no consent exists yet: reaching
    // the screen is not consent, only tapping is.
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(api.sentBodies, isEmpty);
    expect(find.text(he.consentNothingSentYetNotice), findsOneWidget);
  });

  testWidgets('an explicit tap on confirm is what starts the upload',
      (tester) async {
    final (router, api) = await reachConsent(tester);
    expect(api.sentBodies, isEmpty);

    await tapScrolled(tester, confirmButton());

    expect(api.sentTexts, <String>[pasted]);
    expect(currentPath(router), '/report');
  });

  testWidgets('confirm transitions the analysis state to pending',
      (tester) async {
    // Gated so the in-flight state is observable: without it the fake resolves
    // in a single microtask and the attempt is already terminal by the first
    // pumped frame.
    final api = FakeAnalysisApi()..gate = Completer<void>();
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), pasted);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(confirmButton()),
    );
    expect(container.read(analysisServiceProvider).state, isA<IdleState>());

    await tester.ensureVisible(confirmButton());
    await tester.pumpAndSettle();
    await tester.tap(confirmButton());
    // One frame only: the attempt is pending before the fake API resolves.
    await tester.pump();

    expect(container.read(analysisServiceProvider).isPending, isTrue);
    expect(currentPath(router), '/report');
    // The user sees the progress state with a cancel action while it waits.
    expect(find.text(he.analysisProgressTitle), findsOneWidget);
    expect(find.text(he.analysisCancelAction), findsOneWidget);

    api.gate!.complete();
    await tester.pumpAndSettle();

    expect(container.read(analysisServiceProvider).state, isA<DoneState>());
  });

  testWidgets('cancel returns to input with the text preserved and sends '
      'nothing', (tester) async {
    final (router, api) = await reachConsent(tester);

    await tapScrolled(tester, find.text(he.consentCancelAction));

    expect(currentPath(router), '/input');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      pasted,
    );
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('every confirmation mints a fresh requestId', (tester) async {
    // FR-003 / M2: a decision is single-use, so two uploads can never share
    // a requestId even when the text is identical.
    final (router, api) = await reachConsent(tester);

    await tapScrolled(tester, confirmButton());
    final firstId = api.sentBodies.single['requestId'];

    // Back to the consent step for a second, independent confirmation.
    router.go('/input');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    await tapScrolled(tester, confirmButton());

    expect(api.sentBodies, hasLength(2));
    expect(api.sentBodies[1]['requestId'], isNot(firstId));
  });

  testWidgets('offline blocks confirmation and explains why (FR-015)',
      (tester) async {
    final (_, api) = await reachConsent(tester, online: false);

    expect(find.text(he.offlineConfirmBlocked), findsOneWidget);
    expect(
      tester.widget<FilledButton>(confirmButton()).onPressed,
      isNull,
      reason: 'confirm must be disabled while offline',
    );

    await tester.tap(confirmButton(), warnIfMissed: false);
    await tester.pumpAndSettle();

    // Nothing sent and nothing queued for a later automatic send.
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('confirm is disabled while an attempt is already in flight',
      (tester) async {
    // Regression guard: `start` is single-flight, so a second confirmation
    // would silently no-op and then show a report describing the PREVIOUSLY
    // consented text. The action must be disabled instead.
    final api = FakeAnalysisApi()..gate = Completer<void>();
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), pasted);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    await tester.ensureVisible(confirmButton());
    await tester.pumpAndSettle();
    await tester.tap(confirmButton());
    await tester.pump();

    // Walk back to the consent step while the request is still in flight.
    router.go('/consent');
    await tester.pump();

    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNull);
    await tester.tap(confirmButton(), warnIfMissed: false);
    await tester.pump();
    expect(api.sentBodies, hasLength(1));

    api.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('whitespace-only text cannot be confirmed', (tester) async {
    final (_, api) = await reachConsent(tester);

    await tester.enterText(find.byType(TextField), '    ');
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNull);
    await tester.tap(confirmButton(), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(api.sentBodies, isEmpty);
  });
}
