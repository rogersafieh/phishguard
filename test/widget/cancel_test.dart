// T086: cancelling mid-flight (FR-009).
//
// Three guarantees, each one a thing that would hurt a user if it broke:
//  - the UI leaves `pending` IMMEDIATELY, so cancel feels like cancel;
//  - the wording is honest — it must not claim the upstream call stopped, that
//    the service got the cancel within any deadline, or that the message was
//    never processed;
//  - a late response is DISCARDED, never shown as a report. A verdict
//    appearing after the user cancelled would be both confusing and a claim
//    about data they tried to withdraw.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';

import '../support/harness.dart';

void main() {
  const pasted = 'דחוף! החבילה שלך ממתינה. אמת את פרטי התשלום.';

  /// Walks input → consent → confirm with a GATED api, leaving the attempt
  /// genuinely in flight, and returns the api plus the provider container.
  Future<(FakeAnalysisApi, ProviderContainer)> startAndHold(
    WidgetTester tester,
  ) async {
    final api = FakeAnalysisApi()..gate = Completer<void>();
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );

    await tester.enterText(find.byType(TextField), pasted);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();

    final confirm = find.widgetWithText(
      FilledButton,
      he.consentConfirmAction,
    );
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(confirm));
    await tester.tap(confirm);
    // One frame only: settling would spin on the progress indicator.
    await tester.pump();

    return (api, container);
  }

  /// Taps the cancel action without settling (the spinner is still running).
  Future<void> tapCancel(WidgetTester tester) async {
    await tester.tap(find.text(he.analysisCancelAction));
    await tester.pump();
  }

  testWidgets('the in-flight state offers a cancel action', (tester) async {
    final (api, container) = await startAndHold(tester);

    expect(container.read(analysisServiceProvider).isPending, isTrue);
    expect(find.text(he.analysisProgressTitle), findsOneWidget);
    expect(find.text(he.analysisCancelAction), findsOneWidget);
    expect(api.sentTexts, <String>[pasted]);

    api.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cancel leaves pending immediately', (tester) async {
    final (api, container) = await startAndHold(tester);
    expect(container.read(analysisServiceProvider).isPending, isTrue);

    await tapCancel(tester);

    // Immediately, on the very next frame — not after the request resolves.
    expect(container.read(analysisServiceProvider).isPending, isFalse);
    expect(
      container.read(analysisServiceProvider).state,
      isA<CancelledState>(),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);

    api.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cancel shows the Hebrew confirmation', (tester) async {
    final (api, _) = await startAndHold(tester);

    await tapCancel(tester);

    expect(find.text(he.cancelledTitle), findsOneWidget);
    expect(find.text(he.cancelledBody), findsOneWidget);

    api.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('the cancel wording makes no false guarantees (FR-009)',
      (tester) async {
    final (api, _) = await startAndHold(tester);
    await tapCancel(tester);

    final body = he.cancelledBody;
    // It must say plainly that we cannot promise the processing stopped.
    expect(body, contains('איננו יכולים להבטיח'));
    // And it must not claim a guaranteed stop, a receipt deadline, or that
    // the message was never processed.
    for (final forbidden in <String>[
      'נעצר בוודאות',
      'מובטח',
      'ההודעה לא עובדה',
      'לא נשלחה לעיבוד',
    ]) {
      expect(body.contains(forbidden), isFalse, reason: forbidden);
    }

    api.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a late success is DISCARDED, never shown as a report',
      (tester) async {
    final (api, container) = await startAndHold(tester);
    await tapCancel(tester);

    // The response the user tried to withdraw now arrives.
    api.gate!.complete();
    await tester.pumpAndSettle();

    expect(
      container.read(analysisServiceProvider).state,
      isA<CancelledState>(),
      reason: 'a late response must not overwrite the cancelled state',
    );
    expect(find.text(he.riskLevelHigh), findsNothing);
    expect(find.text(he.riskLevelLow), findsNothing);
    expect(find.text(he.riskLevelMedium), findsNothing);
    expect(find.text(he.riskLevelUnknown), findsNothing);
    expect(find.text(he.cancelledTitle), findsOneWidget);
  });

  testWidgets('a late FAILURE is discarded too', (tester) async {
    // Cancelling then seeing "analysis not completed" would be just as wrong:
    // the user already knows what happened.
    final api = FakeAnalysisApi()
      ..gate = Completer<void>()
      ..error = const TimeoutError();
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), pasted);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    final confirm =
        find.widgetWithText(FilledButton, he.consentConfirmAction);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(tester.element(confirm));
    await tester.tap(confirm);
    await tester.pump();

    await tapCancel(tester);
    api.gate!.complete();
    await tester.pumpAndSettle();

    expect(
      container.read(analysisServiceProvider).state,
      isA<CancelledState>(),
    );
    expect(find.text(he.failureTimeout), findsNothing);
  });

  testWidgets('cancel closes the HTTP connection via the CancelToken',
      (tester) async {
    // FR-009: the connection close IS the cancellation signal to the Worker,
    // so the token must actually be cancelled, not merely dropped.
    final (api, container) = await startAndHold(tester);
    final token = container.read(analysisServiceProvider).cancelToken;
    expect(token, isNotNull);
    expect(token!.isCancelled, isFalse);

    await tapCancel(tester);

    expect(
      token.isCancelled,
      isTrue,
      reason: 'cancelling must close the connection to the Worker',
    );

    api.gate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('cancelling offers recovery that preserves the text',
      (tester) async {
    final (api, _) = await startAndHold(tester);
    await tapCancel(tester);
    api.gate!.complete();
    await tester.pumpAndSettle();

    await tapScrolled(
      tester,
      find.widgetWithText(FilledButton, he.failureEditAction),
    );

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      pasted,
    );
  });

  testWidgets('a second analysis after cancelling needs fresh consent',
      (tester) async {
    final (api, _) = await startAndHold(tester);
    await tapCancel(tester);
    api.gate!.complete();
    await tester.pumpAndSettle();

    // Back to the field, then forward again through the consent gate.
    await tapScrolled(
      tester,
      find.widgetWithText(FilledButton, he.failureEditAction),
    );
    api.gate = null; // let the next attempt complete
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    await tapScrolled(
      tester,
      find.widgetWithText(FilledButton, he.consentConfirmAction),
    );

    // Two uploads, each with its own freshly minted requestId.
    expect(api.sentBodies, hasLength(2));
    expect(
      api.sentBodies[1]['requestId'],
      isNot(api.sentBodies[0]['requestId']),
    );
  });

  group('single-flight (T081, FR-009)', () {
    testWidgets('double-tapping confirm produces ONE request', (tester) async {
      final api = FakeAnalysisApi()..gate = Completer<void>();
      await pumpApp(
        tester,
        overrides: offlineSafeOverrides(api: api),
        initialLocation: '/input',
      );
      await tester.enterText(find.byType(TextField), pasted);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();

      final confirm =
          find.widgetWithText(FilledButton, he.consentConfirmAction);
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();

      // Two taps in the same frame, before any rebuild can disable the button.
      await tester.tap(confirm);
      await tester.tap(confirm, warnIfMissed: false);
      await tester.pump();

      expect(api.sentBodies, hasLength(1));

      api.gate!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('cancel during a pending attempt is itself idempotent',
        (tester) async {
      final (api, container) = await startAndHold(tester);

      await tapCancel(tester);
      final first = container.read(analysisServiceProvider);
      // A second cancel (e.g. a stray tap) must not disturb the state.
      container.read(analysisServiceProvider.notifier).cancel();
      await tester.pump();

      expect(
        container.read(analysisServiceProvider).endedAt,
        first.endedAt,
        reason: 'cancel on a terminal attempt is a no-op',
      );

      api.gate!.complete();
      await tester.pumpAndSettle();
    });
  });
}
