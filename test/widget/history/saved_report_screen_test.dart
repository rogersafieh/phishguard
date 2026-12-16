// Feature 012, T020 + T022: a saved report shows its original time, masked
// content, no re-analysis and no link; delete asks first.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/history/in_memory_history_repository.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/features/history/history_ui.dart';
import 'package:phishguard/features/history/saved_report_screen.dart';

import '../../support/harness.dart';
import 'history_support.dart';

void main() {
  final at = DateTime(2026, 12, 14, 9, 5);

  Future<InMemoryHistoryRepository> pump(WidgetTester tester) async {
    final repo = InMemoryHistoryRepository([
      savedReport(
        'r1',
        at: at,
        kind: InputKind.screenshot,
        linkSignals: <String>['shortened'],
      ),
    ]);
    await pumpScreen(
      tester,
      const SavedReportScreen(reportId: 'r1'),
      overrides: historyOverrides(repo),
    );
    return repo;
  }

  testWidgets('shows the original time, input kind and content',
      (tester) async {
    await pump(tester);

    expect(
      find.text(he.savedReportCheckedAt(formatCheckedAt(at))),
      findsOneWidget,
    );
    expect(find.text(he.historyInputScreenshot), findsOneWidget);
    expect(find.text(he.savedReportPastNotice), findsOneWidget);
    expect(find.textContaining('השולח לוחץ'), findsOneWidget);
    expect(find.text('shortened'), findsOneWidget);
  });

  testWidgets('renders hidden links as a word, never as a link',
      (tester) async {
    await pump(tester);

    expect(find.textContaining(he.historyLinkPlaceholder), findsOneWidget);
    expect(find.textContaining('⟦link⟧'), findsNothing);
  });

  testWidgets('offers no re-analysis', (tester) async {
    await pump(tester);
    expect(find.text(he.reportEditAndReanalyzeAction), findsNothing);
  });

  testWidgets('delete asks first, then removes the report', (tester) async {
    final repo = await pump(tester);

    final delete = find.byKey(const Key('saved-report-delete'));
    await tester.scrollUntilVisible(delete, 200);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(find.text(he.historyDeleteOneTitle), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-confirm-delete')));
    await tester.pumpAndSettle();

    expect(repo.reports, isEmpty);
  });
}
