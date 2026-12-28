// Feature 018 (FR-36): the display settings screen (S13), on the real app root
// and router: the choice applies to the whole app at once, survives a restart,
// and nothing but two short codes is stored.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/app.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/display/display_settings.dart';
import 'package:phishguard/features/display/display_settings_controller.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/harness.dart';

final AppLocalizationsEn en = AppLocalizationsEn();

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
  String location = '/display',
  double deviceTextScale = 1,
}) async {
  if (deviceTextScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = deviceTextScale;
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
        displayPreferenceStoreProvider.overrideWithValue(
          DisplayPreferenceStore(preferences),
        ),
      ],
      child: PhishGuardApp(router: createAppRouter(initialLocation: location)),
    ),
  );
  await tester.pumpAndSettle();
}

Brightness brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first)).brightness;

double textScale(WidgetTester tester) =>
    MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).first))
        .scale(10) /
    10;

Future<void> choose(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows both groups with the defaults selected', (tester) async {
    await startApp(tester, await freshPreferences());

    expect(find.text(he.displayTitle), findsOneWidget);
    expect(find.text(he.displayModeHeading), findsOneWidget);
    expect(find.text(he.displayTextHeading), findsOneWidget);
    expect(find.text(he.displayModeSystem), findsOneWidget);
    expect(find.text(he.displayModeLight), findsOneWidget);
    expect(find.text(he.displayModeDark), findsOneWidget);
    expect(find.text(he.displayTextStandard), findsOneWidget);
    expect(find.text(he.displayTextLarge), findsOneWidget);
    expect(find.text(he.displayTextLarger), findsOneWidget);
    expect(find.text(he.displayTextCapNotice), findsOneWidget);
    expect(find.text(he.displayStoredNotice), findsOneWidget);
    final tile = tester.widget<RadioListTile<DisplayMode>>(
      find.byKey(const Key('display-mode-system')),
    );
    expect(tile.selected, isTrue);
  });

  testWidgets('"reset" is disabled while everything is the default', (
    tester,
  ) async {
    await startApp(tester, await freshPreferences());

    final reset = tester.widget<AppSecondaryButton>(
      find.byKey(const Key('display-reset')),
    );
    expect(reset.onPressed, isNull);
  });

  testWidgets('choosing dark turns the whole app dark at once', (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);
    expect(brightness(tester), Brightness.light);

    await choose(tester, 'display-mode-dark');

    expect(brightness(tester), Brightness.dark);
    expect(preferences.getString(displayModeKey), 'dark');
  });

  testWidgets('choosing light keeps it light', (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);

    await choose(tester, 'display-mode-dark');
    await choose(tester, 'display-mode-light');

    expect(brightness(tester), Brightness.light);
    expect(preferences.getString(displayModeKey), 'light');
  });

  testWidgets('choosing a text size scales the text at once', (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);
    expect(textScale(tester), 1);

    await choose(tester, 'display-text-large');
    expect(textScale(tester), 1.25);

    await choose(tester, 'display-text-larger');
    expect(textScale(tester), 1.5);
    expect(preferences.getString(textSizeKey), 'larger');

    await choose(tester, 'display-text-standard');
    expect(textScale(tester), 1);
  });

  testWidgets('the device text size is multiplied, and capped at 200%', (
    tester,
  ) async {
    final preferences = await freshPreferences(<String, Object>{
      textSizeKey: 'larger',
    });
    await startApp(tester, preferences, deviceTextScale: 1.2);
    expect(textScale(tester), closeTo(1.8, 1e-6));

    await startApp(tester, preferences, deviceTextScale: 1.6);
    expect(textScale(tester), 2);
  });

  testWidgets('the choices survive a restart', (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);
    await choose(tester, 'display-mode-dark');
    await choose(tester, 'display-text-large');

    await startApp(tester, preferences, location: '/home');

    expect(brightness(tester), Brightness.dark);
    expect(textScale(tester), 1.25);
  });

  testWidgets('only the two codes are stored', (tester) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences);
    await choose(tester, 'display-mode-dark');
    await choose(tester, 'display-text-larger');

    expect(preferences.getKeys(), <String>{displayModeKey, textSizeKey});
  });

  testWidgets('"reset" goes back to the device settings', (tester) async {
    final preferences = await freshPreferences(<String, Object>{
      displayModeKey: 'dark',
      textSizeKey: 'larger',
    });
    await startApp(tester, preferences);
    expect(brightness(tester), Brightness.dark);

    await tester.ensureVisible(find.byKey(const Key('display-reset')));
    await tester.tap(find.byKey(const Key('display-reset')));
    await tester.pumpAndSettle();

    expect(brightness(tester), Brightness.light);
    expect(textScale(tester), 1);
    expect(preferences.getString(displayModeKey), 'system');
  });

  testWidgets('the English interface has English text', (tester) async {
    final preferences = await freshPreferences(<String, Object>{
      uiLanguageKey: 'en',
    });
    await startApp(tester, preferences);

    expect(find.text(en.displayTitle), findsOneWidget);
    expect(find.text(en.displayModeDark), findsOneWidget);
    expect(find.text(en.displayTextLarger), findsOneWidget);
  });

  testWidgets('the preview follows the choices', (tester) async {
    await startApp(tester, await freshPreferences());
    final before = tester.getSize(find.byKey(const Key('display-preview')));

    await choose(tester, 'display-text-larger');

    final after = tester.getSize(find.byKey(const Key('display-preview')));
    expect(after.height, greaterThan(before.height));
  });

  for (final mode in <String>['light', 'dark']) {
    testWidgets('does not overflow at the largest size in $mode mode', (
      tester,
    ) async {
      final preferences = await freshPreferences(<String, Object>{
        displayModeKey: mode,
        textSizeKey: 'larger',
      });
      await startApp(tester, preferences, deviceTextScale: 2);

      expect(tester.takeException(), isNull);
      expect(textScale(tester), 2);
      await tester.ensureVisible(
        find.byKey(const Key('display-stored-notice')),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('Home and its tools do not overflow in $mode at 200%', (
      tester,
    ) async {
      final preferences = await freshPreferences(<String, Object>{
        displayModeKey: mode,
        textSizeKey: 'larger',
      });
      await startApp(
        tester,
        preferences,
        location: '/home',
        deviceTextScale: 2,
      );

      for (final key in <String>[
        'home-phone',
        'home-report-draft',
        'home-display',
      ]) {
        await tester.ensureVisible(find.byKey(Key(key)));
        expect(tester.takeException(), isNull, reason: key);
      }
    });
  }

  testWidgets('Home has an entry that opens the display settings', (
    tester,
  ) async {
    final preferences = await freshPreferences();
    await startApp(tester, preferences, location: '/home');

    await tester.ensureVisible(find.byKey(const Key('home-display')));
    expect(find.text(he.homeDisplayAction), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-display')));
    await tester.pumpAndSettle();

    expect(find.text(he.displayModeHeading), findsOneWidget);
  });

  testWidgets('every option is at least 48 logical pixels tall', (
    tester,
  ) async {
    await startApp(tester, await freshPreferences());

    for (final key in <String>[
      'display-mode-system',
      'display-mode-light',
      'display-mode-dark',
      'display-text-standard',
      'display-text-large',
      'display-text-larger',
    ]) {
      await tester.ensureVisible(find.byKey(Key(key)));
      expect(
        tester.getSize(find.byKey(Key(key))).height,
        greaterThanOrEqualTo(kMinTapTarget),
        reason: key,
      );
    }
  });
}
