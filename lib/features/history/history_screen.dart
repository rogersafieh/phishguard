/// S04 — Check history (Feature 012, US2, US3; FR-007, FR-008, FR-012).
///
/// Lists saved reports newest first, filters by risk level and date range,
/// and deletes one or all after confirmation. Works with no connection: it
/// reads only the on-phone history. Nothing here is a link.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/history/retention.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_ui.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The current History filter. Not stored (FR-008).
final historyFilterProvider =
    NotifierProvider<HistoryFilterController, HistoryFilter>(
      HistoryFilterController.new,
    );

/// Changes the History filter.
class HistoryFilterController extends Notifier<HistoryFilter> {
  @override
  HistoryFilter build() => const HistoryFilter();

  /// Adds or removes [level].
  void toggleLevel(RiskLevel level) {
    final levels = {...state.levels};
    if (!levels.remove(level)) {
      levels.add(level);
    }
    state = state.copyWith(levels: levels);
  }

  /// Sets the date range.
  void setDates(DateTime from, DateTime to) =>
      state = state.copyWith(from: from, to: to);

  /// Clears every filter.
  void clear() => state = const HistoryFilter();
}

/// Deletes everything after confirmation and says so.
Future<void> deleteAllHistory(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await confirmDeletion(
    context,
    title: l10n.historyDeleteAllTitle,
    body: l10n.historyDeleteAllBody,
  );
  if (!confirmed) {
    return;
  }
  await ref.read(historyRepositoryProvider).deleteAll();
  messenger.showSnackBar(SnackBar(content: Text(l10n.historyDeletedAll)));
}

/// Deletes one report after confirmation. Returns whether it was deleted.
Future<bool> deleteOneReport(
  BuildContext context,
  WidgetRef ref,
  String id,
) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final confirmed = await confirmDeletion(
    context,
    title: l10n.historyDeleteOneTitle,
    body: l10n.historyDeleteOneBody,
  );
  if (!confirmed) {
    return false;
  }
  await ref.read(historyRepositoryProvider).delete(id);
  messenger.showSnackBar(SnackBar(content: Text(l10n.historyDeletedOne)));
  return true;
}

/// S04 — Check history.
class HistoryScreen extends ConsumerWidget {
  /// Creates the [HistoryScreen].
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final all = ref.watch(savedReportListProvider);
    final filter = ref.watch(historyFilterProvider);
    final shown = applyFilter(all, filter);
    final wasReset = ref.watch(historyRepositoryProvider).historyWasReset;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.historyTitle),
        actions: <Widget>[
          if (all.isNotEmpty)
            IconButton(
              key: const Key('history-delete-all'),
              tooltip: l10n.historyDeleteAllAction,
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => unawaited(deleteAllHistory(context, ref)),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: kPagePadding,
          children: <Widget>[
            if (wasReset) ...<Widget>[
              AppNotice(message: l10n.historyWasReset, emphasis: true),
              const SizedBox(height: 12),
            ],
            if (all.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Text(
                  l10n.historyEmpty,
                  key: const Key('history-empty'),
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
              )
            else ...<Widget>[
              const _FilterBar(),
              const SizedBox(height: 12),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: <Widget>[
                      Text(
                        l10n.historyNoMatch,
                        key: const Key('history-no-match'),
                        style: theme.textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      AppSecondaryButton(
                        label: l10n.historyClearFilters,
                        icon: Icons.filter_alt_off_outlined,
                        onPressed: () =>
                            ref.read(historyFilterProvider.notifier).clear(),
                      ),
                    ],
                  ),
                )
              else
                for (final report in shown) _HistoryRow(report: report),
            ],
            const SizedBox(height: 16),
            AppNotice(message: l10n.historyFooter),
          ],
        ),
      ),
    );
  }
}

class _FilterBar extends ConsumerWidget {
  const _FilterBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final filter = ref.watch(historyFilterProvider);
    final controller = ref.read(historyFilterProvider.notifier);
    final range = filter.from == null || filter.to == null
        ? l10n.historyFilterDates
        : '${formatDay(filter.from!)} – ${formatDay(filter.to!)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          label: l10n.historyFilterLevels,
          container: true,
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              for (final level in RiskLevel.values)
                FilterChip(
                  key: Key('history-filter-${level.name}'),
                  avatar: Icon(riskLevelIcon(level), size: 18),
                  label: Text(riskLevelWord(l10n, level)),
                  selected: filter.levels.contains(level),
                  onSelected: (_) => controller.toggleLevel(level),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            OutlinedButton.icon(
              key: const Key('history-filter-dates'),
              icon: const Icon(Icons.date_range_outlined),
              label: Text(range),
              onPressed: () => unawaited(_pickDates(context, ref)),
            ),
            if (filter.isActive)
              TextButton.icon(
                key: const Key('history-clear-filters'),
                icon: const Icon(Icons.filter_alt_off_outlined),
                label: Text(l10n.historyClearFilters),
                onPressed: controller.clear,
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _pickDates(BuildContext context, WidgetRef ref) async {
    final now = DateTime.now();
    final filter = ref.read(historyFilterProvider);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(kHistoryRetention + const Duration(days: 1)),
      lastDate: now,
      initialDateRange: filter.from != null && filter.to != null
          ? DateTimeRange(start: filter.from!, end: filter.to!)
          : null,
    );
    if (picked != null) {
      ref
          .read(historyFilterProvider.notifier)
          .setDates(picked.start, picked.end);
    }
  }
}

class _HistoryRow extends ConsumerWidget {
  const _HistoryRow({required this.report});

  final SavedReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final first = report.reasons.isEmpty
        ? null
        : showMasked(l10n, report.reasons.first.text);

    return Card(
      key: Key('history-row-${report.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        minVerticalPadding: 12,
        leading: Icon(riskLevelIcon(report.riskLevel)),
        title: Text(
          '${riskLevelWord(l10n, report.riskLevel)} · '
          '${formatCheckedAt(report.checkedAt)}',
          style: theme.textTheme.titleSmall,
        ),
        subtitle: Text(
          first == null
              ? inputKindLabel(l10n, report.inputKind)
              : '${inputKindLabel(l10n, report.inputKind)}\n$first',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: first != null,
        onTap: () => unawaited(context.push('/history/${report.id}')),
        trailing: IconButton(
          key: Key('history-delete-${report.id}'),
          tooltip: l10n.historyDeleteOneAction,
          icon: const Icon(Icons.delete_outline),
          onPressed: () => unawaited(deleteOneReport(context, ref, report.id)),
        ),
      ),
    );
  }
}
