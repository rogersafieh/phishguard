/// FR-36 (PRD Amendment 010): the display choices, kept on this phone.
///
/// Only two short codes are stored, under [displayModeKey] and
/// [textSizeKey]. No message, report or other content is written
/// (Constitution VI).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/display/display_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences key holding the display mode code.
const String displayModeKey = 'ui_display_mode';

/// SharedPreferences key holding the text size code.
const String textSizeKey = 'ui_text_size';

/// Reads and writes the display choices.
class DisplayPreferenceStore {
  /// Creates a store over [_preferences].
  const DisplayPreferenceStore(this._preferences);

  final SharedPreferences _preferences;

  /// The stored choices, with the default for any that is missing or unknown.
  DisplaySettings read() => DisplaySettings(
    mode:
        DisplayMode.fromCode(_preferences.getString(displayModeKey)) ??
        DisplayMode.system,
    textSize:
        TextSizeChoice.fromCode(_preferences.getString(textSizeKey)) ??
        TextSizeChoice.standard,
  );

  /// Stores [settings]. Only two short codes are written.
  Future<void> write(DisplaySettings settings) async {
    await _preferences.setString(displayModeKey, settings.mode.code);
    await _preferences.setString(textSizeKey, settings.textSize.code);
  }
}

/// The preference store, or `null` where nothing should persist.
///
/// `main()` overrides it with a store over the device's preferences, read
/// before the first frame so the app never starts in one look and flips to
/// another. Tests that do not override it get the defaults and write nothing.
final displayPreferenceStoreProvider = Provider<DisplayPreferenceStore?>(
  (ref) => null,
);

/// The current display choices.
final displaySettingsProvider =
    NotifierProvider<DisplaySettingsController, DisplaySettings>(
      DisplaySettingsController.new,
    );

/// Holds the display choices and persists changes to them.
class DisplaySettingsController extends Notifier<DisplaySettings> {
  @override
  DisplaySettings build() =>
      ref.watch(displayPreferenceStoreProvider)?.read() ??
      const DisplaySettings();

  /// Applies [mode] and remembers it.
  Future<void> setMode(DisplayMode mode) => _apply(state.copyWith(mode: mode));

  /// Applies [size] and remembers it.
  Future<void> setTextSize(TextSizeChoice size) =>
      _apply(state.copyWith(textSize: size));

  /// Goes back to "as the device sets it" for both choices.
  Future<void> reset() => _apply(const DisplaySettings());

  /// The change applies at once. If storing fails, it still holds for this
  /// session and the next start uses what was stored before.
  Future<void> _apply(DisplaySettings next) async {
    if (next.mode == state.mode && next.textSize == state.textSize) {
      return;
    }
    state = next;
    try {
      await ref.read(displayPreferenceStoreProvider)?.write(next);
    } on Exception {
      // Not persisted: the choice still applies until the app closes.
    }
  }
}
