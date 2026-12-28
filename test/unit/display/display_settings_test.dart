// Feature 018 (FR-36): the display choices, their stored codes and the text
// scale rule.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/display/display_settings.dart';
import 'package:phishguard/features/display/display_settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingStore implements DisplayPreferenceStore {
  @override
  DisplaySettings read() => const DisplaySettings();

  @override
  Future<void> write(DisplaySettings settings) =>
      Future<void>.error(Exception('disk full'));
}

Future<SharedPreferences> prefs([
  Map<String, Object> values = const <String, Object>{},
]) async {
  SharedPreferences.setMockInitialValues(values);
  return await SharedPreferences.getInstance();
}

void main() {
  group('the choices', () {
    test('the defaults are "follow the device" and "standard"', () {
      const settings = DisplaySettings();
      expect(settings.mode, DisplayMode.system);
      expect(settings.textSize, TextSizeChoice.standard);
      expect(settings.isDefault, isTrue);
    });

    test('changing either choice makes it not the default', () {
      expect(
        const DisplaySettings().copyWith(mode: DisplayMode.dark).isDefault,
        isFalse,
      );
      expect(
        const DisplaySettings()
            .copyWith(textSize: TextSizeChoice.large)
            .isDefault,
        isFalse,
      );
    });

    test('every code round-trips', () {
      for (final mode in DisplayMode.values) {
        expect(DisplayMode.fromCode(mode.code), mode);
      }
      for (final size in TextSizeChoice.values) {
        expect(TextSizeChoice.fromCode(size.code), size);
      }
    });

    test('an unknown or missing code is null, not a crash', () {
      expect(DisplayMode.fromCode(null), isNull);
      expect(DisplayMode.fromCode('purple'), isNull);
      expect(TextSizeChoice.fromCode(''), isNull);
      expect(TextSizeChoice.fromCode('huge'), isNull);
    });

    test('the factors grow from 1', () {
      expect(TextSizeChoice.standard.factor, 1);
      expect(TextSizeChoice.large.factor, 1.25);
      expect(TextSizeChoice.larger.factor, 1.5);
    });
  });

  group('effectiveTextScale', () {
    test('multiplies the device scale by the choice', () {
      expect(effectiveTextScale(1, TextSizeChoice.standard), 1);
      expect(effectiveTextScale(1, TextSizeChoice.large), 1.25);
      expect(effectiveTextScale(1, TextSizeChoice.larger), 1.5);
      expect(effectiveTextScale(1.2, TextSizeChoice.large), closeTo(1.5, 1e-9));
    });

    test('never goes past the largest tested size', () {
      expect(effectiveTextScale(1.5, TextSizeChoice.larger), kMaxTextScale);
      expect(effectiveTextScale(2, TextSizeChoice.larger), kMaxTextScale);
      expect(effectiveTextScale(3, TextSizeChoice.standard), kMaxTextScale);
      expect(effectiveTextScale(100, TextSizeChoice.larger), kMaxTextScale);
    });

    test('a device already at the cap stays at the cap, not below', () {
      expect(effectiveTextScale(2, TextSizeChoice.standard), 2);
    });

    test('never goes below the smallest size', () {
      expect(effectiveTextScale(0.5, TextSizeChoice.standard), kMinTextScale);
      expect(effectiveTextScale(0, TextSizeChoice.larger), kMinTextScale);
    });

    test('a broken value falls back to 1', () {
      expect(effectiveTextScale(double.nan, TextSizeChoice.large), 1);
    });
  });

  group('the stored choices', () {
    test('nothing stored reads as the defaults', () async {
      final store = DisplayPreferenceStore(await prefs());
      expect(store.read().isDefault, isTrue);
    });

    test('stored codes are read back', () async {
      final store = DisplayPreferenceStore(
        await prefs(<String, Object>{
          displayModeKey: 'dark',
          textSizeKey: 'larger',
        }),
      );
      final settings = store.read();
      expect(settings.mode, DisplayMode.dark);
      expect(settings.textSize, TextSizeChoice.larger);
    });

    test('an unknown stored code falls back for that choice only', () async {
      final store = DisplayPreferenceStore(
        await prefs(<String, Object>{
          displayModeKey: 'sepia',
          textSizeKey: 'large',
        }),
      );
      final settings = store.read();
      expect(settings.mode, DisplayMode.system);
      expect(settings.textSize, TextSizeChoice.large);
    });

    test('a wrongly typed stored value is ignored by the store', () async {
      final preferences = await prefs(<String, Object>{displayModeKey: 'dark'});
      expect(DisplayPreferenceStore(preferences).read().mode, DisplayMode.dark);
    });

    test('writing stores exactly two short codes and nothing else', () async {
      final preferences = await prefs();
      await DisplayPreferenceStore(preferences).write(
        const DisplaySettings(
          mode: DisplayMode.light,
          textSize: TextSizeChoice.large,
        ),
      );

      expect(preferences.getKeys(), <String>{displayModeKey, textSizeKey});
      expect(preferences.getString(displayModeKey), 'light');
      expect(preferences.getString(textSizeKey), 'large');
    });
  });

  group('the controller', () {
    test('without a store it starts at the defaults and writes nothing', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(displaySettingsProvider).isDefault, isTrue);
    });

    test('starts from what is stored', () async {
      final preferences = await prefs(<String, Object>{
        displayModeKey: 'dark',
        textSizeKey: 'large',
      });
      final container = ProviderContainer(
        overrides: [
          displayPreferenceStoreProvider.overrideWithValue(
            DisplayPreferenceStore(preferences),
          ),
        ],
      );
      addTearDown(container.dispose);

      final settings = container.read(displaySettingsProvider);
      expect(settings.mode, DisplayMode.dark);
      expect(settings.textSize, TextSizeChoice.large);
    });

    test('a change applies at once and is stored', () async {
      final preferences = await prefs();
      final container = ProviderContainer(
        overrides: [
          displayPreferenceStoreProvider.overrideWithValue(
            DisplayPreferenceStore(preferences),
          ),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(displaySettingsProvider.notifier);

      final pending = controller.setMode(DisplayMode.dark);
      expect(container.read(displaySettingsProvider).mode, DisplayMode.dark);
      await pending;
      await controller.setTextSize(TextSizeChoice.larger);

      expect(preferences.getString(displayModeKey), 'dark');
      expect(preferences.getString(textSizeKey), 'larger');
    });

    test('the two choices do not disturb each other', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final controller = container.read(displaySettingsProvider.notifier);

      await controller.setMode(DisplayMode.light);
      await controller.setTextSize(TextSizeChoice.large);

      final settings = container.read(displaySettingsProvider);
      expect(settings.mode, DisplayMode.light);
      expect(settings.textSize, TextSizeChoice.large);
    });

    test('reset goes back to the defaults and stores them', () async {
      final preferences = await prefs(<String, Object>{
        displayModeKey: 'dark',
        textSizeKey: 'larger',
      });
      final container = ProviderContainer(
        overrides: [
          displayPreferenceStoreProvider.overrideWithValue(
            DisplayPreferenceStore(preferences),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(displaySettingsProvider.notifier).reset();

      expect(container.read(displaySettingsProvider).isDefault, isTrue);
      expect(preferences.getString(displayModeKey), 'system');
      expect(preferences.getString(textSizeKey), 'standard');
    });

    test('choosing what is already chosen writes nothing', () async {
      final preferences = await prefs();
      final container = ProviderContainer(
        overrides: [
          displayPreferenceStoreProvider.overrideWithValue(
            DisplayPreferenceStore(preferences),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(displaySettingsProvider.notifier)
          .setMode(DisplayMode.system);

      expect(preferences.getKeys(), isEmpty);
    });

    test('a failing store does not undo the choice for this session', () async {
      final container = ProviderContainer(
        overrides: [
          displayPreferenceStoreProvider.overrideWithValue(_FailingStore()),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(displaySettingsProvider.notifier)
          .setMode(DisplayMode.dark);

      expect(container.read(displaySettingsProvider).mode, DisplayMode.dark);
    });
  });
}
