// T068: S02 input gating. The primary action is the transmission gate, so
// these assertions are what stop invalid input ever reaching the network
// (FR-002).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/harness.dart';

void main() {
  /// The input screen's primary action, found by its Hebrew label.
  Finder continueButton() => find.widgetWithText(
        FilledButton,
        he.inputContinueAction,
      );

  bool isEnabled(WidgetTester tester) =>
      tester.widget<FilledButton>(continueButton()).onPressed != null;

  Future<void> openInput(WidgetTester tester, {FakeAnalysisApi? api}) async {
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );
    expect(currentPath(router), '/input');
  }

  testWidgets('primary action is disabled on an empty field', (tester) async {
    await openInput(tester);
    expect(isEnabled(tester), isFalse);
  });

  testWidgets('primary action is disabled for whitespace-only text',
      (tester) async {
    await openInput(tester);
    await tester.enterText(find.byType(TextField), '   \n\t  ');
    await tester.pumpAndSettle();

    expect(isEnabled(tester), isFalse);
    expect(find.text(he.inputErrorEmpty), findsOneWidget);
  });

  testWidgets('primary action is enabled at one character', (tester) async {
    await openInput(tester);
    await tester.enterText(find.byType(TextField), 'א');
    await tester.pumpAndSettle();

    expect(isEnabled(tester), isTrue);
  });

  testWidgets('primary action is enabled at exactly 5000 characters',
      (tester) async {
    await openInput(tester);
    await tester.enterText(find.byType(TextField), textOfLength(maxText));
    await tester.pumpAndSettle();

    expect(isEnabled(tester), isTrue);
  });

  testWidgets('primary action is disabled at 5001 characters', (tester) async {
    final api = FakeAnalysisApi();
    await openInput(tester, api: api);
    await tester.enterText(find.byType(TextField), textOfLength(maxText + 1));
    await tester.pumpAndSettle();

    expect(isEnabled(tester), isFalse);
    expect(find.text(he.inputErrorTooLong(maxText)), findsOneWidget);

    // Tapping a disabled gate must not transmit, and must not advance.
    await tester.tap(continueButton(), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('shows a live character counter', (tester) async {
    await openInput(tester);
    expect(find.text(he.inputCounter(0, maxText)), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'שלום');
    await tester.pumpAndSettle();
    expect(find.text(he.inputCounter(4, maxText)), findsOneWidget);
  });

  testWidgets('clear empties the field', (tester) async {
    await openInput(tester);
    await tester.enterText(find.byType(TextField), 'הודעה חשודה');
    await tester.pumpAndSettle();

    await tester.tap(find.text(he.inputClearAction));
    await tester.pumpAndSettle();

    expect(find.text(he.inputCounter(0, maxText)), findsOneWidget);
    expect(isEnabled(tester), isFalse);
  });

  testWidgets('preserves the text across navigation back from consent',
      (tester) async {
    // FR-003: cancelling the consent step returns to editable input with the
    // user's text intact and without transmitting anything.
    const typed = 'דחוף! אמתו את פרטי התשלום שלכם עוד היום.';
    final api = FakeAnalysisApi();
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
      initialLocation: '/input',
    );

    await tester.enterText(find.byType(TextField), typed);
    await tester.pumpAndSettle();
    await tester.tap(continueButton());
    await tester.pumpAndSettle();
    expect(currentPath(router), '/consent');

    await tapScrolled(tester, find.text(he.consentCancelAction));

    expect(currentPath(router), '/input');
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        typed);
    expect(isEnabled(tester), isTrue);
    expect(api.sentBodies, isEmpty);
  });

  testWidgets('says plainly that nothing has been sent yet', (tester) async {
    await openInput(tester);
    expect(find.text(he.inputNothingSentYetNotice), findsOneWidget);
  });

  testWidgets('shows the offline banner above the field when offline',
      (tester) async {
    // FR-015: composition still works offline, and the banner sits above the
    // screen rather than over it.
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(online: false),
      initialLocation: '/input',
    );

    expect(find.text(he.offlineBannerTitle), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'הודעה');
    await tester.pumpAndSettle();
    expect(isEnabled(tester), isTrue);
  });
}
