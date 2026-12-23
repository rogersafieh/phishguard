/// S10, the scam types guide (FR-33, PRD Amendment 009).
///
/// Lists the common scam types with a one-line summary. Offline; nothing is
/// stored.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The list of scam types.
class ScamGuideScreen extends StatelessWidget {
  /// Creates the [ScamGuideScreen].
  const ScamGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final language = Localizations.localeOf(context).languageCode;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.guideTitle)),
      body: SafeArea(
        child: ListView(
          padding: kPagePadding,
          children: <Widget>[
            Text(l10n.guideIntro, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            for (final type in kScamTypes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    key: Key('guide-type-${type.id}'),
                    minTileHeight: kMinTapTarget,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    title: Text(
                      type.title.of(language),
                      style: theme.textTheme.titleMedium,
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(type.summary.of(language)),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/guide/${type.id}'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
