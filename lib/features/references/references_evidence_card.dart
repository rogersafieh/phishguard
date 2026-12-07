// Feature 009, T913: the reference numbers in the FR-27 summary, as a
// separate development card (FR-30-21; research R8).
//
// It is not a `CheckSection`: `EvidenceSummary.sections` holds released checks
// only (FR-27-10). It adds nothing to the overview or the recommendations,
// and nothing in it is combined with the other sections into a level, score
// or verdict. It runs on the device when it is built; nothing is sent.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/features/references/reference_state_row.dart';
import 'package:phishguard/features/references/references_providers.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The development card for the numbers quoted in [subject].
class ReferencesEvidenceCard extends ConsumerWidget {
  /// Creates the card.
  const ReferencesEvidenceCard({required this.subject, super.key});

  /// The text the summary is about.
  final String subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final findings = findReferences(
      subject,
      registry: ref.watch(referenceRegistryProvider),
    );
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      key: const Key('evidence-section-references'),
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.construction_outlined,
                  size: 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(l10n.refSectionDevLabel, style: small),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              header: true,
              child: Text(
                l10n.refSectionTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.refSectionScope, style: small),
            const SizedBox(height: 12),
            ReferenceFindingsList(findings: findings, sourceText: subject),
            const SizedBox(height: 8),
            Text(
              l10n.refSectionProvenance(
                bidiIsolateHost(kReferenceExtractorVersion),
              ),
              style: small,
            ),
            const SizedBox(height: 8),
            const ReferenceRulesNotice(),
          ],
        ),
      ),
    );
  }
}
