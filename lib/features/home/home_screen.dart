/// S01 Home (T049): the single entry point into the paste → report flow.
///
/// One primary call to action (FR-001). The saved-report count is always zero
/// in this slice and says so, rather than hinting at a history feature that
/// does not exist. Works entirely offline (FR-015) — nothing here touches the
/// network.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/features/home/home_controller.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The home screen.
class HomeScreen extends ConsumerWidget {
  /// Creates the [HomeScreen].
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final savedReports = ref.watch(homeControllerProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.homeTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.homeIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 24),
              AppPrimaryButton(
                label: l10n.homeStartAction,
                icon: Icons.shield_outlined,
                onPressed: () => startNewCheck(ref, context),
              ),
              const SizedBox(height: 24),
              AppSection(
                heading: l10n.homeSavedReports(savedReports),
                trailingNotice: l10n.homeSavedReportsHint,
                children: const <Widget>[SizedBox.shrink()],
              ),
              AppNotice(message: l10n.homeNoGuaranteeNotice),
            ],
          ),
        ),
      ),
    );
  }
}
