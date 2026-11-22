/// The "already clicked" post-exposure checklist (FR-008).
///
/// General guidance only. This sheet MUST NOT request credentials, OTP codes
/// or payment details, so it contains no input widget of any kind: no
/// `TextField`, no `TextFormField`, no form. Every step tells the user to act
/// in the official service's own app or site, never here — which is exactly
/// the habit that defeats the next phishing attempt. T107 asserts the absence
/// of input widgets so this guarantee cannot regress.
library;

import 'package:flutter/material.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Opens the post-exposure checklist as a bottom sheet.
Future<void> showPostExposureSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const PostExposureSheet(),
  );
}

/// A Hebrew checklist of steps to take after acting on a suspicious message.
class PostExposureSheet extends StatelessWidget {
  /// Creates the [PostExposureSheet].
  const PostExposureSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Padding(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                l10n.reportPostExposureTitle,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            // States plainly that nothing is being asked for (FR-008).
            AppNotice(
              message: l10n.reportPostExposureIntro,
              icon: Icons.privacy_tip_outlined,
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                child: AppBulletList(
                  icon: Icons.check_outlined,
                  items: <String>[
                    l10n.reportPostExposureStep1,
                    l10n.reportPostExposureStep2,
                    l10n.reportPostExposureStep3,
                    l10n.reportPostExposureStep4,
                    l10n.reportPostExposureStep5,
                    l10n.reportPostExposureStep6,
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            AppSecondaryButton(
              label: l10n.reportPostExposureClose,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
