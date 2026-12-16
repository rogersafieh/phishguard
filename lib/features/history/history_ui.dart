/// Small pieces shared by the history screens (Feature 012).
library;

import 'package:flutter/material.dart';
import 'package:phishguard/domain/history/history_masking.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// `dd.MM.yyyy HH:mm` in device time, as the report screen shows it.
String formatCheckedAt(DateTime at) {
  final local = at.toLocal();
  return '${formatDay(local)} ${_two(local.hour)}:${_two(local.minute)}';
}

/// `dd.MM.yyyy`.
String formatDay(DateTime day) =>
    '${_two(day.day)}.${_two(day.month)}.${day.year}';

String _two(int value) => value.toString().padLeft(2, '0');

/// The localised name of how a message reached the app.
String inputKindLabel(AppLocalizations l10n, InputKind kind) => switch (kind) {
  InputKind.pasted => l10n.historyInputPasted,
  InputKind.shared => l10n.historyInputShared,
  InputKind.screenshot => l10n.historyInputScreenshot,
};

/// Replaces the stored link placeholder with the localised word.
String showMasked(AppLocalizations l10n, String text) =>
    text.replaceAll(kLinkPlaceholder, l10n.historyLinkPlaceholder);

/// Asks the user to confirm a deletion. Returns true only on "Delete".
Future<bool> confirmDeletion(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        TextButton(
          key: const Key('history-confirm-cancel'),
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.historyCancel),
        ),
        FilledButton(
          key: const Key('history-confirm-delete'),
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.historyConfirmDelete),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
