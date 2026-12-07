// Feature 008, T828: one report in the development moderation tool
// (FR-28-09, -10, -16). Route: /community/moderation/report.
//
// Shows every item of the report with its provenance, its duplicates and
// its history, and offers the actions its status allows. The domain enforces
// the rules (a reason to review, a different reviewer and a complete
// citation to verify, a note to reject); this screen only collects them and
// shows the domain's refusal when one comes back.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/domain/community/report.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/features/community/community_strings.dart';
import 'package:phishguard/features/community/moderation_screen.dart';
import 'package:phishguard/features/community/trust_tier_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// One report in the moderation tool.
class ModerationDetailScreen extends ConsumerWidget {
  /// Creates the page for [reportId].
  const ModerationDetailScreen({required this.reportId, super.key});

  /// The report shown.
  final String reportId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final entries = ref.watch(devQueueProvider);
    final entry = [
      for (final e in entries)
        if (e.report.reportId == reportId) e,
    ].firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.moderationDetailTitle)),
      body: SafeArea(
        child: entry == null
            ? Padding(
                padding: kPagePadding,
                child: Text(l10n.communityWithdrawn),
              )
            : _Detail(entry: entry),
      ),
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.entry});

  final QueueEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final report = entry.report;
    final record = entry.record;
    final tier = record.tier;
    return SingleChildScrollView(
      padding: kPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              TrustTierBadge(status: record.status),
              if (report.synthetic) SyntheticLabel(reportId: report.reportId),
            ],
          ),
          if (tier != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(tierHint(l10n, tier)),
          ],
          if (record.citation case final citation?) ...<Widget>[
            const SizedBox(height: 8),
            AppNotice(
              message: l10n.moderationCitation(
                citation.publisher,
                citation.title,
                isoDate(citation.publishedOn),
                isoDate(citation.retrievedOn),
                bidiIsolateHost(citation.reference),
              ),
              icon: Icons.menu_book_outlined,
            ),
          ],
          if (record.reasons.isNotEmpty)
            Text(
              l10n.moderationReasons(
                record.reasons.map((r) => reasonText(l10n, r)).join(', '),
              ),
            ),
          for (final flag in entry.flags)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('⚑ ${flagText(l10n, flag)}'),
            ),
          const SizedBox(height: 16),
          AppSection(
            heading: l10n.communityContainsTitle,
            children: <Widget>[
              for (final item in report.items()) _ItemRow(item: item),
            ],
          ),
          if (entry.duplicates.isNotEmpty)
            AppSection(
              heading: l10n.moderationDuplicates,
              children: <Widget>[
                for (final d in entry.duplicates)
                  Text(switch (d.kind) {
                    DuplicateKind.exact => l10n.moderationDuplicateExact(
                      d.otherReportId,
                    ),
                    DuplicateKind.near => l10n.moderationDuplicateNear(
                      d.otherReportId,
                    ),
                  }),
              ],
            ),
          AppSection(
            heading: l10n.moderationHistory,
            children: <Widget>[
              for (final decision in record.history)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${bidiIsolateHost(isoHour(decision.at))} · '
                    '${_decisionText(l10n, decision)}',
                  ),
                ),
            ],
          ),
          const ReviewerSwitch(),
          const SizedBox(height: 8),
          ..._actions(context, ref, l10n),
          const SizedBox(height: 24),
          Text(
            report.reportId,
            style: theme.textTheme.bodySmall,
            textDirection: TextDirection.ltr,
          ),
        ],
      ),
    );
  }

  String _decisionText(AppLocalizations l10n, Decision decision) {
    final who = reviewerName(l10n, decision.reviewer);
    return switch (decision.action) {
      ModerationAction.submitted => l10n.moderationActionSubmitted,
      ModerationAction.held => l10n.moderationActionHeld,
      ModerationAction.reviewed => l10n.moderationActionReviewed(who),
      ModerationAction.verified => l10n.moderationActionVerified(who),
      ModerationAction.rejected => l10n.moderationActionRejected(
        who,
        decision.note ?? '',
      ),
    };
  }

  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final status = entry.record.status;
    final canReview =
        status == ModerationStatus.pending || status == ModerationStatus.held;
    final canVerify = status == ModerationStatus.reviewed;
    final canReject =
        status != ModerationStatus.rejected &&
        status != ModerationStatus.verified;
    return <Widget>[
      if (canReview)
        AppPrimaryButton(
          key: const Key('moderation-review'),
          label: l10n.moderationReview,
          icon: Icons.fact_check_outlined,
          onPressed: () => _review(context, ref),
        ),
      if (canVerify)
        AppPrimaryButton(
          key: const Key('moderation-verify'),
          label: l10n.moderationVerify,
          icon: Icons.verified_outlined,
          onPressed: () => _verify(context, ref),
        ),
      if (canReject) ...<Widget>[
        const SizedBox(height: 8),
        AppSecondaryButton(
          key: const Key('moderation-reject'),
          label: l10n.moderationReject,
          icon: Icons.block_outlined,
          onPressed: () => _reject(context, ref),
        ),
      ],
    ];
  }

  void _show(BuildContext context, ModerationStep step) {
    final l10n = AppLocalizations.of(context)!;
    final refusal = step.refusal;
    final message = refusal == null
        ? l10n.moderationRecorded
        : moderationRefusalText(l10n, refusal);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(key: const Key('moderation-outcome'), content: Text(message)),
      );
  }

  Future<void> _review(BuildContext context, WidgetRef ref) async {
    final reasons = await showDialog<List<ReviewReason>>(
      context: context,
      builder: (_) => const _ReviewDialog(),
    );
    if (reasons == null || !context.mounted) {
      return;
    }
    final step = ref
        .read(devQueueProvider.notifier)
        .review(
          entry.report.reportId,
          reviewer: ref.read(actingReviewerProvider),
          reasons: reasons,
        );
    _show(context, step);
  }

  Future<void> _verify(BuildContext context, WidgetRef ref) async {
    final citation = await showDialog<SourceCitation>(
      context: context,
      builder: (_) => const _CitationDialog(),
    );
    if (citation == null || !context.mounted) {
      return;
    }
    final step = ref
        .read(devQueueProvider.notifier)
        .verify(
          entry.report.reportId,
          reviewer: ref.read(actingReviewerProvider),
          citation: citation,
        );
    _show(context, step);
  }

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
    if (note == null || !context.mounted) {
      return;
    }
    final step = ref
        .read(devQueueProvider.notifier)
        .reject(
          entry.report.reportId,
          reviewer: ref.read(actingReviewerProvider),
          note: note,
        );
    _show(context, step);
  }
}

