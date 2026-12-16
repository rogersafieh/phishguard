// Feature 012, T024: S06 turns saving off without deleting anything, keeps
// the choice, deletes all after confirmation, and explains what leaves the
// phone.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/history/in_memory_history_repository.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/features/history/privacy_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/harness.dart';
import 'history_support.dart';

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    prefs = await SharedPreferences.getInstance();
  });

  Future<InMemoryHistoryRepository> pump(WidgetTester tester) async {
    final repo = InMemoryHistoryRepository([
      savedReport('a'),
      savedReport('b'),
    ]);
    await pumpScreen(
      tester,
      const PrivacySettingsScreen(),
      overrides: <Override>[
        ...historyOverrides(repo),
        historyPreferencesProvider.overrideWithValue(prefs),
      ],
    );
    return repo;
  }

  testWidgets('explains what is sent and what stays', (tester) async {
    await pump(tester);
    expect(find.text(he.settingsPrivacySent), findsOneWidget);
    expect(find.text(he.settingsPrivacyLocal), findsOneWidget);
  });

  testWidgets('turning saving off keeps reports and is remembered',
      (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('settings-save-history')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('settings-saving-off-note')), findsOneWidget);
    expect(repo.reports, hasLength(2));
    expect(prefs.getBool('history.saveHistory'), isFalse);
  });

  testWidgets('delete all asks first, then empties the history',
      (tester) async {
    final repo = await pump(tester);

    await tapScrolled(tester, find.byKey(const Key('settings-delete-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(repo.reports, hasLength(2));

    await tapScrolled(tester, find.byKey(const Key('settings-delete-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-confirm-delete')));
    await tester.pumpAndSettle();
    expect(repo.reports, isEmpty);
  });

  testWidgets('survives 200% font scaling', (tester) async {
    await pumpScreen(
      tester,
      const PrivacySettingsScreen(),
      overrides: historyOverrides(InMemoryHistoryRepository()),
      textScaler: const TextScaler.linear(2),
    );
    expect(tester.takeException(), isNull);
  });
}
