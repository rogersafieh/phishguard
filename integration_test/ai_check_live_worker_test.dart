// Dense device steps: one action per line is easier to review than wrapped.
// ignore_for_file: lines_longer_than_80_chars

// Feature 010, T1016: the AI check (FR-02) and the link check (FR-24) end to
// end against the REAL local Worker, with the real app, router, API clients,
// error mapping and the Android network policy. Nothing here is a Dart fake:
// the requests leave the app, cross `adb reverse` to the host's loopback, run
// through the production router (auth, validation, configuration check,
// install and IP limiters, cost ceiling, Claude provider with its per-model
// settings and refusal retry, response validation and stamping) and come back.
//
// The ONE stand-in is upstream of the Worker: staging/ai-stub/anthropic_stub.mjs
// answers in place of api.anthropic.com, with fixed synthetic answers that say
// so ("תשובת דמה מקומית" / "Local stand-in answer"), in the language the
// Worker asks for: the app's language (Feature 010). No account, no key,
// nothing billable.
//
// HOW TO RUN (from the repository root; see specs/010-beta-readiness/quickstart.md)
//   node server/staging/ai-stub/anthropic_stub.mjs 8790
//   (cd server && npx wrangler dev -c staging/ai-stub/wrangler.toml --env-file staging/ai-stub/empty.env --local)
//   adb -s emulator-5556 reverse tcp:8787 tcp:8787
//   flutter test integration_test/ai_check_live_worker_test.dart -d emulator-5556 \
//     --dart-define=API_BASE_URL=http://127.0.0.1:8787
// Add `--dart-define=LIVE_SHOTS=true` to print `LIVE_SHOT:<name>` and hold.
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
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/harness.dart';
import '../test/widget/evidence/evidence_support.dart' show inSection;

const bool kShots = bool.fromEnvironment('LIVE_SHOTS');

/// The stand-in's label in each answer language: its answers can never pass
/// for a model's.
const Map<String, String> kStandInLabel = <String, String>{
  'he': 'תשובת דמה מקומית',
  'en': 'Local stand-in answer',
};

