/// A saved report, opened from S04 (Feature 012, US2; FR-009 to FR-011).
///
/// Shows the report as it was saved, with its original time. It offers no
/// re-analysis and renders nothing as a link. Works offline.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_screen.dart';
import 'package:phishguard/features/history/history_ui.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// A saved report.
class SavedReportScreen extends ConsumerWidget {
  /// Creates the screen for the report with [reportId].
  const SavedReportScreen({required this.reportId, super.key});

  /// The saved report's id.
  final String reportId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    SavedReport? report;
    for (final r in ref.watch(savedReportListProvider)) {
      if (r.id == reportId) {
        report = r;
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.savedReportTitle)),
      body: SafeArea(
        child: report == null
            ? Padding(padding: kPagePadding, child: Text(l10n.historyEmpty))
            : ListView(
                padding: kPagePadding,
                children: <Widget>[
                  Text(
                    l10n.savedReportCheckedAt(
                      formatCheckedAt(report.checkedAt),
                    ),
                    key: const Key('saved-report-checked-at'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    inputKindLabel(l10n, report.inputKind),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  RiskLevelBadge(level: report.riskLevel),
                  const SizedBox(height: 12),
                  AppNotice(message: l10n.savedReportPastNotice),
                  if (report.reasons.isNotEmpty)
                    AppSection(
                      heading: l10n.reportReasonsHeading,
                      children: <Widget>[
                        for (final reason in report.reasons)
                          _SavedReason(reason: reason),
                      ],
                    ),
                  if (report.recommendedActions.isNotEmpty)
                    AppSection(
                      heading: l10n.reportActionsHeading,
                      children: <Widget>[
                        AppBulletList(
                          icon: Icons.arrow_forward,
                          items: report.recommendedActions
                              .map((a) => showMasked(l10n, a))
                              .toList(),
                          itemsAreContent: true,
                        ),
                      ],
                    ),
                  if (report.linkSignals.isNotEmpty)
                    AppSection(
                      heading: l10n.savedReportLinkSignals,
                      trailingNotice: l10n.reportUrlNotClickableNotice,
                      children: <Widget>[
                        AppBulletList(items: report.linkSignals),
                      ],
                    ),
                  if (report.limitations.isNotEmpty)
                    AppSection(
                      heading: l10n.reportLimitationsHeading,
                      children: <Widget>[
                        AppBulletList(
                          items: report.limitations
                              .map((a) => showMasked(l10n, a))
                              .toList(),
                          itemsAreContent: true,
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  AppSecondaryButton(
                    key: const Key('saved-report-delete'),
                    label: l10n.historyDeleteOneAction,
                    icon: Icons.delete_outline,
                    onPressed: () => unawaited(_delete(context, ref)),
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final navigator = Navigator.of(context);
    if (await deleteOneReport(context, ref, reportId)) {
      await navigator.maybePop();
    }
  }
}

class _SavedReason extends StatelessWidget {
  const _SavedReason({required this.reason});

  final SavedFinding reason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final evidence = reason.maskedEvidence;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppBulletList(
            icon: Icons.flag_outlined,
            items: <String>[showMasked(l10n, reason.text)],
            itemsAreContent: true,
          ),
          if (evidence != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 28, top: 4),
              child: Text(
                '“${showMasked(l10n, evidence)}”',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontStyle: FontStyle.italic,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
