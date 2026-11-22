// T067: S01 Home renders in Hebrew RTL and its single action opens /input.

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

  testWidgets('shows zero saved reports and says why', (tester) async {
    // The history slice is out of scope, so the count is structurally zero
    // and the screen explains that rather than implying a missing feature.
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
    );

    expect(find.text(he.homeSavedReports(0)), findsOneWidget);
    expect(find.text(he.homeSavedReportsHint), findsOneWidget);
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

  testWidgets('the primary action pumps the /input route', (tester) async {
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
