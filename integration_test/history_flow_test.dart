// Feature 012, T027: S02 → S03 → S04 and the S06 delete-all, on a device
// (Constitution VII).
//
// HOW TO RUN: `flutter test integration_test/history_flow_test.dart -d
// <device>` with an Android emulator or device. Not part of the headless
// `flutter test` run.
//
// The real app, router and encrypted history file (in a temporary folder);
// the analysis API is stubbed, and the key lives in memory so the device's
// keystore is never touched. Nothing is sent anywhere.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/connectivity/connectivity_service.dart';
import 'package:phishguard/data/history/file_history_repository.dart';
import 'package:phishguard/data/history/key_store.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';

import '../test/support/harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final AppLocalizations l10n = AppLocalizationsHe();
  const pasted = 'דחוף! החבילה שלך ממתינה. שלמו בקישור https://parcel-il.example/pay '
      'או התקשרו 050-1234567';

  Future<void> tapFinder(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a finished check is saved, listed, opened and deleted',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('history_flow');
    addTearDown(() => dir.deleteSync(recursive: true));
    final history = FileHistoryRepository(
      directory: dir,
      keyStore: InMemoryKeyStore(),
    );
    await history.open();
    final router = createAppRouter();

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          analysisApiProvider.overrideWithValue(
            FakeAnalysisApi(
              response: validReportJson(
                reasons: <Map<String, dynamic>>[
                  <String, dynamic>{
                    'category': 'link',
                    'text': 'הקישור parcel-il.example אינו של דואר ישראל',
                    'evidenceSnippet': 'התקשרו 050-1234567',
                  },
                ],
              ),
            ),
          ),
          installTokenProvider.overrideWith((ref) async => 'a' * 40),
          connectivityServiceProvider
              .overrideWithValue(FakeConnectivityService()),
          historyRepositoryProvider.overrideWithValue(history),
        ],
        child: PhishGuardApp(router: router),
      ),
    );
    await tester.pumpAndSettle();

    // S01: nothing saved yet.
    expect(find.textContaining(l10n.homeSavedCount(0)), findsOneWidget);

    // S02 → S03.
    await tapFinder(tester, find.text(l10n.homeStartAction));
    await tester.enterText(find.byType(TextField), pasted);
    await tester.pumpAndSettle();
    await tapFinder(tester, find.text(l10n.inputContinueAction));
    await tapFinder(tester, find.text(l10n.consentConfirmAction));
    expect(find.text(l10n.riskLevelHigh), findsOneWidget);

    // Saved, encrypted, and with no address or phone number in it.
    await tester.pumpAndSettle();
    expect(history.reports, hasLength(1));
    final stored = history.reports.single.toJson().toString();
    expect(stored, isNot(contains('parcel-il')));
    expect(stored, isNot(contains('1234567')));

    // Back home: the count went up.
    router.go('/home');
    await tester.pumpAndSettle();
    expect(find.textContaining(l10n.homeSavedCount(1)), findsOneWidget);

    // S04 → the saved report.
    await tapFinder(tester, find.byKey(const Key('home-history')));
    final id = history.reports.single.id;
    await tapFinder(tester, find.byKey(Key('history-row-$id')));
    expect(find.text(l10n.savedReportPastNotice), findsOneWidget);
    expect(find.textContaining('parcel-il'), findsNothing);

    // S06: delete all.
    router.go('/settings');
    await tester.pumpAndSettle();
    await tapFinder(tester, find.byKey(const Key('settings-delete-all')));
    await tapFinder(tester, find.byKey(const Key('history-confirm-delete')));
    expect(history.reports, isEmpty);
    expect(
      File('${dir.path}/${FileHistoryRepository.fileName}').existsSync(),
      isFalse,
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home');
    await tester.pumpAndSettle();
    expect(find.textContaining(l10n.homeSavedCount(0)), findsOneWidget);
  });
}
