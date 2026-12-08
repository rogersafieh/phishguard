// Feature 010: the model's own words are content, not interface. Like message
// text (FR-29-05), each sentence takes the direction of its first strong
// character, so a Hebrew answer reads right to left, full stop on the left,
// in the English interface, and an English one left to right in Hebrew.
// Interface text keeps following the interface.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/report/report_screen.dart';

import '../support/harness.dart';

void main() {
  const hebrewReason = 'ההודעה לוחצת לפעול מהר.';
  const hebrewAction = 'אל תלחצו על קישורים בהודעה.';
  const hebrewLimit = 'הבדיקה קוראת את הניסוח בלבד.';
  const englishReason = 'The message pushes you to act fast.';

  TextDirection? directionOf(WidgetTester tester, String text) =>
      tester.widget<Text>(find.text(text)).textDirection;

  Future<void> pump(WidgetTester tester, Locale locale, RiskReport report) =>
      pumpScreen(
        tester,
        const ReportScreen(),
        locale: locale,
        overrides: reportOverrides(report, sessionText: 'טקסט'),
      );

  testWidgets('English interface: a Hebrew answer stays right to left',
      (tester) async {
    await pump(
      tester,
      const Locale('en'),
      buildReport(
        reasons: const <RiskReason>[
          RiskReason(category: 'urgency', text: hebrewReason),
        ],
        recommendedActions: const <String>[hebrewAction],
        limitations: const <String>[hebrewLimit],
      ),
    );
    expect(Directionality.of(tester.element(find.text(hebrewReason))),
        TextDirection.ltr,
        reason: 'the interface is English');
    expect(directionOf(tester, hebrewReason), TextDirection.rtl);
    await tester.scrollUntilVisible(find.text(hebrewLimit), 200);
    expect(directionOf(tester, hebrewAction), TextDirection.rtl);
    expect(directionOf(tester, hebrewLimit), TextDirection.rtl);
  });

  testWidgets('Hebrew interface: an English answer stays left to right',
      (tester) async {
    await pump(
      tester,
      const Locale('he'),
      buildReport(
        reasons: const <RiskReason>[
          RiskReason(category: 'urgency', text: englishReason),
        ],
      ),
    );
    expect(directionOf(tester, englishReason), TextDirection.ltr);
    // Hebrew content in the Hebrew interface is simply right to left.
    expect(directionOf(tester, 'אל תלחצו'), TextDirection.rtl);
  });
}