const Map<String, String> kMessages = <String, String>{
  'he': 'בנק הפועלים: החשבון שלך ייחסם היום. לאימות ולתשלום דחוף: https://bankhapoalim.co.il.secure-login.example/verify',
  'en': 'Your bank: your account will be blocked today. Verify and pay urgently: https://bankhapoalim.co.il.secure-login.example/verify',
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  var runs = 0;

  /// A fresh install token per test, so no test starts inside another's
  /// rate-limit window (10 checks in 10 minutes per install).
  String freshToken() => 'live10${DateTime.now().microsecondsSinceEpoch}${runs++}'.padRight(40, 'x');

  Future<void> shot(String name) async {
    if (!kShots) return;
    debugPrint('LIVE_SHOT:$name');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  Future<void> launch(WidgetTester tester, String language) async {
    SharedPreferences.setMockInitialValues(<String, Object>{uiLanguageKey: language});
    final preferences = await SharedPreferences.getInstance();
    final token = freshToken();
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          // NOT overridden: the API clients. Every request below is real.
          installTokenProvider.overrideWith((ref) async => token),
          connectivityServiceProvider.overrideWithValue(FakeConnectivityService()),
          languagePreferenceStoreProvider.overrideWithValue(LanguagePreferenceStore(preferences)),
        ],
        child: PhishGuardApp(router: createAppRouter()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Home → message → consent → sent. Waits for the real round trip.
  Future<void> checkMessage(WidgetTester tester, AppLocalizations l10n, String text, {String? shotPrefix}) async {
    await tapScrolled(tester, find.text(l10n.homeStartAction));
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
    await tapScrolled(tester, find.text(l10n.inputContinueAction));
    if (shotPrefix != null) await shot('$shotPrefix-consent');
    final confirm = find.text(l10n.consentConfirmAction);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    // Not pumpAndSettle: the progress indicator never settles.
    for (var i = 0; i < 40 && find.byType(RiskLevelBadge).evaluate().isEmpty && find.text(l10n.failureTitle).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
  }

  for (final language in <String>['he', 'en']) {
    final l10n = language == 'he' ? AppLocalizationsHe() : AppLocalizationsEn() as AppLocalizations;

    testWidgets('$language: AI check and link check through the real Worker, then the summary', (tester) async {
      await launch(tester, language);
      await shot('$language-01-home');
      await checkMessage(tester, l10n, kMessages[language]!, shotPrefix: '$language-02');

      // The report: a level from the Worker, the stand-in's label visible,
      // in the app's language only.
      expect(find.text(l10n.riskLevelHigh), findsOneWidget);
      expect(find.textContaining(kStandInLabel[language]!), findsWidgets);
      expect(find.textContaining(kStandInLabel[language == 'he' ? 'en' : 'he']!), findsNothing);
      expect(find.textContaining(kMessages[language]!), findsNothing, reason: 'the report never repeats the message');
      await shot('$language-03-report');

      // "What the checks found": the AI section done; then the real link run.
      await tapScrolled(tester, find.byKey(const Key('evidence-open')));
      expect(find.text(l10n.evidenceTitle), findsOneWidget);
      expect(inSection('aiAnalysis', find.text(l10n.evidenceStatusDone)), findsOneWidget);
      await shot('$language-04-summary');
      await tapScrolled(tester, find.byKey(const ValueKey('evidence-run-linkStructure')));
      expect(find.text(l10n.linkRunTitle), findsWidgets);
      await shot('$language-05-link-consent');
      await tapScrolled(tester, find.byKey(const Key('link-run-confirm')));
      await tester.pumpAndSettle(const Duration(seconds: 10));
      expect(inSection('linkStructure', find.text(l10n.evidenceStatusDone)), findsOneWidget);
      expect(inSection('aiAnalysis', find.text(l10n.evidenceStatusDone)), findsOneWidget);
      await Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('evidence-section-linkStructure'))), alignment: 0.02);
      await tester.pumpAndSettle();
      await shot('$language-06-summary-both');
    }, skip: !Env.isConfigured);
  }

  final he = AppLocalizationsHe();

  // Feature 010, T1041: the answer follows the app's language, not the
  // message's.
  testWidgets('English app, Hebrew message: the answer is in English', (tester) async {
    await launch(tester, 'en');
    await checkMessage(tester, AppLocalizationsEn(), kMessages['he']!);
    expect(find.textContaining(kStandInLabel['en']!), findsWidgets);
    expect(find.textContaining(kStandInLabel['he']!), findsNothing);
    await shot('en-08-hebrew-message-english-answer');
  }, skip: !Env.isConfigured);

  testWidgets('Hebrew app, English message: the answer is in Hebrew', (tester) async {
    await launch(tester, 'he');
    await checkMessage(tester, he, kMessages['en']!);
    expect(find.textContaining(kStandInLabel['he']!), findsWidgets);
    expect(find.textContaining(kStandInLabel['en']!), findsNothing);
    await shot('he-11-english-message-hebrew-answer');
  }, skip: !Env.isConfigured);

  testWidgets('the primary model refuses: the fallback answers with a level', (tester) async {
    await launch(tester, 'he');
    await checkMessage(tester, he, 'שלום, נפגשים מחר בעשר? STUB_REFUSE_PRIMARY');
    expect(find.byType(RiskLevelBadge), findsOneWidget);
    expect(find.text(he.failureTitle), findsNothing);
    await shot('he-07-fallback-report');
  }, skip: !Env.isConfigured);

  testWidgets('every attempt refuses: "unknown", never a guessed level', (tester) async {
    await launch(tester, 'he');
    await checkMessage(tester, he, 'הודעה לבדיקה STUB_REFUSE_ALL');
    expect(find.text(he.riskLevelUnknown), findsOneWidget);
    for (final level in <String>[he.riskLevelLow, he.riskLevelMedium, he.riskLevelHigh]) {
      expect(find.text(level), findsNothing);
    }
    await shot('he-08-unknown');
  }, skip: !Env.isConfigured);

  testWidgets('an answer that breaks the schema shows no level', (tester) async {
    await launch(tester, 'he');
    await checkMessage(tester, he, 'הודעה לבדיקה STUB_INVALID');
    expect(find.text(he.failureSchemaInvalid), findsOneWidget);
    expect(find.byType(RiskLevelBadge), findsNothing);
    await shot('he-09-schema-invalid');
  }, skip: !Env.isConfigured);

  testWidgets('the provider fails: an honest failure, no level', (tester) async {
    await launch(tester, 'he');
    await checkMessage(tester, he, 'הודעה לבדיקה STUB_ERROR');
    expect(find.text(he.failureUpstream), findsOneWidget);
    expect(find.byType(RiskLevelBadge), findsNothing);
    await shot('he-10-upstream-error');
  }, skip: !Env.isConfigured);

  testWidgets('a slow answer: the progress view, then the report', (tester) async {
    await launch(tester, 'en');
    final en = AppLocalizationsEn();
    await tapScrolled(tester, find.text(en.homeStartAction));
    await tester.enterText(find.byType(TextField), 'Your parcel is waiting. Pay the fee: https://parcel-fee.example STUB_DELAY');
    await tester.pumpAndSettle();
    await tapScrolled(tester, find.text(en.inputContinueAction));
    final confirm = find.text(en.consentConfirmAction);
    await tester.ensureVisible(confirm);
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text(en.analysisProgressTitle), findsOneWidget);
    await shot('en-07-progress');
    for (var i = 0; i < 60 && find.byType(RiskLevelBadge).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await tester.pumpAndSettle();
    expect(find.byType(RiskLevelBadge), findsOneWidget);
  }, skip: !Env.isConfigured);
}
