/// The first-launch explanation that reports are saved (Feature 012, FR-003).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Shown on Home until the user dismisses it.
class HistoryFirstLaunchNotice extends ConsumerWidget {
  /// Creates the [HistoryFirstLaunchNotice].
  const HistoryFirstLaunchNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(historySettingsProvider).noticeSeen) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final settings = ref.read(historySettingsProvider.notifier);

    return Card(
      key: const Key('history-first-launch'),
      color: theme.colorScheme.primaryContainer,
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                l10n.historyNoticeTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.historyNoticeBody),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: <Widget>[
                TextButton(
                  key: const Key('history-notice-settings'),
                  onPressed: () {
                    unawaited(settings.dismissNotice());
                    unawaited(context.push('/settings'));
                  },
                  child: Text(l10n.historyNoticeSettings),
                ),
                OutlinedButton(
                  key: const Key('history-notice-dismiss'),
                  onPressed: () => unawaited(settings.dismissNotice()),
                  child: Text(l10n.historyNoticeDismiss),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
