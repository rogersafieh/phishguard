// Feature 008, T828: the development moderation tool (FR-28-16). Route:
// /community/moderation. Development builds only.
//
// It lists campaigns with distinct-reporter counts per tier (never a score,
// FR-28-11, -13) and the reports in each, each with its tier word and icon
// and a "synthetic" label where it applies. Rejected reports are listed
// apart, outside every campaign.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/community/abuse.dart';
import 'package:phishguard/domain/community/campaigns.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/features/community/community_providers.dart';
import 'package:phishguard/features/community/trust_tier_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The words for an abuse flag.
String flagText(AppLocalizations l10n, AbuseFlag flag) => switch (flag) {
  AbuseFlag.repeatFromSameReporter => l10n.moderationFlagRepeat,
  AbuseFlag.highImpactHost => l10n.moderationFlagHighImpact,
  AbuseFlag.burst => l10n.moderationFlagBurst,
};

/// An indicator key (`kind:value`) for display.
String indicatorText(String key) {
  final colon = key.indexOf(':');
  return bidiIsolateHost(colon < 0 ? key : key.substring(colon + 1));
}

/// The moderation tool's list.
class ModerationScreen extends ConsumerWidget {
  /// Creates the list.
  const ModerationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final entries = ref.watch(devQueueProvider);
    final campaigns = ref.read(devQueueProvider.notifier).campaigns();
    final byId = {for (final e in entries) e.report.reportId: e};
    final rejected = [
      for (final e in entries)
        if (e.record.status == ModerationStatus.rejected) e,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(l10n.moderationTitle)),
      body: SafeArea(
        // A column, not a lazy list: the development queue holds a few dozen
        // reports at most, and every one should be reachable by tests and
        // screen readers alike.
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppNotice(
                message: l10n.moderationBanner,
                icon: Icons.science_outlined,
                emphasis: true,
              ),
              const ReviewerSwitch(),
              const SizedBox(height: 8),
              Semantics(
                header: true,
                child: Text(
                  l10n.moderationCampaigns,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 4),
              Text(l10n.moderationCampaignNoScore),
              const SizedBox(height: 12),
              for (final campaign in campaigns)
                _CampaignCard(
                  campaign: campaign,
                  entries: [
                    for (final id in campaign.reportIds)
                      if (byId[id] != null) byId[id]!,
                  ],
                ),
              if (rejected.isNotEmpty)
                AppSection(
                  heading: l10n.moderationRejectedSection,
                  children: <Widget>[
                    for (final entry in rejected) ReportTile(entry: entry),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Chooses which synthetic reviewer the tool acts as.
class ReviewerSwitch extends ConsumerWidget {
  /// Creates the switch.
  const ReviewerSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final acting = ref.watch(actingReviewerProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.moderationReviewerLabel),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final (key, reviewer, name) in [
                ('moderation-reviewer-a', kReviewerA, l10n.moderationReviewerA),
                ('moderation-reviewer-b', kReviewerB, l10n.moderationReviewerB),
              ])
                ChoiceChip(
                  key: Key(key),
                  label: Text(name),
                  selected: acting == reviewer,
                  onSelected: (_) => ref
                      .read(actingReviewerProvider.notifier)
                      .select(reviewer),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.campaign, required this.entries});

  final Campaign campaign;
  final List<QueueEntry> entries;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final host = campaign.host;
    final tiers = campaign.reportersByTier;
    return Card(
      key: Key(campaign.id),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                host == null
                    ? l10n.moderationCampaignWording
                    : l10n.moderationCampaignHost(bidiIsolateHost(host)),
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.moderationCampaignCounts(
                campaign.reportCount,
                campaign.distinctReporters,
              ),
            ),
            Text(
              l10n.moderationCampaignTiers(
                tiers[TrustTier.unverifiedCommunityReport] ?? 0,
                tiers[TrustTier.reviewedEvidence] ?? 0,
                tiers[TrustTier.verifiedIntelligence] ?? 0,
              ),
            ),
            if (campaign.sharedIndicators.isNotEmpty)
              Text(
                l10n.moderationSharedIndicators(
                  campaign.sharedIndicators.map(indicatorText).join(', '),
                ),
              ),
            for (final flag in campaign.flags)
              _FlagLine(text: flagText(l10n, flag)),
            const Divider(),
            for (final entry in entries) ReportTile(entry: entry),
          ],
        ),
      ),
    );
  }
}

class _FlagLine extends StatelessWidget {
  const _FlagLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: <Widget>[
        const Icon(Icons.flag_outlined, size: 18),
        const SizedBox(width: 6),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

/// One report in the list: its tier, an excerpt and its labels.
class ReportTile extends StatelessWidget {
  /// Creates a tile for [entry].
  const ReportTile({required this.entry, super.key});

  /// The report.
  final QueueEntry entry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final report = entry.report;
    final text = report.text;
    final excerpt = text.length > 90 ? '${text.substring(0, 90)}…' : text;
    return InkWell(
      key: Key('moderation-report-${report.reportId}'),
      onTap: () =>
          context.push('/community/moderation/report', extra: report.reportId),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                TrustTierBadge(status: entry.record.status),
                if (report.synthetic)
                  SyntheticLabel(reportId: report.reportId)
                else
                  Text(l10n.moderationThisSession),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              isolateForDisplay(excerpt),
              textDirection: contentDirection(
                excerpt,
                Directionality.of(context),
              ),
            ),
            for (final flag in entry.flags)
              if (flag != AbuseFlag.burst)
                _FlagLine(text: flagText(l10n, flag)),
          ],
        ),
      ),
    );
  }
}

/// The "synthetic, not real" label (FR-28-16).
class SyntheticLabel extends StatelessWidget {
  /// Creates the label for [reportId].
  const SyntheticLabel({required this.reportId, super.key});

  /// The synthetic report's id.
  final String reportId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: Key('moderation-synthetic-$reportId'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: scheme.outline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.science_outlined, size: 18, color: scheme.onSurface),
          const SizedBox(width: 4),
          Text(l10n.moderationSynthetic),
        ],
      ),
    );
  }
}
