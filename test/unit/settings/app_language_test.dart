// FR-29: the interface-language preference (PRD Amendment 006).
//
// What is stored is a two-letter code and nothing else (Constitution VI), an
// unknown stored value falls back to Hebrew (Constitution V), and the
// controller persists what the user picks.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/features/settings/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppLanguage', () {
    test('Hebrew is right to left and English left to right', () {
      expect(AppLanguage.he.textDirection, TextDirection.rtl);
      expect(AppLanguage.en.textDirection, TextDirection.ltr);
      expect(AppLanguage.he.locale, const Locale('he'));
      expect(AppLanguage.en.locale, const Locale('en'));
    });

    test('fromCode accepts only the offered codes', () {
      expect(AppLanguage.fromCode('he'), AppLanguage.he);
      expect(AppLanguage.fromCode('en'), AppLanguage.en);
      for (final bad in <String?>[null, '', 'ar', 'EN', 'he-IL', ' en']) {
        expect(AppLanguage.fromCode(bad), isNull, reason: '$bad');
      }
    });
  });

  group('LanguagePreferenceStore', () {
    test('nothing stored reads as Hebrew', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final store = LanguagePreferenceStore(
        await SharedPreferences.getInstance(),
      );
      expect(store.read(), AppLanguage.he);
    });

    test('an unknown stored value reads as Hebrew', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        uiLanguageKey: 'xx',
      });
      final store = LanguagePreferenceStore(
        await SharedPreferences.getInstance(),
      );
      expect(store.read(), AppLanguage.he);
    });

    test('writes only the language code, under one key', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final preferences = await SharedPreferences.getInstance();
      await LanguagePreferenceStore(preferences).write(AppLanguage.en);
      expect(preferences.getKeys(), <String>{uiLanguageKey});
      expect(preferences.getString(uiLanguageKey), 'en');
      expect(LanguagePreferenceStore(preferences).read(), AppLanguage.en);
    });
  });

  group('AppLanguageController', () {
    test('defaults to Hebrew without a store and persists nothing', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(appLanguageProvider), AppLanguage.he);
      await container
          .read(appLanguageProvider.notifier)
          .select(AppLanguage.en);
      expect(container.read(appLanguageProvider), AppLanguage.en);
    });

    test('starts from the stored language and persists a change', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        uiLanguageKey: 'en',
      });
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          languagePreferenceStoreProvider.overrideWithValue(
            LanguagePreferenceStore(preferences),
          ),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(appLanguageProvider), AppLanguage.en);

      await container
          .read(appLanguageProvider.notifier)
          .select(AppLanguage.he);
      expect(container.read(appLanguageProvider), AppLanguage.he);
      expect(preferences.getString(uiLanguageKey), 'he');
    });
  });
}
