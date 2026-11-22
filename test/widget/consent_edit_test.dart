// T092 (promoted from US3): editing the consent preview changes WHAT IS SENT.
//
// This is the test that gives FR-004 teeth. A user who spots an OTP in the
// pasted message must be able to delete it at the consent step and have that
// deletion reflected in the upload — not merely in the UI.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  // The original message carries a six-digit one-time passcode.
  const original = 'קוד האימות שלך הוא 998877. אמת כאן כדי לשחרר את החבילה.';
  const redacted = 'קוד האימות שלך הוא . אמת כאן כדי לשחרר את החבילה.';

  Finder confirmButton() =>
      find.widgetWithText(FilledButton, he.consentConfirmAction);

  Future<FakeAnalysisApi> reachConsent(
    WidgetTester tester, {
    String text = original,
  }) async {
    final api = FakeAnalysisApi();
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, he.inputContinueAction));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('the preview is an editable field, not read-only text',
      (tester) async {
    await reachConsent(tester);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.readOnly, isFalse);
    expect(field.enabled, isNot(false));
  });

  testWidgets('the edited text is uploaded and the original is not',
      (tester) async {
    final api = await reachConsent(tester);

    // Remove the OTP at the consent step.
    await tester.enterText(find.byType(TextField), redacted);
    await tester.pumpAndSettle();

    await tapScrolled(tester, confirmButton());

    expect(api.sentTexts, hasLength(1));
    expect(api.sentTexts.single, redacted);
    expect(api.sentTexts.single, isNot(contains('998877')));
    expect(api.sentTexts.single, isNot(original));
  });

  testWidgets('no upload happens while the user is still editing',
      (tester) async {
    final api = await reachConsent(tester);

    await tester.enterText(find.byType(TextField), redacted);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'עוד עריכה');
    await tester.pumpAndSettle();

    // Keystrokes are not consent.
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('the LAST value at confirmation time is the one sent',
      (tester) async {
    // ConsentDecision.snapshotText is bound by value at the tap, so an edit
    // made after an earlier edit — but before the tap — still wins.
    final api = await reachConsent(tester);

    await tester.enterText(find.byType(TextField), 'גרסה ראשונה');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'גרסה אחרונה');
    await tester.pumpAndSettle();

    await tapScrolled(tester, confirmButton());

    expect(api.sentTexts.single, 'גרסה אחרונה');
  });

  testWidgets('an edit that empties the field disables confirmation',
      (tester) async {
    final api = await reachConsent(tester);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();

    expect(tester.widget<FilledButton>(confirmButton()).onPressed, isNull);
    await tester.tap(confirmButton(), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('the edit survives going back to the input screen',
      (tester) async {
    await reachConsent(tester);

    await tester.enterText(find.byType(TextField), redacted);
    await tester.pumpAndSettle();
    await tapScrolled(tester, find.text(he.consentCancelAction));

    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      redacted,
    );
  });
}
