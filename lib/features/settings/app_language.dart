/// FR-29 (PRD Amendment 006): the interface language the user chose.
///
/// Hebrew is the default and the primary language (Constitution V); English is
/// the secondary interface language. The choice is the ONLY thing stored: a
/// two-letter code under [uiLanguageKey]. No message, report or other content
/// is written, so the preference carries nothing sensitive (Constitution VI).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences key holding the chosen interface language code.
const String uiLanguageKey = 'ui_language';

/// The interface languages the app offers.
enum AppLanguage {
  /// Hebrew, right to left. The default.
  he('he', TextDirection.rtl),

  /// English, left to right.
  en('en', TextDirection.ltr);

  AppLanguage(this.code, this.textDirection);

  /// The language code stored and used for the [Locale].
  final String code;

  /// The layout direction of the whole interface in this language.
  final TextDirection textDirection;

  /// The locale passed to `MaterialApp`.
  Locale get locale => Locale(code);

  /// The language for a stored [code], or `null` when it is missing or not
  /// one this version offers (a stale or tampered value falls back to the
  /// default rather than failing).
  static AppLanguage? fromCode(String? code) {
    for (final language in AppLanguage.values) {
      if (language.code == code) {
        return language;
      }
    }
    return null;
  }
}

/// Reads and writes the interface-language preference.
class LanguagePreferenceStore {
  /// Creates a store over [_preferences].
  const LanguagePreferenceStore(this._preferences);

  final SharedPreferences _preferences;

  /// The stored language, or Hebrew when none (or an unknown one) is stored.
  AppLanguage read() =>
      AppLanguage.fromCode(_preferences.getString(uiLanguageKey)) ??
      AppLanguage.he;

  /// Stores [language]. Only its two-letter code is written.
  Future<void> write(AppLanguage language) =>
      _preferences.setString(uiLanguageKey, language.code);
}

/// The preference store, or `null` where nothing should persist.
///
/// `main()` overrides it with a store over the device's preferences, read
/// before the first frame so the app never flashes the wrong language. Tests
/// that do not override it get Hebrew and write nothing.
final languagePreferenceStoreProvider = Provider<LanguagePreferenceStore?>(
  (ref) => null,
);

/// The current interface language.
final appLanguageProvider =
    NotifierProvider<AppLanguageController, AppLanguage>(
  AppLanguageController.new,
);

/// Holds the interface language and persists changes to it.
class AppLanguageController extends Notifier<AppLanguage> {
  @override
  AppLanguage build() =>
      ref.watch(languagePreferenceStoreProvider)?.read() ?? AppLanguage.he;

  /// Switches the interface to [language] and remembers it.
  ///
  /// The switch applies at once. If storing fails, the choice still holds for
  /// this session and the next start falls back to the stored (or default)
  /// language; nothing else depends on it.
  Future<void> select(AppLanguage language) async {
    if (language == state) {
      return;
    }
    state = language;
    try {
      await ref.read(languagePreferenceStoreProvider)?.write(language);
    } on Exception {
      // Not persisted: the choice still applies until the app closes.
    }
  }
}
