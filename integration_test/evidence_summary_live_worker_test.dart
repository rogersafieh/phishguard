// Feature 007, T721: "What the checks found" against a REAL locally running
// Cloudflare Worker with NO Anthropic API key, on the emulator.
//
// It proves the summary with real server output, in the deployment FR-24
// exists for: the link check runs for real, and the AI analysis is honestly
// unavailable (not configured) — no level, no retry, nothing passed to an AI
// provider.
//
// HOW TO RUN: as `link_check_live_worker_test.dart` (wrangler dev on 8787
// with an EMPTY `ANTHROPIC_API_KEY`), then
//   flutter test integration_test/evidence_summary_live_worker_test.dart \
//     -d emulator-5556 --dart-define=API_BASE_URL=http://10.0.2.2:8787
// Add `--dart-define=EVIDENCE_SHOTS=true` to pause for screenshots.
//
// SKIPPED when `API_BASE_URL` is not supplied.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/env/env.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../test/support/harness.dart';
import '../test/widget/evidence/evidence_support.dart' show inSection, kMessage;

const bool kShots = bool.fromEnvironment('EVIDENCE_SHOTS');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final AppLocalizations l10n = AppLocalizationsHe();
  final installToken = 'live7${DateTime.now().microsecondsSinceEpoch}'.padRight(
    40,
    'x',
  );

  Future<void> shot(WidgetTester tester, String name, {Finder? top}) async {
    if (!kShots) return;
    if (top != null) {
      await Scrollable.ensureVisible(tester.element(top), alignment: 0.02);
      await tester.pumpAndSettle();
    }
    debugPrint('EVIDENCE_SHOT:$name');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  testWidgets(
    'link check real, AI not configured: the summary says so honestly',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            // NOT overridden: either API client. Both requests are real.
            installTokenProvider.overrideWith((ref) async => installToken),
            connectivityServiceProvider.overrideWithValue(
              FakeConnectivityService(),
            ),
          ],
          child: PhishGuardApp(router: createAppRouter()),
        ),
      );
      await tester.pumpAndSettle();

      // "Check a link" with the user's own text.
      await tapScrolled(tester, find.text(l10n.homeCheckLinkAction));
      await tester.enterText(find.byType(TextField), kMessage);
      await tester.pumpAndSettle();
      await tapScrolled(tester, find.text(l10n.linkConsentConfirmAction));
      await tester.pumpAndSettle(const Duration(seconds: 10));
      expect(find.text('\u2068evil.ru\u2069'), findsWidgets);

      // The summary, from the findings.
      await tapScrolled(tester, find.byKey(const Key('evidence-open')));
      expect(find.text(l10n.evidenceTitle), findsOneWidget);
      expect(
        inSection('linkStructure', find.text(l10n.evidenceStatusDone)),
        findsOneWidget,
      );
      expect(
        inSection('linkStructure', find.text(l10n.evidenceSentLinkText)),
        findsOneWidget,
      );
      expect(
        inSection('aiAnalysis', find.text(l10n.evidenceStatusNotPerformed)),
        findsOneWidget,
      );
      await shot(tester, 'live-1-summary');
      await shot(
        tester,
        'live-2-link-section',
        top: find.byKey(const ValueKey('evidence-section-linkStructure')),
      );

      // Run the AI analysis from the summary: the server has no key.
      await tapScrolled(
        tester,
        find.byKey(const ValueKey('evidence-run-aiAnalysis')),
      );
      expect(find.text(l10n.consentTitle), findsOneWidget);
      await tapScrolled(tester, find.text(l10n.consentConfirmAction));
      await tester.pumpAndSettle(const Duration(seconds: 10));

      expect(
        inSection('aiAnalysis', find.text(l10n.evidenceStatusUnavailable)),
        findsOneWidget,
      );
      expect(
        inSection('aiAnalysis', find.text(l10n.evidenceAiNotConfigured)),
        findsOneWidget,
      );
      expect(find.byType(RiskLevelBadge), findsNothing);
      expect(
        find.byKey(const ValueKey('evidence-run-aiAnalysis')),
        findsNothing,
        reason: 'a server without a key answers the same way again',
      );
      // The link evidence is untouched by the AI failure.
      expect(
        inSection('linkStructure', find.text(l10n.evidenceStatusDone)),
        findsOneWidget,
      );
      await shot(tester, 'live-3-ai-unavailable');
      await shot(
        tester,
        'live-4-ai-section',
        top: find.byKey(const ValueKey('evidence-section-aiAnalysis')),
      );
      await shot(
        tester,
        'live-5-recommendations',
        top: find.byKey(const ValueKey('evidence-recommendation-0')),
      );
    },
    skip: !Env.isConfigured,
  );
}
