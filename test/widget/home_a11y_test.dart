// T104: S01 accessibility (NFR-08, NFR-09, FR-013).
//
// The four guarantees checked on every screen: every interactive element is
// labelled, body-text contrast reaches 4.5:1, tap targets reach 48x48 logical
// pixels, and the layout survives 200% font scaling without losing the
// primary action or throwing an overflow.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/features/home/home_screen.dart';

import '../support/harness.dart';

void main() {
  Future<void> pumpHome(
    WidgetTester tester, {
    TextScaler textScaler = TextScaler.noScaling,
  }) async {
    await pumpScreen(
      tester,
      const HomeScreen(),
      overrides: offlineSafeOverrides(),
      textScaler: textScaler,
    );
  }

  testWidgets('every tap target is labelled', (tester) async {
    await pumpHome(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('body text meets the 4.5:1 contrast guideline', (tester) async {
    await pumpHome(tester);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  testWidgets('tap targets meet the Android minimum size', (tester) async {
    await pumpHome(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('the primary action is at least 48 logical pixels tall',
      (tester) async {
    await pumpHome(tester);

    final size = tester.getSize(
      find.widgetWithText(FilledButton, he.homeCheckScreenshotAction),
    );
    expect(size.height, greaterThanOrEqualTo(kMinTapTarget));
  });

  testWidgets('the primary action survives 200% font scaling', (tester) async {
    await pumpHome(tester, textScaler: const TextScaler.linear(2));

    expect(find.text(he.homeCheckScreenshotAction), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'the layout must not overflow at 200% text scale',
    );
  });

  testWidgets('the card content is still reachable at 200% font scaling',
      (tester) async {
    await pumpHome(tester, textScaler: const TextScaler.linear(2));

    // The page scrolls, so content pushed below the fold is still present and
    // can be scrolled to rather than being clipped away.
    await tester.ensureVisible(find.text(he.homeNoGuaranteeNotice));
    await tester.pumpAndSettle();
    expect(find.text(he.homeNoGuaranteeNotice), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('decorative icons are hidden from the screen reader',
      (tester) async {
    await pumpHome(tester);

    // The bullet/leading icons carry no information a label does not already
    // give, so they must not add noise to a TalkBack traversal.
    expect(find.byType(ExcludeSemantics), findsWidgets);
  });
}
