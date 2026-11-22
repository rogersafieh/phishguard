// T107: the post-exposure checklist asks for nothing (FR-008).
//
// A screen that offers help after a phishing hit is exactly where a user is
// most primed to type a password or an OTP. So the guarantee is structural:
// the sheet contains no input widget at all, and its copy never asks for a
// credential.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/features/report/report_screen.dart';

import '../support/harness.dart';

void main() {
  Future<void> openChecklist(WidgetTester tester) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportOverrides(buildReport()),
    );
    await tapScrolled(tester, find.text(he.reportAlreadyClickedAction));
  }

  testWidgets('the report offers the "already clicked" affordance',
      (tester) async {
    await pumpScreen(
      tester,
      const ReportScreen(),
      overrides: reportOverrides(buildReport()),
    );

    expect(find.text(he.reportAlreadyClickedAction), findsOneWidget);
  });

  testWidgets('opening it renders the Hebrew checklist', (tester) async {
    await openChecklist(tester);

    expect(find.text(he.reportPostExposureTitle), findsOneWidget);
    for (final step in <String>[
      he.reportPostExposureStep1,
      he.reportPostExposureStep2,
      he.reportPostExposureStep3,
      he.reportPostExposureStep4,
      he.reportPostExposureStep5,
      he.reportPostExposureStep6,
    ]) {
      expect(find.text(step), findsOneWidget, reason: step);
    }
  });

  testWidgets('contains NO input widget of any kind', (tester) async {
    await openChecklist(tester);

    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.byType(EditableText), findsNothing);
    expect(find.byType(Form), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byType(Switch), findsNothing);
    expect(find.byType(Radio<Object?>), findsNothing);
  });

  testWidgets('states plainly that it collects nothing', (tester) async {
    await openChecklist(tester);

    expect(find.text(he.reportPostExposureIntro), findsOneWidget);
  });

  testWidgets('no step asks the user to supply a credential here',
      (tester) async {
    await openChecklist(tester);

    // The steps may MENTION passwords and payment details — telling someone
    // to change a password is the whole point — but they must always direct
    // the action to the official service, never into this app.
    const askHere = <String>[
      'הזינו כאן',
      'הקלידו כאן',
      'מסרו לנו',
      'שלחו לנו את הסיסמה',
      'הזן את הקוד',
      'הזינו את קוד האימות',
    ];

    final steps = <String>[
      he.reportPostExposureIntro,
      he.reportPostExposureStep1,
      he.reportPostExposureStep2,
      he.reportPostExposureStep3,
      he.reportPostExposureStep4,
      he.reportPostExposureStep5,
      he.reportPostExposureStep6,
    ];

    for (final step in steps) {
      for (final phrase in askHere) {
        expect(step.contains(phrase), isFalse, reason: '$step / $phrase');
      }
    }
  });

  testWidgets('can be dismissed', (tester) async {
    await openChecklist(tester);

    await tapScrolled(tester, find.text(he.reportPostExposureClose));

    expect(find.text(he.reportPostExposureTitle), findsNothing);
  });
}
