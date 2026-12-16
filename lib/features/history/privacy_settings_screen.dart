/// S06 — Settings & privacy (Feature 012, US4; FR-014 to FR-017).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_screen.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/features/settings/language_picker.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// S06 — Settings & privacy.
class PrivacySettingsScreen extends ConsumerWidget {
  /// Creates the [PrivacySettingsScreen].
  const PrivacySettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(historySettingsProvider);
    final count = ref.watch(savedReportCountProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SafeArea(
        child: ListView(
          padding: kPagePadding,
          children: <Widget>[
            AppSection(
              heading: l10n.settingsHistoryHeading,
              children: <Widget>[
                SwitchListTile(
                  key: const Key('settings-save-history'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsSaveHistory),
                  subtitle: Text(l10n.settingsSaveHistoryHint),
                  value: settings.saveHistory,
                  onChanged: (value) => unawaited(
                    ref
                        .read(historySettingsProvider.notifier)
                        .setSaveHistory(value: value),
                  ),
                ),
                if (!settings.saveHistory) ...<Widget>[
                  const SizedBox(height: 4),
                  AppNotice(
                    key: const Key('settings-saving-off-note'),
                    message: l10n.settingsSavingOffNote,
                  ),
                ],
                const SizedBox(height: 8),
                Text(l10n.homeSavedCount(count)),
                const SizedBox(height: 8),
                AppSecondaryButton(
                  key: const Key('settings-delete-all'),
                  label: l10n.historyDeleteAllAction,
                  icon: Icons.delete_sweep_outlined,
                  onPressed: count == 0
                      ? null
                      : () => unawaited(deleteAllHistory(context, ref)),
                ),
              ],
            ),
            AppSection(
              heading: l10n.settingsPrivacyHeading,
              children: <Widget>[
                AppBulletList(
                  items: <String>[
                    l10n.settingsPrivacySent,
                    l10n.settingsPrivacyLocal,
                  ],
                ),
              ],
            ),
            AppSection(
              heading: l10n.settingsLanguageHeading,
              children: const <Widget>[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: LanguageButton(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
