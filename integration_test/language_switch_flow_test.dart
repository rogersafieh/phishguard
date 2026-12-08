// FR-29 (PRD Amendment 006): the interface language switch on a device.
//
// Uses the device's real preferences store, as `main()` does:
//   Hebrew (RTL) by default → switch to English (LTR) → restart (a new
//   provider scope that reads the stored choice) → still English → message
//   text keeps its own direction → switch back to Hebrew → restart → Hebrew.
//
// The test leaves the preference as it found it. Screenshots: with
// `--dart-define=LANGUAGE_SHOTS=true` it prints `LANGUAGE_SHOT:<name>` and
// holds the view for a few seconds for a host-side `adb exec-out screencap`.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:phishguard/l10n/app_localizations_he.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/harness.dart' show offlineSafeOverrides;

const bool kShots = bool.fromEnvironment('LANGUAGE_SHOTS');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final he = AppLocalizationsHe();
  final en = AppLocalizationsEn();

  Future<void> shot(String name) async {
    if (!kShots) return;
    debugPrint('LANGUAGE_SHOT:$name');
    await Future<void>.delayed(const Duration(seconds: 4));
  }

  /// Starts the app as `main()` does: the store is read before the first
  /// frame. A new key makes each call a cold start.
  Future<void> start(WidgetTester tester) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.reload();
    await tester.pumpWidget(
      ProviderScope(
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

  // Since Feature 010 the home title is the app's name in both languages, so
  // the intro line, which exists in one language only, tells them apart.
  Finder title(String text) => find.text(text);

  TextDirection direction(WidgetTester tester, Finder finder) =>
      Directionality.of(tester.element(finder));

  Future<void> pick(WidgetTester tester, String code) async {
    await tester.tap(find.byKey(const Key('language-button')));
    await tester.pumpAndSettle();
    await shot('picker-from-${code == 'en' ? 'he' : 'en'}');
    await tester.tap(find.byKey(Key('language-option-$code')));
    await tester.pumpAndSettle();
  }

  testWidgets('switch, restart, and switch back', (tester) async {
    final preferences = await SharedPreferences.getInstance();
    final before = preferences.getString(uiLanguageKey);
    await preferences.remove(uiLanguageKey);
    addTearDown(() async {
      if (before == null) {
        await preferences.remove(uiLanguageKey);
      } else {
        await preferences.setString(uiLanguageKey, before);
      }
    });

    await start(tester);
    expect(title(he.homeIntro), findsOneWidget);
    expect(direction(tester, title(he.homeIntro)), TextDirection.rtl);
    await shot('home-he');

    await pick(tester, 'en');
    expect(title(en.homeIntro), findsOneWidget);
    expect(direction(tester, title(en.homeIntro)), TextDirection.ltr);
    expect(preferences.getString(uiLanguageKey), 'en');
    await shot('home-en');

    // Restart.
    await start(tester);
    expect(title(en.homeIntro), findsOneWidget);
    expect(direction(tester, title(en.homeIntro)), TextDirection.ltr);

    // A Hebrew message stays right to left in the English interface.
    await tester.tap(find.byType(FilledButton).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'החבילה שלך ממתינה');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).textDirection,
      TextDirection.rtl,
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await shot('input-en-hebrew-message');
    // The Android back action (the input screen has no app-bar arrow).
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await pick(tester, 'he');
    expect(title(he.homeIntro), findsOneWidget);
    expect(direction(tester, title(he.homeIntro)), TextDirection.rtl);

    // Restart again.
    await start(tester);
    expect(title(he.homeIntro), findsOneWidget);
    expect(preferences.getString(uiLanguageKey), 'he');
  });
}
