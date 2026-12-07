// Feature 006, T672: the development harness, end to end ON A DEVICE.
//
// HOW TO RUN: `flutter test integration_test/scam_intel_harness_device_test.dart
// -d <android device or emulator>`. Not part of the headless `flutter test`.
//
// What this adds over test/dev/scam_intel_harness_test.dart: the link host
// parser is the app's own (the vendored ada library over dart:ffi, as Feature
// 005 uses it), so tier A host matching goes through the parser the app
// ships; and the screen is a phone screen, scrolled like one. Synthetic rules
// only; no network; nothing stored.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../dev/scam_intel_harness/harness_app.dart';
import '../dev/scam_intel_harness/harness_strings.dart';
import '../dev/scam_intel_harness/synthetic_pack.dart';

/// A finder inside the harness's own result view. The FR-27 preview below it
/// repeats some of the same sentences, by design.
Finder inResult(Finder f) =>
    find.descendant(of: find.byType(HarnessResultView), matching: f);

/// A device date inside the harness rules' review window.
DateTime fixedClock() => DateTime.utc(2026, 12, 7);

Finder get _list => find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

Future<void> launch(WidgetTester tester, {String language = 'he'}) async {
  await tester.pumpWidget(
    ScamIntelHarnessApp(initialLanguage: language, clock: fixedClock),
  );
  await tester.pumpAndSettle();
}

/// Scrolls [f] into view, wherever it is: the list builds lazily, so an item
/// far above or below the viewport may not exist until scrolled to.
Future<void> reveal(WidgetTester tester, Finder f) async {
  // Down first (content moves up), then up; each bounded.
  for (final dy in [-150.0, 150.0]) {
    for (var i = 0; i < 40 && f.evaluate().isEmpty; i++) {
      await tester.drag(_list, Offset(0, dy));
      await tester.pump();
    }
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, Key key) async {
  await reveal(tester, find.byKey(key));
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> checkSample(WidgetTester tester, HarnessSample s) async {
  await tapKey(tester, ValueKey('sample-${s.name}'));
  await tapKey(tester, const Key('harness-check'));
}

Future<void> toggleOption(WidgetTester tester, String key) async {
  await tapKey(tester, const Key('harness-options'));
  await tapKey(tester, Key(key));
}

String textOf(WidgetTester tester, Key key) =>
    tester.widget<Text>(find.byKey(key)).data!;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final he = HarnessStrings.he;
  final en = HarnessStrings.en;

  testWidgets("the app's own host parser (ada) is loaded on this device", (
    tester,
  ) async {
    expect(harnessHostParser.$2, HarnessHostParser.native);
    final host = harnessHostParser.$1.parse(
      'https://PARCEL-A.Synthetic.Example./track',
    );
    // WHATWG host parsing lowercases; ada keeps the trailing dot.
    expect(host?.hostname, 'parcel-a.synthetic.example.');
    await launch(tester);
    await tapKey(tester, const Key('harness-options'));
    expect(
      textOf(tester, const Key('host-parser-in-use')),
      he.hostParserNative,
    );
  });

  testWidgets('Hebrew first, right to left; English left to right', (
    tester,
  ) async {
    await launch(tester);
    expect(find.text(he.banner), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byKey(const Key('harness-input')))),
      TextDirection.rtl,
    );
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text(en.banner), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byKey(const Key('harness-input')))),
      TextDirection.ltr,
    );
  });

  testWidgets('tier A through the native parser, with a plain-text citation', (
    tester,
  ) async {
    await launch(tester);
    await checkSample(tester, HarnessSample.tierA);
    await reveal(tester, find.byKey(const ValueKey('finding-syn-a-host')));
    expect(find.byKey(const ValueKey('tier-A')), findsOneWidget);
    await reveal(tester, find.byKey(const Key('result-host-parser')));
    expect(
      textOf(tester, const Key('result-host-parser')),
      he.hostParserNative,
    );
    final citation = find.byKey(const ValueKey('citation-url-syn-a-host'));
    await reveal(tester, citation);
    expect(
      find.ancestor(of: citation, matching: find.byType(InkWell)),
      findsNothing,
    );
  });

  testWidgets('every other outcome, in Hebrew', (tester) async {
    await launch(tester);
    final expected = <HarnessSample, Key>{
      HarnessSample.tierBHebrew: const ValueKey('finding-syn-b-pay-link'),
      HarnessSample.tierBArabic: const ValueKey('finding-syn-b-pay-link-ar'),
      HarnessSample.clauseMatch: const ValueKey('finding-syn-b-code-request'),
      HarnessSample.clauseBlocked: const Key('result-none'),
      HarnessSample.noMatch: const Key('result-none'),
      HarnessSample.tooLong: const Key('result-incomplete'),
    };
    for (final MapEntry(key: sample, value: key) in expected.entries) {
      await checkSample(tester, sample);
      await reveal(tester, find.byKey(key));
      expect(find.byKey(key), findsOneWidget, reason: sample.name);
      if (key == const Key('result-none')) {
        expect(inResult(find.text(he.noneBody)), findsOneWidget);
      }
    }
  });

  testWidgets('no host parser, an expired pack and a damaged pack', (
    tester,
  ) async {
    await launch(tester, language: 'en');
    await toggleOption(tester, 'opt-host-parser');
    await checkSample(tester, HarnessSample.tierA);
    await reveal(tester, find.byKey(const Key('result-incomplete')));
    // Limitations are listed with a bullet.
    expect(
      inResult(find.textContaining(en.limHostParserUnavailable)),
      findsOneWidget,
    );
    expect(textOf(tester, const Key('result-host-parser')), en.hostParserOff);

    await tapKey(tester, const Key('opt-host-parser'));
    await tapKey(tester, const Key('opt-expired-clock'));
    await tapKey(tester, const Key('harness-check'));
    await reveal(tester, find.byKey(const Key('result-unavailable')));
    expect(inResult(find.text(en.reasonAllRulesExpired)), findsOneWidget);

    await tapKey(tester, const Key('opt-expired-clock'));
    await tapKey(tester, const Key('opt-corrupt-pack'));
    await tapKey(tester, const Key('harness-check'));
    await reveal(tester, find.byKey(const Key('result-unavailable')));
    expect(inResult(find.text(en.reasonInvalidPack)), findsOneWidget);
  });
}
