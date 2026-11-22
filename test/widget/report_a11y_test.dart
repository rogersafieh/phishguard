// T106: S03 accessibility, including the view-text modal and the rule that
// the risk level is never conveyed by colour alone (NFR-08, NFR-09, FR-013).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/report/report_screen.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';

import '../support/harness.dart';

void main() {
  const sessionText = 'דחוף! אמתו את פרטי התשלום בקישור המצורף.';

  Future<void> pumpReport(
    WidgetTester tester, {
    RiskLevel level = RiskLevel.high,
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportOverrides(
        buildReport(
          riskLevel: level,
          limitations: const <String>['הבדיקה אינה בודקת קבצים מצורפים'],
          urlFindings: const <UrlFinding>[
            UrlFinding(
              host: 'isr-post-delivery.co',
              flags: <String>['look_alike_domain'],
            ),
          ],
        ),
        sessionText: sessionText,
      ),
      textScaler: textScaler,
    );
  }

  testWidgets('every tap target is labelled', (tester) async {
    await pumpReport(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('tap targets meet the Android minimum size', (tester) async {
    await pumpReport(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  for (final level in RiskLevel.values) {
    testWidgets('${level.name}: body text meets the 4.5:1 contrast guideline',
        (tester) async {
      // Each level paints a different container colour, so contrast has to
      // hold for all four, not just the default.
      await pumpReport(tester, level: level);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });

    testWidgets('${level.name}: the badge is reachable and labelled in Hebrew',
        (tester) async {
      await pumpReport(tester, level: level);

      final word = riskLevelWord(he, level);
      // TalkBack reads the Hebrew word — the level is never colour-only.
      expect(
        find.bySemanticsLabel(
          RegExp(RegExp.escape(he.riskLevelSemanticsLabel(word))),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(riskLevelIcon(level)), findsOneWidget);
    });
  }

  testWidgets('section headings are marked as headers', (tester) async {
    // A screen reader needs headings announced as headings so a user can jump
    // between sections instead of reading the whole report linearly.
    await pumpReport(tester);

    for (final heading in <String>[
      he.reportReasonsHeading,
      he.reportActionsHeading,
      he.reportUrlFindingsHeading,
      he.reportLimitationsHeading,
    ]) {
      final semantics = find.ancestor(
        of: find.text(heading),
        matching: find.byType(Semantics),
      );
      expect(semantics, findsWidgets, reason: heading);

      final isHeader = tester
          .widgetList<Semantics>(semantics)
          .any((widget) => widget.properties.header ?? false);
      expect(isHeader, isTrue, reason: heading);
    }
  });

  testWidgets('the report survives 200% font scaling', (tester) async {
    await pumpReport(tester, textScaler: const TextScaler.linear(2));

    expect(find.text(he.riskLevelHigh), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the view-text affordance is reachable at 200% font scaling',
      (tester) async {
    await pumpReport(tester, textScaler: const TextScaler.linear(2));

    await tester.ensureVisible(find.text(he.reportViewTextAction));
    await tester.pumpAndSettle();
    expect(find.text(he.reportViewTextAction), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('the view-text modal', () {
    Future<void> openModal(WidgetTester tester) async {
      await pumpReport(tester);
      await tapScrolled(tester, find.text(he.reportViewTextAction));
    }

    testWidgets('has an explicit heading and labelled close action',
        (tester) async {
      await openModal(tester);

      expect(find.text(he.reportViewTextTitle), findsOneWidget);
      expect(find.text(he.reportViewTextClose), findsOneWidget);
    });

    testWidgets('meets contrast and tap-target guidelines', (tester) async {
      await openModal(tester);

      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });

    testWidgets('its close action keeps a 48px tap target', (tester) async {
      await openModal(tester);

      final size = tester.getSize(
        find.widgetWithText(OutlinedButton, he.reportViewTextClose),
      );
      expect(size.height, greaterThanOrEqualTo(kMinTapTarget));
    });

    testWidgets('shows the analysed text read-only', (tester) async {
      await openModal(tester);

      expect(find.text(sessionText), findsOneWidget);
      // No editing inside the modal: the report already describes this text.
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(EditableText), findsNothing);
    });
  });
}
