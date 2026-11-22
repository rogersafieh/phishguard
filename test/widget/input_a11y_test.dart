// T105: S02 accessibility, plus the offline indicator and RTL caret
// behaviour inside the paste field (NFR-08, NFR-09, FR-012, FR-013).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/ui/app_widgets.dart';

import '../support/harness.dart';

void main() {
  Future<void> pumpInput(
    WidgetTester tester, {
    TextScaler textScaler = TextScaler.noScaling,
    bool online = true,
  }) async {
    await pumpApp(
      tester,
      overrides: offlineSafeOverrides(online: online),
      initialLocation: '/input',
      textScaler: textScaler,
    );
  }

  testWidgets('every tap target is labelled', (tester) async {
    await pumpInput(tester);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('body text meets the 4.5:1 contrast guideline', (tester) async {
    await pumpInput(tester);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  testWidgets('tap targets meet the Android minimum size', (tester) async {
    await pumpInput(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });

  testWidgets('contrast still holds with the offline banner showing',
      (tester) async {
    // The banner uses the error container, the one place where a careless
    // colour choice would fail contrast.
    await pumpInput(tester, online: false);

    expect(find.text(he.offlineBannerTitle), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });

  testWidgets('the primary action keeps its 48px tap target', (tester) async {
    await pumpInput(tester);

    final size = tester.getSize(
      find.widgetWithText(FilledButton, he.inputContinueAction),
    );
    expect(size.height, greaterThanOrEqualTo(kMinTapTarget));
  });

  testWidgets('the field and primary action survive 200% font scaling',
      (tester) async {
    await pumpInput(tester, textScaler: const TextScaler.linear(2));

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text(he.inputContinueAction), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the offline banner does not cover the field or the action',
      (tester) async {
    // FR-015 / T060: the shell stacks the banner ABOVE the screen, so the
    // banner's bottom edge must sit above the field's top edge.
    await pumpInput(tester, online: false);

    final banner = tester.getRect(find.text(he.offlineBannerTitle));
    final field = tester.getRect(find.byType(TextField));
    final action = tester.getRect(
      find.widgetWithText(FilledButton, he.inputContinueAction),
    );

    expect(banner.bottom, lessThanOrEqualTo(field.top));
    expect(banner.bottom, lessThanOrEqualTo(action.top));
  });

  testWidgets('the paste field is labelled for a screen reader',
      (tester) async {
    await pumpInput(tester);
    expect(find.text(he.inputFieldLabel), findsOneWidget);
  });

  group('RTL caret behaviour in the paste field (FR-012)', () {
    testWidgets('the field lays out right-to-left', (tester) async {
      await pumpInput(tester);

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.textDirection, TextDirection.rtl);
      expect(
        Directionality.of(tester.element(find.byType(TextField))),
        TextDirection.rtl,
      );
    });

    testWidgets('the caret sits after the last typed character',
        (tester) async {
      const typed = 'שלום עולם';
      await pumpInput(tester);

      await tester.enterText(find.byType(TextField), typed);
      await tester.pumpAndSettle();

      final controller =
          tester.widget<TextField>(find.byType(TextField)).controller!;
      expect(controller.selection.baseOffset, typed.length);
      expect(controller.selection.isCollapsed, isTrue);
    });

    testWidgets('a mixed Hebrew/Latin/URL run keeps every character',
        (tester) async {
      // Bidi reordering is a display concern; the stored value must be exact,
      // because this is the text that gets uploaded.
      const mixed = 'דחוף! verify at https://isr-post.co/login עכשיו';
      await pumpInput(tester);

      await tester.enterText(find.byType(TextField), mixed);
      await tester.pumpAndSettle();

      final controller =
          tester.widget<TextField>(find.byType(TextField)).controller!;
      expect(controller.text, mixed);
      expect(find.text(he.inputCounter(mixed.length, maxText)), findsOneWidget);
    });
  });
}
