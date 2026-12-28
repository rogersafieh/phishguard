// FR-29 (PRD Amendment 006): the in-app interface language switch.
//
// Checks, on the real app root and router:
// - Hebrew right to left by default, English left to right after switching;
// - the choice survives a restart (a fresh ProviderScope over the same
//   preferences), and only the language code is stored;
// - accessibility: a bilingual label, 48 x 48 targets, a radio group with
//   its selection exposed, contrast, and 200% text without overflow;
// - message text keeps its own direction in either interface.

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/harness.dart';

final en = AppLocalizationsEn();

Future<SharedPreferences> freshPreferences([
  Map<String, Object> values = const <String, Object>{},
]) async {
  SharedPreferences.setMockInitialValues(values);
  return await SharedPreferences.getInstance();
}

/// Starts the app the way `main()` does, over [preferences].
Future<void> startApp(
  WidgetTester tester,
  SharedPreferences preferences, {
  double textScale = 1,
}) async {
  if (textScale != 1) {
    // The app root builds its MediaQuery from the view, so the scale is set
    // where the platform would set it.
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      // A new key forces a cold start, as a process restart would.
      key: UniqueKey(),
      overrides: [
        ...offlineSafeOverrides(),
        languagePreferenceStoreProvider.overrideWithValue(
          LanguagePreferenceStore(preferences),
        ),
      ],
      child: PhishGuardApp(router: createAppRouter()),
    ),
  );
  await tester.pumpAndSettle();
}

TextDirection directionAt(WidgetTester tester, Finder finder) =>
    Directionality.of(tester.element(finder));

/// A home-screen line that exists in one language only. Since Feature 010
/// the title is the app's name in both languages, so the intro line tells the
/// languages apart.
Finder title(String text) => find.text(text);

Future<void> pickLanguage(WidgetTester tester, String code) async {
  await tester.tap(find.byKey(const Key('language-button')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(Key('language-option-$code')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Hebrew, right to left, is the default', (tester) async {
    await startApp(tester, await freshPreferences());
    expect(title(he.homeIntro), findsOneWidget);
    expect(directionAt(tester, title(he.homeIntro)), TextDirection.rtl);
  });

  testWidgets('switching to English lays the app out left to right',
      (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);

    await pickLanguage(tester, 'en');

    expect(title(en.homeIntro), findsOneWidget);
    expect(title(he.homeIntro), findsNothing);
    expect(directionAt(tester, title(en.homeIntro)), TextDirection.ltr);
    // The sheet closed after the choice.
    expect(find.byKey(const Key('language-option-en')), findsNothing);
    // Only the code is stored.
    expect(preferences.getKeys(), <String>{uiLanguageKey});
    expect(preferences.getString(uiLanguageKey), 'en');
  });

  testWidgets('the choice survives a restart, and Hebrew can be restored',
      (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);
    await pickLanguage(tester, 'en');

    // Restart: a new scope reads the stored choice before the first frame.
    await startApp(tester, preferences);
    expect(title(en.homeIntro), findsOneWidget);
    expect(directionAt(tester, title(en.homeIntro)), TextDirection.ltr);

    await pickLanguage(tester, 'he');
    expect(title(he.homeIntro), findsOneWidget);
    expect(directionAt(tester, title(he.homeIntro)), TextDirection.rtl);

    await startApp(tester, preferences);
    expect(title(he.homeIntro), findsOneWidget);
    expect(preferences.getString(uiLanguageKey), 'he');
  });

  testWidgets('a stored value this version does not offer starts in Hebrew',
      (tester) async {
    await startApp(tester, await freshPreferences({uiLanguageKey: 'fr'}));
    expect(title(he.homeIntro), findsOneWidget);
  });

  group('accessibility', () {
    testWidgets('the button is labelled in both languages, in both languages',
        (tester) async {
      final preferences = await freshPreferences();
      await startApp(tester, preferences);
      expect(find.byTooltip('שפה · Language'), findsOneWidget);
      await pickLanguage(tester, 'en');
      expect(find.byTooltip('Language · שפה'), findsOneWidget);
    });

    testWidgets('the button is at least 48 x 48', (tester) async {
      await startApp(tester, await freshPreferences());
      final size = tester.getSize(find.byKey(const Key('language-button')));
      expect(size.width, greaterThanOrEqualTo(kMinTapTarget));
      expect(size.height, greaterThanOrEqualTo(kMinTapTarget));
    });

    for (final code in <String>['he', 'en']) {
      testWidgets('home and the picker meet the guidelines ($code)',
          (tester) async {
        final preferences = await freshPreferences({uiLanguageKey: code});
        await startApp(tester, preferences);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        await tester.tap(find.byKey(const Key('language-button')));
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      });
    }

    testWidgets('the options are a radio group exposing the selection',
        (tester) async {
      final handle = tester.ensureSemantics();
      await startApp(tester, await freshPreferences());
      await tester.tap(find.byKey(const Key('language-button')));
      await tester.pumpAndSettle();

      // The radio's semantics are merged into its tile; read them there.
      SemanticsNode option(String code) => tester.getSemantics(
            find.descendant(
              of: find.byKey(Key('language-option-$code')),
              matching: find.byType(Radio<AppLanguage>),
            ),
          );
      expect(
        option('he'),
        isSemantics(
          label: '${he.languageNameHebrew}\n${he.languageHebrewDescription}',
          isChecked: true,
          isSelected: true,
          hasCheckedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(
        option('en'),
        isSemantics(
          isChecked: false,
          isSelected: false,
          hasCheckedState: true,
          isInMutuallyExclusiveGroup: true,
          hasTapAction: true,
        ),
      );
      expect(option('en').label, contains('English'));
      handle.dispose();
    });

    testWidgets('the endonyms carry their own locale', (tester) async {
      await startApp(tester, await freshPreferences());
      await tester.tap(find.byKey(const Key('language-button')));
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(find.text('English')).locale,
          const Locale('en'));
      expect(
        tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('language-option-he')),
                matching: find.text('עברית'),
              ),
            )
            .locale,
        const Locale('he'),
      );
    });

    for (final code in <String>['he', 'en']) {
      testWidgets('200% text: home and the picker do not overflow ($code)',
          (tester) async {
        await startApp(
          tester,
          await freshPreferences({uiLanguageKey: code}),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('language-button')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('language-option-en')), findsOneWidget);
      });
    }
  });

  group('message text keeps its own direction', () {
    Future<void> typeIntoInput(WidgetTester tester, String text) async {
      await tester.tap(find.byKey(const Key('home-check-message')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
    }

    testWidgets('English text is left to right in the Hebrew interface',
        (tester) async {
      await startApp(tester, await freshPreferences());
      await typeIntoInput(tester, 'Your parcel is waiting');
      expect(
        tester.widget<TextField>(find.byType(TextField)).textDirection,
        TextDirection.ltr,
      );
    });

    testWidgets('Hebrew text is right to left in the English interface',
        (tester) async {
      await startApp(tester, await freshPreferences({uiLanguageKey: 'en'}));
      await typeIntoInput(tester, 'החבילה שלך ממתינה');
      expect(
        tester.widget<TextField>(find.byType(TextField)).textDirection,
        TextDirection.rtl,
      );
    });

    testWidgets('an empty field follows the interface', (tester) async {
      await startApp(tester, await freshPreferences({uiLanguageKey: 'en'}));
      await tester.tap(find.byKey(const Key('home-check-message')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).textDirection,
        TextDirection.ltr,
      );
    });
  });
}