/// The removals item (`category:count, ...`) in words.
String _removalsText(AppLocalizations l10n, String value) => [
  for (final part in value.split(', '))
    if (part.contains(':'))
      l10n.communityRemovalRow(
        categoryName(
          l10n,
          SensitiveCategory.values.byName(part.split(':').first),
        ),
        int.parse(part.split(':').last),
      ),
].join(', ');

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final ReportItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final p = item.provenance;
    final value = switch (item.kind) {
      ReportItemKind.channel => channelName(
        l10n,
        ReportChannel.values.byName(item.value),
      ),
      ReportItemKind.receivedWindow => windowName(
        l10n,
        ReceivedWindow.values.byName(item.value),
      ),
      ReportItemKind.indicator => bidiIsolateHost(item.value),
      ReportItemKind.removals => _removalsText(l10n, item.value),
      _ => item.value,
    };
    final label = switch (item.kind) {
      ReportItemKind.text => l10n.moderationItemText,
      ReportItemKind.channel => l10n.communityFieldChannel,
      ReportItemKind.claimedSender => l10n.communityFieldSender,
      ReportItemKind.receivedWindow => l10n.communityFieldWindow,
      ReportItemKind.indicator => l10n.moderationItemIndicator,
      ReportItemKind.removals => l10n.moderationItemRemovals,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            value.isEmpty ? l10n.communityFieldNone : isolateForDisplay(value),
            textDirection: contentDirection(value, Directionality.of(context)),
          ),
          Text(
            // Technical values are isolated so they keep their own order
            // inside a right-to-left sentence.
            l10n.moderationProvenance(
              originText(l10n, p.origin),
              bidiIsolateHost(p.method),
              bidiIsolateHost(p.version),
              bidiIsolateHost(isoHour(p.at)),
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog();

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  final Set<ReviewReason> _reasons = <ReviewReason>{};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.moderationReviewDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final reason in ReviewReason.values)
              CheckboxListTile(
                key: Key('moderation-reason-${reason.name}'),
                value: _reasons.contains(reason),
                onChanged: (on) => setState(
                  () => on ?? false
                      ? _reasons.add(reason)
                      : _reasons.remove(reason),
                ),
                title: Text(reasonText(l10n, reason)),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.moderationCancel),
        ),
        FilledButton(
          key: const Key('moderation-confirm'),
          onPressed: () => Navigator.of(context).pop([
            for (final r in ReviewReason.values)
              if (_reasons.contains(r)) r,
          ]),
          child: Text(l10n.moderationConfirm),
        ),
      ],
    );
  }
}

class _CitationDialog extends StatefulWidget {
  const _CitationDialog();

  @override
  State<_CitationDialog> createState() => _CitationDialogState();
}

class _CitationDialogState extends State<_CitationDialog> {
  final _publisher = TextEditingController();
  final _title = TextEditingController();
  final _published = TextEditingController();
  final _retrieved = TextEditingController();
  final _reference = TextEditingController();
  bool _synthetic = true;

  @override
  void dispose() {
    for (final c in [_publisher, _title, _published, _retrieved, _reference]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, TextEditingController c, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      key: Key(key),
      controller: c,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.moderationVerifyDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _field(
              'citation-publisher',
              _publisher,
              l10n.moderationCitationPublisher,
            ),
            _field('citation-title', _title, l10n.moderationCitationTitle),
            _field(
              'citation-published',
              _published,
              l10n.moderationCitationPublished,
            ),
            _field(
              'citation-retrieved',
              _retrieved,
              l10n.moderationCitationRetrieved,
            ),
            _field(
              'citation-reference',
              _reference,
              l10n.moderationCitationReference,
            ),
            CheckboxListTile(
              value: _synthetic,
              onChanged: (v) => setState(() => _synthetic = v ?? false),
              title: Text(l10n.moderationCitationSynthetic),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.moderationCancel),
        ),
        FilledButton(
          key: const Key('moderation-confirm'),
          onPressed: () => Navigator.of(context).pop(
            SourceCitation(
              publisher: _publisher.text.trim(),
              title: _title.text.trim(),
              publishedOn: DateTime.tryParse(_published.text.trim()),
              retrievedOn: DateTime.tryParse(_retrieved.text.trim()),
              reference: _reference.text.trim(),
              synthetic: _synthetic,
            ),
          ),
          child: Text(l10n.moderationConfirm),
        ),
      ],
    );
  }
}

class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.moderationRejectDialogTitle),
      content: TextField(
        key: const Key('moderation-reject-note'),
        controller: _note,
        decoration: InputDecoration(
          labelText: l10n.moderationRejectNote,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.moderationCancel),
        ),
        FilledButton(
          key: const Key('moderation-confirm'),
          onPressed: () => Navigator.of(context).pop(_note.text),
          child: Text(l10n.moderationConfirm),
        ),
      ],
    );
  }
}
