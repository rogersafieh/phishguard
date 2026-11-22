/// The report's risk indicator.
///
/// The level is conveyed by a Hebrew WORD and an ICON, never by colour alone
/// (FR-007, NFR-08): colour is an additional cue layered on top, and the
/// screen-reader label repeats the word so TalkBack users get the same
/// information. There is deliberately no numeric probability, percentage or
/// confidence anywhere in this widget (Constitution IV).
library;

import 'package:flutter/material.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The Hebrew word for [level].
String riskLevelWord(AppLocalizations l10n, RiskLevel level) =>
    switch (level) {
      RiskLevel.low => l10n.riskLevelLow,
      RiskLevel.medium => l10n.riskLevelMedium,
      RiskLevel.high => l10n.riskLevelHigh,
      RiskLevel.unknown => l10n.riskLevelUnknown,
    };

/// The plain-language explanation of [level]. Never promises safety.
String riskLevelDescription(AppLocalizations l10n, RiskLevel level) =>
    switch (level) {
      RiskLevel.low => l10n.riskLevelLowDescription,
      RiskLevel.medium => l10n.riskLevelMediumDescription,
      RiskLevel.high => l10n.riskLevelHighDescription,
      RiskLevel.unknown => l10n.riskLevelUnknownDescription,
    };

/// The distinct icon for [level] — the non-colour channel for the verdict.
IconData riskLevelIcon(RiskLevel level) => switch (level) {
      RiskLevel.low => Icons.check_circle_outline,
      RiskLevel.medium => Icons.error_outline,
      RiskLevel.high => Icons.dangerous_outlined,
      RiskLevel.unknown => Icons.help_outline,
    };

/// Prominent header showing the risk level as word + icon.
class RiskLevelBadge extends StatelessWidget {
  /// Creates a [RiskLevelBadge] for [level].
  const RiskLevelBadge({required this.level, super.key});

  /// The level to present.
  final RiskLevel level;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final word = riskLevelWord(l10n, level);

    final (Color background, Color foreground) = switch (level) {
      RiskLevel.low => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      RiskLevel.medium => (
          scheme.tertiaryContainer,
          scheme.onTertiaryContainer,
        ),
      RiskLevel.high => (scheme.errorContainer, scheme.onErrorContainer),
      RiskLevel.unknown => (
          scheme.surfaceContainerHighest,
          scheme.onSurfaceVariant,
        ),
    };

    return Semantics(
      label: l10n.riskLevelSemanticsLabel(word),
      container: true,
      child: Container(
        width: double.infinity,
        padding: kPagePadding,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                ExcludeSemantics(
                  child: Icon(
                    riskLevelIcon(level),
                    size: 32,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  // The word itself is already announced by the Semantics
                  // label above; excluding it here avoids a double read.
                  child: ExcludeSemantics(
                    child: Text(
                      word,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              riskLevelDescription(l10n, level),
              style: theme.textTheme.bodyMedium?.copyWith(color: foreground),
            ),
          ],
        ),
      ),
    );
  }
}
