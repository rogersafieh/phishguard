// Feature 007, T720: the evidence summary journey on a device, with the
// network stubbed.
//
// Hebrew runs the real app (`PhishGuardApp`, locale fixed to Hebrew, RTL).
// English runs the same router and screens with the English localisations,
// left to right, because the shipped app is Hebrew-only.
//
//   message → AI report → "See all the evidence" → run the link check with
//   its own consent → both sections done → recommendations → leave, and
//   nothing remains.
//
// Screenshots: with `--dart-define=EVIDENCE_SHOTS=true` the test prints
// `EVIDENCE_SHOT:<name>` at each view and holds it for a few seconds, so a
// host-side `adb exec-out screencap` can capture it. Off by default.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/home/home_screen.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

import '../test/support/harness.dart';
import '../test/widget/evidence/evidence_support.dart';

const bool kShots = bool.fromEnvironment('EVIDENCE_SHOTS');

/// A report with reasons that trigger the evidence-based recommendations.
Map<String, dynamic> reportJson() => validReportJson(
  reasons: <Map<String, dynamic>>[
    <String, dynamic>{
      'category': 'urgency',
      'text': 'ההודעה דורשת לפעול מיד, לפני שיש זמן לבדוק.',
    },
    <String, dynamic>{
      'category': 'credential_request',
      'text': 'ההודעה מבקשת להזין קוד שהתקבל.',
    },
    <String, dynamic>{
      'category': 'impersonation',
      'text': 'ההודעה מציגה את עצמה כהודעה מהבנק.',
    },
  ],
  recommendedActions: <String>['אל תזינו את הקוד בשום אתר.'],
  limitations: <String>['הניתוח מבוסס על הטקסט בלבד.'],
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> shot(WidgetTester tester, String name, {Finder? top}) async {
    if (!kShots) return;
    if (top != null) {
      await Scrollable.ensureVisible(tester.element(top), alignment: 0.02);
      await tester.pumpAndSettle();
    }
    debugPrint('EVIDENCE_SHOT:$name');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  Future<void> tapFinder(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> journey(
    WidgetTester tester,
    AppLocalizations l10n,
    String lang,
    FakeAnalysisApi ai,
    FakeUrlCheckApi link,
  ) async {
    // Home → input → consent → report (the existing FR-02 journey).
    // The button, not the title: in English they share their text.
    await tapFinder(
      tester,
      find.widgetWithText(AppPrimaryButton, l10n.homeStartAction),
    );
    await tester.enterText(find.byType(TextField), kMessage);
    await tester.pumpAndSettle();
    await tapFinder(tester, find.text(l10n.inputContinueAction));
    await tapFinder(tester, find.text(l10n.consentConfirmAction));
    expect(find.byType(RiskLevelBadge), findsOneWidget);
    expect(ai.sentTexts, <String>[kMessage]);

    // The report → "See all the evidence". Opening it sends nothing.
    await tapFinder(tester, find.byKey(const Key('evidence-open')));
    expect(find.text(l10n.evidenceTitle), findsOneWidget);
    expect(link.sentBodies, isEmpty);
    expect(
      inSection('aiAnalysis', find.text(l10n.evidenceStatusDone)),
      findsOneWidget,
    );
    expect(
      inSection('linkStructure', find.text(l10n.evidenceStatusNotPerformed)),
      findsOneWidget,
    );
    expect(find.byType(RiskLevelBadge), findsOneWidget);
    await shot(tester, '$lang-1-summary-top');
    await shot(
      tester,
      '$lang-2-ai-section',
      top: find.byKey(const ValueKey('evidence-section-aiAnalysis')),
    );
    await shot(
      tester,
      '$lang-3-link-not-performed',
      top: find.byKey(const ValueKey('evidence-section-linkStructure')),
    );

    // Run the link check: its own confirmation, only the address.
    await tapFinder(
      tester,
      find.byKey(const ValueKey('evidence-run-linkStructure')),
    );
    expect(find.text(l10n.linkRunTitle), findsOneWidget);
    expect(find.text('\u2068$kAddress\u2069'), findsOneWidget);
    expect(link.sentBodies, isEmpty, reason: 'nothing before confirm');
    await shot(tester, '$lang-4-link-consent');

    await tapFinder(tester, find.byKey(const Key('link-run-confirm')));
    expect(link.sentTexts, <String>[kAddress]);
    expect(
      inSection('linkStructure', find.text(l10n.evidenceStatusDone)),
      findsOneWidget,
    );
    // Still one level, still only in the AI section.
    expect(find.byType(RiskLevelBadge), findsOneWidget);
    expect(
      inSection('aiAnalysis', find.byType(RiskLevelBadge)),
      findsOneWidget,
    );
    await shot(tester, '$lang-5-both-done');
    await shot(
      tester,
      '$lang-6-link-section',
      top: find.byKey(const ValueKey('evidence-section-linkStructure')),
    );

    // Recommendations: verification first, each with its basis.
    final first = find.byKey(const ValueKey('evidence-recommendation-0'));
    expect(
      find.descendant(of: first, matching: find.text(l10n.evidenceRecVerify)),
      findsOneWidget,
    );
    expect(find.text(l10n.evidenceRecNeverShare), findsOneWidget);
    expect(find.text(l10n.evidenceRecDontOpen), findsOneWidget);
    await shot(tester, '$lang-7-recommendations', top: first);
    await shot(
      tester,
      '$lang-8-footer',
      top: find.text(l10n.evidenceNoneOfTheChecks),
    );

    // Leave: nothing remains.
    await tapFinder(tester, find.byKey(const Key('evidence-home')));
    expect(find.byType(HomeScreen), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    expect(container.read(analysisServiceProvider).requestId, isEmpty);
    expect(container.read(urlCheckServiceProvider).text, isNull);
    expect(container.read(inputControllerProvider).text, isEmpty);
  }

  testWidgets(
    'Hebrew (the shipped app): report → evidence → link run → leave',
    (tester) async {
      final ai = FakeAnalysisApi(response: reportJson());
      final link = FakeUrlCheckApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            analysisApiProvider.overrideWithValue(ai),
            urlCheckApiProvider.overrideWithValue(link),
            installTokenProvider.overrideWith((ref) async => 'a' * 40),
            connectivityServiceProvider.overrideWithValue(
              FakeConnectivityService(),
            ),
          ],
          child: PhishGuardApp(router: createAppRouter()),
        ),
      );
      await tester.pumpAndSettle();
      await journey(tester, l10nFor('he'), 'he', ai, link);
    },
  );

  testWidgets('English: the same journey, left to right', (tester) async {
    final ai = FakeAnalysisApi(response: reportJson());
    final link = FakeUrlCheckApi();
    await launchEvidence(tester, lang: 'en', ai: ai, link: link, surface: null);
    await journey(tester, l10nFor('en'), 'en', ai, link);
  });
}
