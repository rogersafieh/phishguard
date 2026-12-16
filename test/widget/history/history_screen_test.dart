// Feature 012, T018 + T022: S04 lists newest first, filters, shows empty and
// no-match states, and deletes one or all only after confirmation.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/history/in_memory_history_repository.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/features/history/history_screen.dart';

import '../../support/harness.dart';
import 'history_support.dart';

void main() {
  final now = DateTime.now();

  InMemoryHistoryRepository threeReports() => InMemoryHistoryRepository([
        savedReport(
          'old',
          at: now.subtract(const Duration(days: 3)),
          level: RiskLevel.low,
          reason: 'סיבה ישנה',
        ),
        savedReport(
          'new',
          at: now.subtract(const Duration(hours: 1)),
          reason: 'סיבה חדשה',
        ),
        savedReport(
          'mid',
          at: now.subtract(const Duration(days: 1)),
          level: RiskLevel.medium,
          reason: 'סיבה אמצעית',
        ),
      ]);

  Future<InMemoryHistoryRepository> pump(
    WidgetTester tester, [
    InMemoryHistoryRepository? repository,
  ]) async {
    final repo = repository ?? threeReports();
    await pumpScreen(
      tester,
      const HistoryScreen(),
      overrides: historyOverrides(repo),
    );
    return repo;
  }

  double rowY(WidgetTester tester, String id) =>
      tester.getTopLeft(find.byKey(Key('history-row-$id'))).dy;

  testWidgets('lists newest first, with the level in words', (tester) async {
    await pump(tester);

    expect(rowY(tester, 'new'), lessThan(rowY(tester, 'mid')));
    expect(rowY(tester, 'mid'), lessThan(rowY(tester, 'old')));
    expect(find.textContaining(he.riskLevelHigh), findsWidgets);
    expect(find.text(he.historyFooter), findsOneWidget);
  });

  testWidgets('filters by risk level and clears', (tester) async {
    await pump(tester);

    await tester.tap(find.byKey(const Key('history-filter-low')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-row-old')), findsOneWidget);
    expect(find.byKey(const Key('history-row-new')), findsNothing);

    await tester.tap(find.byKey(const Key('history-clear-filters')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-row-new')), findsOneWidget);
  });

  testWidgets('says when no report matches', (tester) async {
    await pump(
      tester,
      InMemoryHistoryRepository([savedReport('only')]),
    );

    await tester.tap(find.byKey(const Key('history-filter-low')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('history-no-match')), findsOneWidget);
  });

  testWidgets('shows the empty state', (tester) async {
    await pump(tester, InMemoryHistoryRepository());
    expect(find.byKey(const Key('history-empty')), findsOneWidget);
  });

  testWidgets('delete one: cancel keeps it, confirm removes it',
      (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('history-delete-mid')));
    await tester.pumpAndSettle();
    expect(find.text(he.historyDeleteOneTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-confirm-cancel')));
    await tester.pumpAndSettle();
    expect(repo.reports, hasLength(3));

    await tester.tap(find.byKey(const Key('history-delete-mid')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-confirm-delete')));
    await tester.pumpAndSettle();
    expect(repo.reports.map((r) => r.id), isNot(contains('mid')));
    expect(find.byKey(const Key('history-row-mid')), findsNothing);
    expect(find.text(he.historyDeletedOne), findsOneWidget);
  });

  testWidgets('delete all empties the history after confirmation',
      (tester) async {
    final repo = await pump(tester);

    await tester.tap(find.byKey(const Key('history-delete-all')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('history-confirm-delete')));
    await tester.pumpAndSettle();

    expect(repo.reports, isEmpty);
    expect(find.byKey(const Key('history-empty')), findsOneWidget);
  });

  testWidgets('survives 200% font scaling', (tester) async {
    await pumpScreen(
      tester,
      const HistoryScreen(),
      overrides: historyOverrides(threeReports()),
      textScaler: const TextScaler.linear(2),
    );
    expect(tester.takeException(), isNull);
  });
}
