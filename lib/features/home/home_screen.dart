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
        actions: const <Widget>[LanguageButton()],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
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
              AppNotice(
                key: const Key('home-results-not-saved'),
                message: l10n.homeResultsNotSavedNotice,
              ),
              // PRD Amendment 009: learn and get help. On the device only.
              const SizedBox(height: 16),
              AppSection(
                heading: l10n.homeLearnSectionTitle,
                children: <Widget>[
                  AppSecondaryButton(
                    key: const Key('home-quiz'),
                    label: l10n.homeQuizAction,
                    icon: Icons.quiz_outlined,
                    onPressed: () => context.push('/quiz'),
                  ),
                  const SizedBox(height: 8),
                  AppSecondaryButton(
                    key: const Key('home-guide'),
                    label: l10n.homeGuideAction,
                    icon: Icons.menu_book_outlined,
                    onPressed: () => context.push('/guide'),
                  ),
                  const SizedBox(height: 8),
                  AppSecondaryButton(
                    key: const Key('home-help'),
                    label: l10n.homeHelpAction,
                    icon: Icons.support_outlined,
                    onPressed: () => context.push('/help'),
                  ),
                ],
              ),
              // PRD Amendment 010: extra tools. On the device only.
              AppSection(
                heading: l10n.homeToolsSectionTitle,
                children: <Widget>[
                  AppSecondaryButton(
                    key: const Key('home-phone'),
                    label: l10n.homePhoneAction,
                    icon: Icons.phone_in_talk_outlined,
                    onPressed: () => context.push('/phone'),
                  ),
                  const SizedBox(height: 8),
                  AppSecondaryButton(
                    key: const Key('home-report-draft'),
                    label: l10n.homeReportDraftAction,
                    icon: Icons.description_outlined,
                    onPressed: () => context.push('/report-draft'),
                  ),
                  const SizedBox(height: 8),
                  AppSecondaryButton(
                    key: const Key('home-display'),
                    label: l10n.homeDisplayAction,
                    icon: Icons.text_increase_outlined,
                    onPressed: () => context.push('/display'),
                  ),
                ],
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
