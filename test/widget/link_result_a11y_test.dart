// T432: accessibility of the two new FR-24 screens (NFR-08, NFR-09).
//
// The flow reuses `AppWidgets`, so the guarantees hold by construction rather
// than screen by screen. These tests assert that they actually do hold here,
// because "it reuses the shared widgets" is the kind of claim that quietly
// stops being true.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/data/urlcheck/url_check_dtos.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/linkcheck/link_input_screen.dart';
import 'package:phishguard/features/linkcheck/link_result_screen.dart';

import '../support/harness.dart';

List<Override> resultOverrides() {
  return <Override>[
    ...linkCheckOverrides(),
    urlCheckServiceProvider.overrideWith(_StubService.new),
  ];
}

class _StubService extends UrlCheckService {
  @override
  UrlCheckAttempt build() => UrlCheckAttempt(
        state: UrlCheckDone(urlCheckResultFromJson(validCheckUrlJson())),
        requestId: 'stub',
      );
}

void main() {
  group('tap targets meet the 48 px minimum', () {
    testWidgets('on the paste screen', (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      for (final type in <Type>[FilledButton, OutlinedButton]) {
        for (final element in find.byType(type).evaluate()) {
          expect(
            tester.getSize(find.byWidget(element.widget)).height,
            greaterThanOrEqualTo(kMinTapTarget),
            reason: '$type is shorter than $kMinTapTarget px',
          );
        }
      }
    });

    testWidgets('on the findings screen', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
      );
      for (final type in <Type>[FilledButton, OutlinedButton]) {
        for (final element in find.byType(type).evaluate()) {
          expect(
            tester.getSize(find.byWidget(element.widget)).height,
            greaterThanOrEqualTo(kMinTapTarget),
          );
        }
      }
    });
  });

  group('every action carries a text label for TalkBack', () {
    testWidgets('on the paste screen', (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
      );
      // Not icon-only: each button has a visible, readable label.
      expect(find.text(he.linkConsentConfirmAction), findsOneWidget);
      expect(find.text(he.reportBackHomeAction), findsOneWidget);
    });

    testWidgets('on the findings screen', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
      );
      expect(find.text(he.linkResultNewCheckAction), findsOneWidget);
      expect(find.text(he.reportBackHomeAction), findsOneWidget);
    });

    testWidgets('decorative icons are excluded from semantics', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
      );
      // The finding bullets and notice icons carry no meaning of their own; a
      // screen reader must not announce them.
      expect(find.byType(ExcludeSemantics), findsWidgets);
    });

    testWidgets('section headings are announced as headers', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
      );
      final headers = tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) => s.properties.header ?? false);
      expect(headers, isNotEmpty);
    });
  });

  group('the layout survives 200% font scaling', () {
    testWidgets('the paste screen does not overflow', (tester) async {
      await pumpScreen(
        tester,
        const LinkInputScreen(),
        overrides: linkCheckOverrides(),
        textScaler: const TextScaler.linear(2),
      );
      // The screen scrolls, so nothing is clipped and the confirm action is
      // still reachable.
      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(find.text(he.linkConsentConfirmAction), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the findings screen does not overflow', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
        textScaler: const TextScaler.linear(2),
      );
      expect(find.byType(SingleChildScrollView), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });

  group('the host is protected from bidi reordering (NFR-14)', () {
    testWidgets('the domain sits inside a bidi isolate', (tester) async {
      // Inside a right-to-left run an unisolated host can display with its
      // labels reordered, making one domain look like another. The isolate
      // characters are the defence, and they must actually be present.
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
      );
      final isolated = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? '').contains('evil.ru') &&
            (w.data ?? '').codeUnits.contains(0x2068) &&
            (w.data ?? '').codeUnits.contains(0x2069),
      );
      expect(isolated, findsWidgets);
    });

    testWidgets('the domain is rendered left-to-right', (tester) async {
      await pumpScreen(
        tester,
        const LinkResultScreen(),
        overrides: resultOverrides(),
      );
      final ltr = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? '').contains('evil.ru') &&
            w.textDirection == TextDirection.ltr,
      );
      expect(ltr, findsWidgets);
    });
  });
}
