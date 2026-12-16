/// S01 Home (T049): the single entry point into the paste → report flow.
///
/// One primary call to action (FR-001). Results are not saved, and the screen
/// says so in one line (Feature 010: the always-zero "saved reports" count it
/// replaced advertised a history feature that does not exist). Works entirely
/// offline (FR-015) — nothing here touches the network.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/features/community/community_dev_flag.dart';
import 'package:phishguard/features/history/first_launch_notice.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/features/home/home_controller.dart';
import 'package:phishguard/features/references/references_dev_flag.dart';
import 'package:phishguard/features/settings/language_picker.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The home screen.
class HomeScreen extends ConsumerWidget {
  /// Creates the [HomeScreen].
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final savedCount = ref.watch(savedReportCountProvider);
    final savingOn = ref.watch(historySettingsProvider).saveHistory;
    // FR-28: development builds only, and only when enabled (Feature 008).
    final communityDev =
        !kReleaseMode && ref.watch(communityReportsEnabledProvider);
    // FR-30: development builds only, and only when enabled (Feature 009).
    final referencesDev =
        !kReleaseMode && ref.watch(officialReferencesEnabledProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.homeTitle),
        // FR-29: the interface language, reachable from the first screen.
        actions: <Widget>[
          const LanguageButton(),
          // Feature 012: S06 settings & privacy.
          IconButton(
            key: const Key('home-settings'),
            tooltip: l10n.settingsOpenTooltip,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Feature 012 (FR-003): explained once, on first launch.
              const HistoryFirstLaunchNotice(),
              Text(l10n.homeIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 24),

              // FR-01 as amended by PRD Amendment 002: two distinct check
              // actions, each labelled with what it does and does not
              // examine, so a user does not expect content assessment from
              // the structural link check.
              AppPrimaryButton(
                label: l10n.homeStartAction,
                icon: Icons.shield_outlined,
                onPressed: () => startNewCheck(ref, context),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.homeCheckMessageHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),

              AppSecondaryButton(
                key: const Key('home-check-screenshot'),
                label: l10n.homeCheckScreenshotAction,
                icon: Icons.screenshot_outlined,
                onPressed: () => startScreenshotCheck(ref, context),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.homeCheckScreenshotHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),

              AppSecondaryButton(
                label: l10n.homeCheckLinkAction,
                icon: Icons.link_outlined,
                onPressed: () => startLinkCheck(context),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.homeCheckLinkHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              AppNotice(message: l10n.homeNoGuaranteeNotice),
              const SizedBox(height: 12),
              // Feature 012 (FR-006): saved-report count and History,
              // replacing Feature 010's "results are not saved" notice.
              AppSecondaryButton(
                key: const Key('home-history'),
                label:
                    '${l10n.homeHistoryAction} · '
                    '${l10n.homeSavedCount(savedCount)}',
                icon: Icons.history,
                onPressed: () => context.push('/history'),
              ),
              const SizedBox(height: 8),
              AppNotice(
                key: const Key('home-saving-state'),
                message: savingOn
                    ? l10n.homeSavingOnNotice
                    : l10n.homeSavingOffNotice,
              ),
              if (communityDev) ...<Widget>[
                const SizedBox(height: 16),
                AppSection(
                  heading: l10n.communityDevSectionTitle,
                  trailingNotice: l10n.communityDevNotice,
                  children: <Widget>[
                    AppSecondaryButton(
                      key: const Key('community-dev-entry'),
                      label: l10n.communityReportEntry,
                      icon: Icons.campaign_outlined,
                      onPressed: () => context.push('/community/report'),
                    ),
                    const SizedBox(height: 8),
                    AppSecondaryButton(
                      key: const Key('community-dev-moderation'),
                      label: l10n.communityModerationEntry,
                      icon: Icons.fact_check_outlined,
                      onPressed: () => context.push('/community/moderation'),
                    ),
                  ],
                ),
              ],
              if (referencesDev) ...<Widget>[
                const SizedBox(height: 16),
                AppSection(
                  heading: l10n.refDevSectionTitle,
                  trailingNotice: l10n.refDevNotice,
                  children: <Widget>[
                    AppSecondaryButton(
                      key: const Key('references-dev-entry'),
                      label: l10n.refEntry,
                      icon: Icons.pin_outlined,
                      onPressed: () => context.push('/references'),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              // The notices of the bundled open-source components (ada, the
              // OCR engine and its libraries); libjpeg's licence requires
              // its acknowledgement in the app's documentation.
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  key: const Key('home-licences'),
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: 'PhishGuard AI',
                  ),
                  child: Text(l10n.homeLicencesAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
