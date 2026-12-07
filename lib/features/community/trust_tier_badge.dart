// Feature 008, T822: the tier of a report, by word AND icon, never colour
// alone (FR-28-10; NFR-08; constitution, FR-28 clause 6).

import 'package:flutter/material.dart';
import 'package:phishguard/domain/community/moderation.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The word for a moderation [status] (which carries the tier).
String statusWord(AppLocalizations l10n, ModerationStatus status) =>
    switch (status) {
      ModerationStatus.pending => l10n.tierUnverified,
      ModerationStatus.held => '${l10n.tierUnverified} · ${l10n.tierHeld}',
      ModerationStatus.reviewed => l10n.tierReviewed,
      ModerationStatus.verified => l10n.tierVerified,
      ModerationStatus.rejected => l10n.tierRejected,
    };

/// The icon for a moderation [status].
IconData statusIcon(ModerationStatus status) => switch (status) {
      ModerationStatus.pending => Icons.forum_outlined,
      ModerationStatus.held => Icons.pause_circle_outline,
      ModerationStatus.reviewed => Icons.fact_check_outlined,
      ModerationStatus.verified => Icons.verified_outlined,
      ModerationStatus.rejected => Icons.block_outlined,
    };

/// The one-line meaning of a [tier].
String tierHint(AppLocalizations l10n, TrustTier tier) => switch (tier) {
      TrustTier.unverifiedCommunityReport => l10n.tierUnverifiedHint,
      TrustTier.reviewedEvidence => l10n.tierReviewedHint,
      TrustTier.verifiedIntelligence => l10n.tierVerifiedHint,
    };

/// A badge for a report's status and tier.
class TrustTierBadge extends StatelessWidget {
  /// Creates a badge for [status].
  const TrustTierBadge({required this.status, super.key});

  /// The status to show.
  final ModerationStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final word = statusWord(l10n, status);
    return Semantics(
      key: const Key('tier-badge'),
      label: word,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: scheme.outline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(statusIcon(status), size: 20, color: scheme.onSurface),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                word,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
