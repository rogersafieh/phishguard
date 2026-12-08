// FR-16 on the report screen: who sees the button, what the sheet shows, and
// that only the previewed fixed text is handed to the share sheet, and only
// after the user confirms.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/report/report_screen.dart';
import 'package:phishguard/features/report/share_warning.dart';

import '../../support/fake_screenshot.dart';
import '../../support/harness.dart';

void main() {
  const open = Key('share-warning-open');

  RiskReport report(RiskLevel level) => buildReport(
    riskLevel: level,
    reasons: const [
      RiskReason(
        category: 'payment_request',
        text: 'מבקשים לשלם 12 ש"ח ב-dhl-pay.example',
      ),
    ],
  );

  Future<FakeShareOut> pumpReport(
    WidgetTester tester,
    RiskLevel level, {
    bool opens = true,
  }) async {
    final share = FakeShareOut(opens: opens);
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: [
        ...reportOverrides(report(level)),
        shareOutProvider.overrideWithValue(share),
      ],
    );
    return share;
  }

  for (final level in [RiskLevel.medium, RiskLevel.high, RiskLevel.unknown]) {
    testWidgets('${level.name}: the share button is offered', (tester) async {
      await pumpReport(tester, level);
      expect(find.byKey(open), findsOneWidget);
    });
  }

  testWidgets('low: no warning to share', (tester) async {
    await pumpReport(tester, RiskLevel.low);
    expect(find.byKey(open), findsNothing);
  });

  testWidgets('the sheet shows the exact text; cancelling shares nothing', (
    tester,
  ) async {
    final share = await pumpReport(tester, RiskLevel.high);
    await tapScrolled(tester, find.byKey(open));

    final expected = buildShareableWarning(he, report(RiskLevel.high))!;
    expect(find.byKey(const Key('share-warning-explanation')), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.descendant(
              of: find.byKey(const Key('share-warning-text')),
              matching: find.byType(Text),
            ),
          )
          .data,
      expected,
    );
    // The model's words, with their number and site, are not in it.
    expect(expected, isNot(contains('dhl')));
    expect(expected, isNot(contains('12')));

    await tester.tap(find.byKey(const Key('share-warning-cancel')));
    await tester.pumpAndSettle();
    expect(share.shared, isEmpty);
  });

  testWidgets('confirming hands over exactly the previewed text, once', (
    tester,
  ) async {
    final share = await pumpReport(tester, RiskLevel.medium);
    await tapScrolled(tester, find.byKey(open));
    await tester.tap(find.byKey(const Key('share-warning-confirm')));
    await tester.pumpAndSettle();
    expect(share.shared, [buildShareableWarning(he, report(RiskLevel.medium))]);
  });

  testWidgets('when sharing cannot open, the user is told', (tester) async {
    await pumpReport(tester, RiskLevel.high, opens: false);
    await tapScrolled(tester, find.byKey(open));
    await tester.tap(find.byKey(const Key('share-warning-confirm')));
    await tester.pumpAndSettle();
    expect(find.text(he.shareWarningUnavailable), findsOneWidget);
  });
}
