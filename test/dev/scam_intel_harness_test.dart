// Feature 006, T672: tests of the DEVELOPMENT-ONLY scam-pattern UI harness.
//
// They cover every engine outcome as rendered (Hebrew RTL and English LTR),
// the inert citation, 200% text scaling, the FR-26-04 wording rule over every
// harness string, and the harness's isolation from the app build.

// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/scam_intel/pack_loader.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';
import 'package:phishguard/l10n/app_localizations.dart';

import '../../dev/scam_intel_harness/harness_app.dart';
import '../../dev/scam_intel_harness/harness_strings.dart';
import '../../dev/scam_intel_harness/synthetic_pack.dart';

/// A device date inside the harness rules' review window.
DateTime fixedClock() => DateTime.utc(2026, 12);

const harnessDir = 'dev/scam_intel_harness';

Future<void> pumpHarness(
  WidgetTester tester, {
  String language = 'he',
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = const Size(1200, 8000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: ScamIntelHarnessApp(initialLanguage: language, clock: fixedClock),
    ),
  );
}

Future<void> tapKey(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> chooseSample(WidgetTester tester, HarnessSample s) =>
    tapKey(tester, ValueKey('sample-${s.name}'));

Future<void> check(WidgetTester tester) =>
    tapKey(tester, const Key('harness-check'));

Future<void> option(WidgetTester tester, String key) async {
  await tapKey(tester, const Key('harness-options'));
  await tapKey(tester, Key(key));
}

Finder inResult(Finder f) =>
    find.descendant(of: find.byType(HarnessResultView), matching: f);

void main() {
  final he = HarnessStrings.he;
  final en = HarnessStrings.en;

  group('layout and languages', () {
    testWidgets('Hebrew is the default, right to left, with the banner', (tester) async {
      await pumpHarness(tester);
      expect(find.text(he.banner), findsOneWidget);
      final ctx = tester.element(find.byKey(const Key('harness-input')));
      expect(Directionality.of(ctx), TextDirection.rtl);
    });

    testWidgets('English is left to right; switching back restores Hebrew', (tester) async {
      await pumpHarness(tester);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text(en.banner), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byKey(const Key('harness-input')))),
        TextDirection.ltr,
      );
      await tester.tap(find.text('\u05E2\u05D1\u05E8\u05D9\u05EA'));
      await tester.pumpAndSettle();
      expect(find.text(he.banner), findsOneWidget);
    });

    testWidgets('nothing is checked until the user asks (FR-26-01)', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tierA);
      expect(find.byType(HarnessResultView), findsNothing);
    });

    testWidgets('an empty input asks for a message and shows no result', (tester) async {
      await pumpHarness(tester);
      await check(tester);
      expect(find.text(he.emptyInput), findsOneWidget);
      expect(find.byType(HarnessResultView), findsNothing);
    });
  });

  group('every outcome, rendered', () {
    testWidgets('tier A: the finding, its tier by word and icon, and the citation', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tierA);
      await check(tester);
      expect(find.byKey(const ValueKey('finding-syn-a-host')), findsOneWidget);
      expect(find.byKey(const ValueKey('tier-A')), findsOneWidget);
      expect(inResult(find.textContaining(he.tierATitle)), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is Icon && w.semanticLabel == he.tierA),
        findsOneWidget,
      );
      expect(inResult(find.textContaining('Synthetic Publisher')), findsWidgets);
      expect(inResult(find.textContaining('2027-04-29')), findsOneWidget);
      // The matched label is the rule's own artefact, never message text.
      expect(inResult(find.textContaining('parcel-a.synthetic.example')), findsOneWidget);
      expect(inResult(find.textContaining('/track')), findsNothing);
    });

    testWidgets('the citation address is plain text, never a tappable link', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tierA);
      await check(tester);
      final url = find.byKey(const ValueKey('citation-url-syn-a-host'));
      expect(url, findsOneWidget);
      expect(
        find.descendant(of: url, matching: find.textContaining('https://example.invalid/synthetic-publication')),
        findsOneWidget,
      );
      expect(find.ancestor(of: url, matching: find.byType(InkWell)), findsNothing);
      expect(find.ancestor(of: url, matching: find.byType(GestureDetector)), findsNothing);
    });

    testWidgets('tier B in Hebrew, with "a match is not proof"', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tierBHebrew);
      await check(tester);
      expect(find.byKey(const ValueKey('finding-syn-b-pay-link')), findsOneWidget);
      expect(find.byKey(const ValueKey('tier-B')), findsOneWidget);
      expect(
        inResult(find.textContaining(he.tierBExplain('Synthetic Publisher'))),
        findsOneWidget,
      );
      // A structural feature is worded, never shown as its pack code.
      expect(inResult(find.textContaining('${he.kindStructural}: ${he.featLink}')), findsOneWidget);
      expect(inResult(find.textContaining('has_link')), findsNothing);
    });

    testWidgets('tier B in Arabic', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tierBArabic);
      await check(tester);
      expect(find.byKey(const ValueKey('finding-syn-b-pay-link-ar')), findsOneWidget);
      expect(inResult(find.textContaining(he.langArabic)), findsOneWidget);
    });

    testWidgets('clause scoping: a warning in another sentence does not block the request', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.clauseMatch);
      await check(tester);
      expect(find.byKey(const ValueKey('finding-syn-b-code-request')), findsOneWidget);
    });

    testWidgets('clause scoping: a warning in the same sentence blocks it', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.clauseBlocked);
      await check(tester);
      expect(find.byKey(const Key('result-none')), findsOneWidget);
    });

    testWidgets('no documented pattern: says it does not mean safe', (tester) async {
      await pumpHarness(tester, language: 'en');
      await chooseSample(tester, HarnessSample.noMatch);
      await check(tester);
      expect(find.byKey(const Key('result-none')), findsOneWidget);
      expect(inResult(find.text(en.noneBody)), findsOneWidget);
      expect(find.byKey(const Key('result-pack')), findsOneWidget);
      expect(find.text(en.evaluatedOn('2026-12-01')), findsOneWidget);
    });

    testWidgets('over-long text: incomplete, with the reason, and no "none found" wording', (tester) async {
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tooLong);
      await check(tester);
      expect(find.byKey(const Key('result-incomplete')), findsOneWidget);
      expect(inResult(find.textContaining(he.limInputTruncated)), findsOneWidget);
      expect(find.byKey(const Key('result-none')), findsNothing);
      expect(find.text(he.noneBody), findsNothing);
    });

    testWidgets('no host parser: a message with a link is incomplete, even with a finding absent', (tester) async {
      await pumpHarness(tester);
      await option(tester, 'opt-host-parser');
      await chooseSample(tester, HarnessSample.tierA);
      await check(tester);
      expect(find.byKey(const Key('result-incomplete')), findsOneWidget);
      expect(inResult(find.textContaining(he.limHostParserUnavailable)), findsOneWidget);
      expect(find.byKey(const ValueKey('finding-syn-a-host')), findsNothing);
    });

    testWidgets('every rule past review: unavailable, never "none found"', (tester) async {
      await pumpHarness(tester);
      await option(tester, 'opt-expired-clock');
      await chooseSample(tester, HarnessSample.tierA);
      await check(tester);
      expect(find.byKey(const Key('result-unavailable')), findsOneWidget);
      expect(find.text(he.reasonAllRulesExpired), findsOneWidget);
      expect(find.text(he.unavailableNote), findsOneWidget);
      expect(find.text(he.noneBody), findsNothing);
    });

    testWidgets('a damaged pack: unavailable (integrity)', (tester) async {
      await pumpHarness(tester, language: 'en');
      await option(tester, 'opt-corrupt-pack');
      await chooseSample(tester, HarnessSample.noMatch);
      await check(tester);
      expect(find.byKey(const Key('result-unavailable')), findsOneWidget);
      expect(find.text(en.reasonInvalidPack), findsOneWidget);
    });

    testWidgets("the report names the link host parser it used: never the stand-in passed off as the app's", (tester) async {
      // On the desktop ada is unavailable, so the stand-in is used and named;
      // on Android the device test expects the app's own parser.
      expect(harnessHostParser.$2, HarnessHostParser.standIn);
      await pumpHarness(tester);
      await chooseSample(tester, HarnessSample.tierA);
      await check(tester);
      expect(
        tester.widget<Text>(find.byKey(const Key('result-host-parser'))).data,
        he.hostParserStandIn,
      );
      await option(tester, 'opt-host-parser');
      await check(tester);
      expect(
        tester.widget<Text>(find.byKey(const Key('result-host-parser'))).data,
        he.hostParserOff,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('host-parser-in-use'))).data,
        he.hostParserOff,
      );
    });

    testWidgets('on a phone-sized screen the result is scrolled into view after a check', (tester) async {
      // A Pixel 8: 1080 x 2400 physical pixels at 2.625, 411 x 914 logical.
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const ScamIntelHarnessApp(clock: fixedClock));
      await chooseSample(tester, HarnessSample.tierA);
      await check(tester);
      final top = tester.getTopLeft(find.byType(HarnessResultView)).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(914 / 2), reason: 'the result starts in the upper half of the screen');
    });

    testWidgets('200% text on a phone-width screen: every control fits across the screen', (tester) async {
      // Clipping throws nothing, so the geometry is checked: a chip label
      // that could not wrap ran off the side of a Pixel 8 at 200%.
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 2.625;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      const width = 1080 / 2.625;
      for (final language in ['he', 'en']) {
        await tester.pumpWidget(ScamIntelHarnessApp(initialLanguage: language, clock: fixedClock));
        await tester.pumpAndSettle();
        final controls = [
          for (final s in HarnessSample.values) find.byKey(ValueKey('sample-${s.name}')),
          find.byKey(const Key('harness-check')),
        ];
        final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
        for (final c in controls) {
          // The list builds lazily; the controls are in order, top to bottom.
          await tester.scrollUntilVisible(c, 120, scrollable: list);
          await tester.pumpAndSettle();
          final r = tester.getRect(c);
          expect(r.left, greaterThanOrEqualTo(-0.5), reason: '$language $c');
          expect(r.right, lessThanOrEqualTo(width + 0.5), reason: '$language $c');
          // And the label is all there: a chip fits by fading its one line.
          for (final p in tester.renderObjectList<RenderParagraph>(
            find.descendant(of: c, matching: find.byType(RichText)),
          )) {
            final oneLine = !p.softWrap || p.maxLines == 1;
            final cut = p.didExceedMaxLines ||
                (oneLine && p.getMaxIntrinsicWidth(double.infinity) > p.size.width + 0.5);
            expect(cut, isFalse, reason: '$language $c: label cut off');
          }
        }
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('no internal identifier is shown: lexicons and campaigns are worded, rule ids hidden', (tester) async {
      final pack = harnessPack();
      final rules = (pack['rules']! as List).cast<Map<String, Object?>>();
      final ids = <String>[
        for (final l in (pack['lexicons']! as List).cast<Map<String, Object?>>()) l['name']! as String,
        for (final r in rules)
          if (r['campaign'] case final String c) c,
        for (final r in rules) r['id']! as String,
        'harness-src-1',
      ];
      for (final language in ['he', 'en']) {
        final t = HarnessStrings.of(language);
        // A fresh tree per language: the same tree keeps its state, and
        // with it the language of the previous pass.
        await tester.pumpWidget(const SizedBox());
        for (final s in HarnessSample.values) {
          await pumpHarness(tester, language: language);
          await chooseSample(tester, s);
          await check(tester);
          final shown = [
            for (final w in tester.widgetList<Text>(find.byType(Text))) w.data ?? w.textSpan?.toPlainText() ?? '',
          ].join('\n');
          for (final id in ids) {
            expect(shown, isNot(contains(id)), reason: '$language ${s.name}: "$id" shown');
          }
          if (s == HarnessSample.tierBHebrew) {
            expect(shown, contains(t.lexiconNames['syn_pay_demand']));
          }
          if (s == HarnessSample.tierA) {
            expect(shown, contains(t.campaignNames['synthetic-parcel-campaign']));
          }
        }
      }
    });

    testWidgets('200% text scaling lays out every state without overflow', (tester) async {
      for (final language in ['he', 'en']) {
        for (final s in HarnessSample.values) {
          await pumpHarness(tester, language: language, textScale: 2);
          await chooseSample(tester, s);
          await check(tester);
          expect(tester.takeException(), isNull, reason: '$language ${s.name}');
          expect(find.byType(HarnessResultView), findsOneWidget);
        }
      }
    });
  });

  group('FR-27 development preview (T718, T719)', () {
    Finder preview(Finder f) => find.descendant(
      of: find.byKey(const ValueKey('evidence-section-dev')),
      matching: f,
    );

    for (final language in ['he', 'en']) {
      final app = lookupAppLocalizations(Locale(language));
      testWidgets('$language: the synthetic section is headed by the synthetic label', (tester) async {
        await pumpHarness(tester, language: language);
        await chooseSample(tester, HarnessSample.tierA);
        await check(tester);
        expect(find.byKey(const ValueKey('evidence-section-dev')), findsOneWidget);
        expect(preview(find.byKey(const Key('evidence-synthetic-label'))), findsOneWidget);
        expect(preview(find.text(app.evidenceSyntheticLabel)), findsOneWidget);
        // A match is a suspicious indicator, never a verified observation.
        expect(preview(find.text(app.evidenceClassIndicator)), findsWidgets);
        expect(preview(find.text(app.evidenceClassObservation)), findsNothing);
        // No level, no run offer, nothing sent.
        expect(find.byKey(const ValueKey('evidence-run-dev')), findsNothing);
      });

      testWidgets('$language: an incomplete check never says "none found" in the preview', (tester) async {
        await pumpHarness(tester, language: language);
        await chooseSample(tester, HarnessSample.tooLong);
        await check(tester);
        final t = HarnessStrings.of(language);
        expect(preview(find.text(t.noneBody)), findsNothing);
        expect(preview(find.text(t.incompleteBody)), findsOneWidget);
        expect(preview(find.byKey(const Key('evidence-synthetic-label'))), findsOneWidget);
      });

      testWidgets('$language: the preview text keeps the FR-26-04 wording rule', (tester) async {
        await pumpHarness(tester, language: language);
        for (final sample in HarnessSample.values) {
          await chooseSample(tester, sample);
          await check(tester);
          final texts = tester
              .widgetList<Text>(preview(find.byType(Text)))
              .map((w) => w.data ?? '')
              // The synthetic label is an accurate negation ("not real").
              .where((s) => s != app.evidenceSyntheticLabel);
          for (final text in texts) {
            final bad = language == 'en'
                ? RegExp(r'\b(safe|safety|malicious|verified|confirmed|fraudulent|fake|legitimate|genuine|authentic|trusted|trustworthy|risk|risky|dangerous|score)\b', caseSensitive: false).hasMatch(text)
                : ['בטוח', 'זדוני', 'מאומת', 'אומת', 'מאושר', 'מזויף', 'אמין', 'אמיתי', 'לגיטימי', 'סיכון', 'מסוכן', 'מרמה'].any(text.contains);
            // The engine's own negation ("does not mean safe") is allowed.
            final negation = text == HarnessStrings.of(language).noneBody;
            expect(bad && !negation, isFalse, reason: '${sample.name}: $text');
          }
        }
      });
    }

    test('the app never builds a synthetic section', () {
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        expect(f.readAsStringSync().contains('synthetic: true'), isFalse, reason: f.path);
      }
    });
  });

  group('wording (FR-26-04) over every harness string', () {
    final prohibitedEn = RegExp(
      r'\b(safe|safety|malicious|verified|confirmed|fraudulent|fake|legitimate|genuine|authentic|trusted|trustworthy|risk|risky|dangerous|score)\b',
      caseSensitive: false,
    );
    // Hebrew: safe, malicious, verified (two forms), confirmed, forged (two
    // forms), trustworthy, genuine, legitimate, risk, dangerous, deceit.
    const prohibitedHe = [
      '\u05D1\u05D8\u05D5\u05D7',
      '\u05D6\u05D3\u05D5\u05E0\u05D9',
      '\u05DE\u05D0\u05D5\u05DE\u05EA',
      '\u05D0\u05D5\u05DE\u05EA',
      '\u05DE\u05D0\u05D5\u05E9\u05E8',
      '\u05DE\u05D6\u05D5\u05D9\u05E3',
      '\u05DE\u05D6\u05D5\u05D9\u05E4\u05EA',
      '\u05D0\u05DE\u05D9\u05DF',
      '\u05D0\u05DE\u05D9\u05EA\u05D9',
      '\u05DC\u05D2\u05D9\u05D8\u05D9\u05DE\u05D9',
      '\u05E1\u05D9\u05DB\u05D5\u05DF',
      '\u05DE\u05E1\u05D5\u05DB\u05DF',
      '\u05DE\u05E8\u05DE\u05D4',
    ];
    final negationEn = RegExp(r'\b(not|never|no)\b', caseSensitive: false);
    const negationHe = ['\u05D0\u05D9\u05DF', '\u05DC\u05D0', '\u05D0\u05D9\u05E0\u05D5', '\u05D0\u05D9\u05E0\u05D4'];

    bool prohibited(String code, String s) => code == 'en'
        ? prohibitedEn.hasMatch(s)
        : prohibitedHe.any(s.contains);

    bool negated(String code, String s) =>
        code == 'en' ? negationEn.hasMatch(s) : negationHe.any(s.contains);

    test('both tables define the same keys, none empty', () {
      expect(he.enumerate().keys.toSet(), en.enumerate().keys.toSet());
      for (final t in [he, en]) {
        for (final e in t.enumerate().entries) {
          expect(e.value.trim(), isNotEmpty, reason: '${t.code} ${e.key}');
        }
      }
    });

    for (final t in [HarnessStrings.he, HarnessStrings.en]) {
      test('${t.code}: a prohibited word appears only in an allow-listed negation or attribution', () {
        for (final e in t.enumerate().entries) {
          if (!prohibited(t.code, e.value)) continue;
          final allowed = HarnessStrings.negationKeys.contains(e.key) ||
              HarnessStrings.attributedKeys.contains(e.key);
          expect(allowed, isTrue, reason: '${t.code} ${e.key}: ${e.value}');
        }
      });

      test('${t.code}: every allow-listed negation really negates', () {
        for (final key in HarnessStrings.negationKeys) {
          expect(negated(t.code, t.enumerate()[key]!), isTrue, reason: key);
        }
      });
    }

    test('the prohibited-word check catches an assertion (the test can fail)', () {
      expect(prohibited('en', 'This message is safe.'), isTrue);
      expect(prohibited('en', 'Verified sender'), isTrue);
      expect(prohibited('he', '\u05D4\u05D4\u05D5\u05D3\u05E2\u05D4 \u05D1\u05D8\u05D5\u05D7\u05D4'), isTrue);
      expect(prohibited('he', '\u05E9\u05D5\u05DC\u05D7 \u05DE\u05D0\u05D5\u05DE\u05EA'), isTrue);
      expect(prohibited('en', 'A match is not proof.'), isFalse);
    });
  });

  group('isolation from the app (FR-26-18)', () {
    List<File> harnessFiles() => Directory(harnessDir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    test('the harness lives outside lib/, and nothing in lib/ refers to it', () {
      expect(Directory(harnessDir).existsSync(), isTrue);
      expect(harnessFiles(), isNotEmpty);
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
        final text = f.readAsStringSync();
        expect(text.contains('scam_intel_harness'), isFalse, reason: f.path);
        expect(text.contains('/dev/'), isFalse, reason: f.path);
      }
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('scam_intel_harness'), isFalse);
      // No asset or path entry names the harness directory (URLs such as
      // dart.dev/... in comments are not paths).
      expect(RegExp(r'^\s*-\s*dev/', multiLine: true).hasMatch(pubspec), isFalse);
    });

    test('the app entry point is still lib/main.dart and does not import the engine', () {
      final main = File('lib/main.dart').readAsStringSync();
      expect(main.contains('scam_intel'), isFalse);
    });

    test('the harness imports only Flutter, the engine, the FR-27 section card and its own files', () {
      final allowed = RegExp(
        r'^(dart:(convert|typed_data)|package:flutter/material\.dart|package:phishguard/features/evidence/(evidence_model|evidence_section_card)\.dart|package:phishguard/l10n/app_localizations\.dart|package:flutter_localizations/flutter_localizations\.dart|package:phishguard/domain/scam_intel/[a-z_]+\.dart|package:phishguard/data/scam_intel/pack_loader\.dart|package:phishguard/data/intel/ada_host_parser\.dart|package:phishguard/domain/intel/hostname/whatwg_host_parser\.dart|[a-z_]+\.dart)$',
      );
      for (final f in harnessFiles()) {
        for (final m in RegExp(r"^import\s+'([^']+)'", multiLine: true)
            .allMatches(f.readAsStringSync())) {
          expect(allowed.hasMatch(m.group(1)!), isTrue, reason: '${f.path}: ${m.group(1)}');
        }
      }
    });

    test('the harness pack is synthetic, and the production loader refuses it', () {
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(harnessPack())));
      final production = loadRulePack(bytes, expectedSha256: sha256Hex(bytes));
      expect(production, isA<PackLoadFailure>());
      expect((production as PackLoadFailure).problem, PackProblem.syntheticPackInProduction);
      expect(
        loadRulePack(bytes, expectedSha256: sha256Hex(bytes), allowSynthetic: true),
        isA<LoadedPack>(),
      );
    });

    test('every host and address in the harness pack uses a reserved name', () {
      final json = jsonEncode(harnessPack());
      final hosts = RegExp(r'[a-z0-9-]+(\.[a-z0-9-]+)+').allMatches(json).map((m) => m.group(0)!);
      for (final h in hosts.where((h) => RegExp('[a-z]').hasMatch(h.split('.').last))) {
        expect(h.endsWith('.example') || h.endsWith('.invalid'), isTrue, reason: h);
      }
      for (final s in HarnessSample.values) {
        for (final m in RegExp(r'https://([^/\s]+)').allMatches(s.text)) {
          final host = m.group(1)!;
          expect(host.endsWith('.example') || host.endsWith('.invalid'), isTrue, reason: host);
        }
      }
    });
  });
}
