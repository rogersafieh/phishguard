/// The history settings (Feature 012, research R6): whether reports are
/// saved, and whether the first-launch notice was dismissed. Both carry no
/// content and live in the app's private preferences.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The settings' values.
class HistorySettingsState {
  /// Creates a [HistorySettingsState].
  const HistorySettingsState({
    this.saveHistory = true,
    this.noticeSeen = false,
  });

  /// Whether new reports are saved (FR-014). On by default (FR-003).
  final bool saveHistory;

  /// Whether the first-launch notice was dismissed (FR-003).
  final bool noticeSeen;
}

/// The app's preferences, when opened. Null in tests that don't need them:
/// the settings then live in memory only.
final historyPreferencesProvider = Provider<SharedPreferences?>((_) => null);

/// Reads and changes the history settings.
class HistorySettings extends Notifier<HistorySettingsState> {
  static const String _saveKey = 'history.saveHistory';
  static const String _noticeKey = 'history.noticeSeen';

  SharedPreferences? get _prefs => ref.read(historyPreferencesProvider);

  @override
  HistorySettingsState build() {
    final prefs = ref.watch(historyPreferencesProvider);
    return HistorySettingsState(
      saveHistory: prefs?.getBool(_saveKey) ?? true,
      noticeSeen: prefs?.getBool(_noticeKey) ?? false,
    );
  }

  /// Turns saving on or off. Never deletes saved reports (FR-014).
  Future<void> setSaveHistory({required bool value}) async {
    state = HistorySettingsState(
      saveHistory: value,
      noticeSeen: state.noticeSeen,
    );
    await _prefs?.setBool(_saveKey, value);
  }

  /// Hides the first-launch notice for good.
  Future<void> dismissNotice() async {
    state = HistorySettingsState(
      saveHistory: state.saveHistory,
      noticeSeen: true,
    );
    await _prefs?.setBool(_noticeKey, true);
  }
}

/// The history settings.
final historySettingsProvider =
    NotifierProvider<HistorySettings, HistorySettingsState>(
      HistorySettings.new,
    );
