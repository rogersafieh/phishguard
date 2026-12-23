/// S10a, one scam type (FR-33, PRD Amendment 009).
///
/// What it is, an invented example, the warning signs and what to do, with
/// links to the quiz (FR-31) and the help screen (FR-32). The text describes
/// signs and never says a message without them is safe (Constitution IV).
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The page of the scam type with [typeId].
class ScamTypeScreen extends StatelessWidget {
  /// Creates the [ScamTypeScreen].
  const ScamTypeScreen({required this.typeId, super.key});

  /// The scam type's id, from the route.
  final String typeId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final type = scamTypeById(typeId);

    if (type == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.guideTitle)),
        body: SafeArea(
          child: ListView(
            padding: kPagePadding,
            children: <Widget>[
              Text(
                l10n.guideNotFound,
                key: const Key('guide-not-found'),
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              AppSecondaryButton(
                key: const Key('guide-back-to-list'),
                label: l10n.guideBackToList,
                icon: Icons.list,
                onPressed: () => context.go('/guide'),
              ),
            ],
          ),
        ),
      );
    }

    final example = type.example.of(language);
    return Scaffold(
      appBar: AppBar(title: Text(type.title.of(language))),
      body: SafeArea(
        child: ListView(
          padding: kPagePadding,
          children: <Widget>[
            Text(
              type.summary.of(language),
              key: const Key('guide-summary'),
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            AppSection(
              heading: l10n.guideExampleHeading,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  // Content, not interface: it keeps its own direction, and
                  // its address is isolated and stays plain text (NFR-13,
                  // NFR-14, Amendment 009 B.2).
                  child: Text(
                    isolateForDisplay(example),
                    key: const Key('guide-example'),
                    textDirection: contentDirection(
                      example,
                      Directionality.of(context),
                    ),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
            AppSection(
              heading: l10n.guideSignsHeading,
              children: <Widget>[
                AppBulletList(
                  key: const Key('guide-signs'),
                  icon: Icons.warning_amber_outlined,
                  items: <String>[
                    for (final sign in type.signs) sign.of(language),
                  ],
                ),
              ],
            ),
            AppSection(
              heading: l10n.guideStepsHeading,
              trailingNotice: l10n.guideLimitNotice,
              children: <Widget>[
                AppBulletList(
                  key: const Key('guide-steps'),
                  icon: Icons.check_circle_outline,
                  items: <String>[
                    for (final step in type.steps) step.of(language),
                  ],
                ),
              ],
            ),
            AppSecondaryButton(
              key: const Key('guide-practise'),
              label: l10n.guidePractiseAction,
              icon: Icons.quiz_outlined,
              onPressed: () => context.push('/quiz'),
            ),
            const SizedBox(height: 8),
            AppSecondaryButton(
              key: const Key('guide-help'),
              label: l10n.guideHelpAction,
              icon: Icons.support_outlined,
              onPressed: () => context.push('/help'),
            ),
          ],
        ),
      ),
    );
  }
}
