// T067: S01 Home renders in Hebrew RTL and the message action opens /input.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/features/home/home_screen.dart';
import 'package:phishguard/features/input/input_screen.dart';

import '../support/harness.dart';

void main() {
  testWidgets('renders the Hebrew title, intro and primary action',
      (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    expect(find.text(he.homeTitle), findsOneWidget);
    expect(find.text(he.homeIntro), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(he.homeCheckScreenshotAction)).dy,
      lessThan(tester.getTopLeft(find.text(he.homeStartAction)).dy),
    );
    expect(find.text(he.homeStartAction), findsOneWidget);
  });

  testWidgets('lays out right-to-left', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    final element = tester.element(find.text(he.homeStartAction));
    expect(Directionality.of(element), TextDirection.rtl);
  });

  testWidgets('says results are not saved, with no saved-report count',
      (tester) async {
    // Feature 010: there is no history feature, so the screen says once that
    // results are not saved instead of showing a count that is always zero.
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    expect(find.text(he.homeResultsNotSavedNotice), findsOneWidget);
    expect(find.textContaining('דוחות שמורים'), findsNothing);
  });

  testWidgets('the title is the app name, not a repeat of the action',
      (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    expect(he.homeTitle, 'PhishGuard AI');
    expect(find.text(he.homeStartAction), findsOneWidget);
  });

  testWidgets('never implies the check guarantees safety', (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    expect(find.text(he.homeNoGuaranteeNotice), findsOneWidget);
  });

  testWidgets('offers exactly one primary call to action (FR-001)',
      (tester) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    expect(find.byType(FilledButton), findsOneWidget);
  });

  testWidgets('the message action opens the /input route', (tester) async {
    final api = FakeAnalysisApi();
    final router = await pumpApp(
      tester,
      overrides: offlineSafeOverrides(api: api),
    );
    expect(currentPath(router), '/home');

    await tester.tap(find.text(he.homeStartAction));
    await tester.pumpAndSettle();

    expect(currentPath(router), '/input');
    expect(find.byType(InputScreen), findsOneWidget);
    // Navigating transmits nothing.
    expect(api.sentBodies, isEmpty);
  });
}
