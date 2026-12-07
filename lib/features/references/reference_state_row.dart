// Feature 009, T911/T912: the shared pieces of the FR-30 screens: a state as
// a word plus an icon (never colour alone; NFR-08), the rules notice, and the
// list of findings (FR-30-09, -10).

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/references/registry.dart';
import 'package:phishguard/domain/references/verification.dart';
import 'package:phishguard/features/references/references_strings.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// What the detail route is opened with.
final class ReferenceDetailArgs {
  /// Creates the arguments.
  const ReferenceDetailArgs({required this.finding, required this.sourceText});

  /// The number and its format result.
  final ReferenceFinding finding;

  /// The text it was found in, for the message's own link hosts. Kept in the
  /// route only; never stored.
  final String sourceText;
}

/// One state: an icon and its words, read as one label.
class ReferenceStateRow extends StatelessWidget {
  /// Creates the row.
  const ReferenceStateRow({
    required this.icon,
    required this.text,
    this.detail,
    super.key,
  });

  /// The state's icon.
  final IconData icon;

  /// The state in words.
  final String text;

  /// A second line, such as the cue or the record's provenance.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final more = detail;
    return Semantics(
      container: true,
      label: more == null ? text : '$text. $more',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(icon, size: 22, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(text, style: theme.textTheme.bodyMedium),
                  if (more != null)
                    Text(
                      more,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Both rules (FR-30-10).
class ReferenceRulesNotice extends StatelessWidget {
  /// Creates the notice.
  const ReferenceRulesNotice({super.key});

  @override
  Widget build(BuildContext context) => AppNotice(
        key: const Key('reference-rules'),
        message: AppLocalizations.of(context)!.refRules,
        icon: Icons.balance_outlined,
        emphasis: true,
      );
}

/// The findings, each with its first three states and a way to its detail.
class ReferenceFindingsList extends StatelessWidget {
  /// Creates the list for [findings] found in [sourceText].
  const ReferenceFindingsList({
    required this.findings,
    required this.sourceText,
    super.key,
  });

  /// The numbers found.
  final List<ReferenceFinding> findings;

  /// The text they were found in.
  final String sourceText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    if (findings.isEmpty) {
      return Text(
        l10n.refNoneFound,
        key: const Key('references-none'),
        style: theme.textTheme.bodyMedium,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          l10n.refFoundCount(findings.length),
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        for (final (i, f) in findings.indexed)
          Container(
            key: Key('reference-item-$i'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(color: theme.colorScheme.outlineVariant),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.refItemHeading(
                    kindName(l10n, f.candidate.kind),
                    organisationName(l10n, f.candidate.organisation),
                  ),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  bidiIsolateHost(f.candidate.value),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                ReferenceStateRow(
                  icon: Icons.text_snippet_outlined,
                  text: l10n.refStateExtracted,
                  detail: cueText(l10n, f.candidate.cue),
                ),
                ReferenceStateRow(
                  icon: formatIcon(f.format),
                  text: formatText(l10n, f.format),
                ),
                ReferenceStateRow(
                  icon: outcomeIcon(const NotChecked(), synthetic: false),
                  text: l10n.refStateNotChecked(
                    organisationName(l10n, f.candidate.organisation),
                  ),
                ),
                const SizedBox(height: 8),
                AppSecondaryButton(
                  key: Key('reference-open-$i'),
                  label: l10n.refOpenAction,
                  icon: Icons.arrow_forward,
                  onPressed: () => context.push(
                    '/references/detail',
                    extra: ReferenceDetailArgs(
                      finding: f,
                      sourceText: sourceText,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
