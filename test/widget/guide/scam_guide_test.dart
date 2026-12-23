// Feature 015 (FR-33), T006: the scam types guide, list and page.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/features/guide/scam_guide_screen.dart';
import 'package:phishguard/features/guide/scam_type_screen.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/harness.dart';

/// The guide with the list at `/guide`, the page at `/guide/:id`, and
/// stand-ins for the quiz and help routes it links to.
Future<GoRouter> pumpGuide(
  WidgetTester tester, {
  String initial = '/guide',
  Locale locale = const Locale('he'),
}) async {
  final router = GoRouter(
    initialLocation: initial,
    routes: <RouteBase>[
      GoRoute(
        path: '/guide',
        builder: (context, state) => const ScamGuideScreen(),
        routes: <RouteBase>[
          GoRoute(
            path: ':id',
            builder: (context, state) =>
                ScamTypeScreen(typeId: state.pathParameters['id'] ?? ''),
          ),
        ],
      ),
      GoRoute(
        path: '/quiz',
        builder: (context, state) =>
            const Scaffold(body: Text('quiz stand-in')),
      ),
      GoRoute(
        path: '/help',
        builder: (context, state) =>
            const Scaffold(body: Text('help stand-in')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: router,
        locale: locale,
        theme: appTheme,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  final bank = scamTypeById('bank')!;

  Future<void> tapKey(WidgetTester tester, String key) async {
    await tester.scrollUntilVisible(
      find.byKey(Key(key)),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  testWidgets('lists every scam type with its summary', (tester) async {
    await pumpGuide(tester);
    expect(find.text(he.guideTitle), findsOneWidget);
    for (final type in kScamTypes) {
      await tester.scrollUntilVisible(
        find.byKey(Key('guide-type-${type.id}')),
        200,
      );
      expect(find.text(type.title.he), findsOneWidget);
      expect(find.text(type.summary.he), findsOneWidget);
    }
  });

  testWidgets('tapping a type opens its page, and back returns', (
    tester,
  ) async {
    final router = await pumpGuide(tester);
    await tapKey(tester, 'guide-type-bank');

    expect(find.text(bank.title.he), findsOneWidget); // app bar
    expect(find.byKey(const Key('guide-summary')), findsOneWidget);
    expect(find.text(he.guideExampleHeading), findsOneWidget);
    expect(find.text(bank.signs.first.he), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('guide-type-bank')), findsOneWidget);
  });

  testWidgets('the page shows the signs, the steps and the limit notice', (
    tester,
  ) async {
    await pumpGuide(tester, initial: '/guide/bank');
    for (final sign in bank.signs) {
      expect(find.text(sign.he), findsOneWidget);
    }
    for (final step in bank.steps) {
      await tester.scrollUntilVisible(find.text(step.he), 200);
      expect(find.text(step.he), findsOneWidget);
    }
    await tester.scrollUntilVisible(find.text(he.guideLimitNotice), 200);
    expect(find.text(he.guideLimitNotice), findsOneWidget);
  });

  testWidgets('the example address is plain text, never a link', (
    tester,
  ) async {
    await pumpGuide(tester, initial: '/guide/bank');
    final example = find.byKey(const Key('guide-example'));
    expect(example, findsOneWidget);
    expect(
      find.ancestor(of: example, matching: find.byType(InkWell)),
      findsNothing,
    );
    expect(
      find.ancestor(of: example, matching: find.byType(GestureDetector)),
      findsNothing,
    );
  });

  testWidgets('links to the quiz', (tester) async {
    await pumpGuide(tester, initial: '/guide/bank');
    await tapKey(tester, 'guide-practise');
    expect(find.text('quiz stand-in'), findsOneWidget);
  });

  testWidgets('links to the help screen', (tester) async {
    await pumpGuide(tester, initial: '/guide/bank');
    await tapKey(tester, 'guide-help');
    expect(find.text('help stand-in'), findsOneWidget);
  });

  testWidgets('an unknown id says so and offers the list', (tester) async {
    await pumpGuide(tester, initial: '/guide/nope');
    expect(find.byKey(const Key('guide-not-found')), findsOneWidget);
    await tapKey(tester, 'guide-back-to-list');
    expect(find.byKey(const Key('guide-type-parcel')), findsOneWidget);
  });

  testWidgets('works in English, left to right', (tester) async {
    final en = AppLocalizationsEn();
    await pumpGuide(tester, initial: '/guide/bank', locale: const Locale('en'));
    expect(find.text(bank.title.en), findsOneWidget);
    expect(find.text(en.guideSignsHeading), findsOneWidget);
    final element = tester.element(find.byKey(const Key('guide-summary')));
    expect(Directionality.of(element), TextDirection.ltr);
  });

  testWidgets('list and page meet the accessibility guidelines', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpScreen(tester, const ScamGuideScreen());
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await pumpScreen(tester, const ScamTypeScreen(typeId: 'bank'));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('200% text: nothing overflows', (tester) async {
    await pumpScreen(
      tester,
      const ScamTypeScreen(typeId: 'investment'),
      textScaler: const TextScaler.linear(2),
    );
    expect(tester.takeException(), isNull);
  });
}
