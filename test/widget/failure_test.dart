// T087: every recoverable failure renders the "analysis not completed" state
// (FR-010) — never a risk level — with the correct Hebrew wording and both
// recovery actions.
//
// The point of FR-010 is that a failed attempt must not look like a verdict.
// So each case asserts the positive wording AND the absence of all four risk
// words, because "no risk level" is the guarantee that protects the user.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/features/report/report_controller.dart';
import 'package:phishguard/features/report/report_screen.dart';

import '../support/harness.dart';

void main() {
  Future<void> pumpFailure(WidgetTester tester, AppError error) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportStateOverrides(ReportFailure(error)),
    );
  }

  /// The four risk words. None may appear on a failed attempt.
  final riskWords = <String>[
    he.riskLevelLow,
    he.riskLevelMedium,
    he.riskLevelHigh,
    he.riskLevelUnknown,
  ];

  // The variants FR-010 names, plus the rate-limit case from FR-014.
  final cases = <String, (AppError, String)>{
    'Network': (const NetworkError(), he.failureNetwork),
    'Timeout': (const TimeoutError(), he.failureTimeout),
    'SchemaInvalid': (const SchemaInvalidError(), he.failureSchemaInvalid),
    'Internal': (const InternalError(), he.failureInternal),
    'RateLimited': (const RateLimitedError(), he.failureRateLimited),
    'Refused': (const RefusedError(), he.failureRefused),
    'Unauthorized': (const UnauthorizedError(), he.failureUnauthorized),
    'BadRequest': (const BadRequestError(), he.failureBadRequest),
    'Upstream': (const UpstreamError(), he.failureUpstream),
    'NotConfigured': (const NotConfiguredError(), he.failureNotConfigured),
  };

  for (final entry in cases.entries) {
    final (error, expectedWording) = entry.value;

    group(entry.key, () {
      testWidgets('renders the "analysis not completed" state', (tester) async {
        await pumpFailure(tester, error);

        // Said once, as the body's heading; the app bar keeps the screen's
        // name (Feature 010).
        expect(find.text(he.failureTitle), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.text(he.reportTitle),
          ),
          findsOneWidget,
        );
        expect(find.text(expectedWording), findsOneWidget);
      });

      testWidgets('shows NO risk level', (tester) async {
        await pumpFailure(tester, error);

        for (final word in riskWords) {
          expect(find.text(word), findsNothing, reason: word);
        }
        expect(find.text(he.failureNoRiskLevelNotice), findsOneWidget);
      });

      testWidgets('offers retry analysis and edit input', (tester) async {
        await pumpFailure(tester, error);

        expect(find.text(he.failureRetryAction), findsOneWidget);
        expect(find.text(he.failureEditAction), findsOneWidget);
      });

      testWidgets('never shows the unknown-verdict reanalyse action',
          (tester) async {
        // "edit input and analyse again" belongs to a successful `unknown`
        // report; mixing the two would misrepresent a failure as a verdict.
        await pumpFailure(tester, error);
        expect(find.text(he.reportEditAndReanalyzeAction), findsNothing);
      });
    });
  }

  group('wording is distinct per cause', () {
    testWidgets('each variant produces its own explanation', (tester) async {
      // A single generic message would leave the user unable to tell "no
      // network" from "the service misbehaved", which changes what they do.
      final rendered = <String>{};
      for (final entry in cases.entries) {
        await pumpFailure(tester, entry.value.$1);
        final texts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? '')
            .where((value) => value.isNotEmpty)
            .toList();
        rendered.add(entry.value.$2);
        expect(
          texts,
          contains(entry.value.$2),
          reason: '${entry.key} should explain itself',
        );
      }
      // One distinct string per cause.
      expect(rendered, hasLength(cases.length));
    });

    testWidgets('an upstream failure is not reported as an internal one',
        (tester) async {
      // The bug this guards: UPSTREAM_ERROR used to fall through to
      // InternalError, so a failed model call read as "something failed on
      // the service side" and pointed debugging at the wrong layer.
      await pumpFailure(tester, const UpstreamError());

      expect(find.text(he.failureUpstream), findsOneWidget);
      expect(find.text(he.failureInternal), findsNothing);
    });

    testWidgets('a misconfigured service says so, and says nothing was sent',
        (tester) async {
      await pumpFailure(tester, const NotConfiguredError());

      expect(find.text(he.failureNotConfigured), findsOneWidget);
      expect(find.text(he.failureInternal), findsNothing);
      // The claim must be true: the proxy rejects before contacting a model.
      expect(he.failureNotConfigured, contains('לא הועברה'));
    });
  });

  group('rate-limit wait formatting (FR-014)', () {
    testWidgets('states the wait in whole minutes when the server supplies it',
        (tester) async {
      await pumpFailure(
        tester,
        const RateLimitedError(retryAfter: Duration(minutes: 7)),
      );
      expect(find.text(he.failureRateLimitedWithWait(7)), findsOneWidget);
    });

    testWidgets('rounds a part-minute UP so the wait is never "0 minutes"',
        (tester) async {
      await pumpFailure(
        tester,
        const RateLimitedError(retryAfter: Duration(seconds: 20)),
      );
      expect(find.text(he.failureRateLimitedWithWait(1)), findsOneWidget);
    });

    testWidgets('rounds 61 seconds up to 2 minutes', (tester) async {
      await pumpFailure(
        tester,
        const RateLimitedError(retryAfter: Duration(seconds: 61)),
      );
      expect(find.text(he.failureRateLimitedWithWait(2)), findsOneWidget);
    });

    testWidgets('falls back to the generic message with no hint',
        (tester) async {
      await pumpFailure(tester, const RateLimitedError());
      expect(find.text(he.failureRateLimited), findsOneWidget);
    });
  });

  group('recovery preserves the input (FR-010)', () {
    const typed = 'דחוף! אמתו את פרטי התשלום בקישור.';

    testWidgets('retry returns to consent with the text intact',
        (tester) async {
      // Retry deliberately goes back through consent: the previous decision is
      // single-use, so a new upload needs fresh explicit confirmation.
      final api = FakeAnalysisApi()..error = const NetworkError();
      final router = await pumpApp(
        tester,
        overrides: offlineSafeOverrides(api: api),
        initialLocation: '/input',
      );

      await tester.enterText(find.byType(TextField), typed);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();
      await tapScrolled(
        tester,
        find.widgetWithText(FilledButton, he.consentConfirmAction),
      );

      expect(find.text(he.failureNetwork), findsOneWidget);
      expect(api.sentTexts, <String>[typed]);

      await tapScrolled(
        tester,
        find.widgetWithText(FilledButton, he.failureRetryAction),
      );

      expect(currentPath(router), '/consent');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        typed,
      );
      // Still exactly one upload: retry did not re-send on its own.
      expect(api.sentBodies, hasLength(1));
    });

    testWidgets('edit input returns to the field with the text intact',
        (tester) async {
      final api = FakeAnalysisApi()..error = const TimeoutError();
      final router = await pumpApp(
        tester,
        overrides: offlineSafeOverrides(api: api),
        initialLocation: '/input',
      );

      await tester.enterText(find.byType(TextField), typed);
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(FilledButton, he.inputContinueAction),
      );
      await tester.pumpAndSettle();
      await tapScrolled(
        tester,
        find.widgetWithText(FilledButton, he.consentConfirmAction),
      );
      expect(find.text(he.failureTimeout), findsOneWidget);

      await tapScrolled(
        tester,
        find.widgetWithText(OutlinedButton, he.failureEditAction),
      );

      expect(currentPath(router), '/input');
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller?.text,
        typed,
      );
    });

    testWidgets('says that retrying still needs explicit consent',
        (tester) async {
      await pumpFailure(tester, const NetworkError());
      expect(find.text(he.failureRetryNeedsConsentNotice), findsOneWidget);
    });
  });
}
