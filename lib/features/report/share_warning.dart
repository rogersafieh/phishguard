/// FR-16 (PRD §8, US-05): share a warning about a checked message, without the
/// message.
///
/// The text is built **only from fixed sentences** of the app's own
/// translations, chosen by the report's risk level and by its reasons'
/// **categories**. The model's own words (reasons, actions, limitations) are
/// never used: they can quote the message, with its names, numbers and sites.
/// No hostname, link, digit or name can appear, and [isShareableWarning]
/// checks that again before anything is handed to the share sheet.
///
/// The level is always attributed to the automated AI assessment and called
/// fallible (Principle IV). A `low` level is not offered for sharing at all: a
/// "warning" that says "low risk" would travel as reassurance.
///
/// Opening the share sheet sends nothing by itself. The user sees the exact
/// text first, then picks the app and the person; nothing is preselected.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/report/risk_level_badge.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// Whether a report at [level] offers a shareable warning.
bool offersShareableWarning(RiskLevel level) => level != RiskLevel.low;

/// The reason categories that add advice, most important first. `other`, and
/// any category the app does not know, add none.
const List<String> kWarningAdviceOrder = <String>[
  'credential_request',
  'payment_request',
  'url_structure',
  'impersonation',
  'urgency',
];

/// Builds the warning for [report] in the language of [l10n], or returns null
/// when the report's level is not offered for sharing.
String? buildShareableWarning(AppLocalizations l10n, RiskReport report) {
  if (!offersShareableWarning(report.riskLevel)) {
    return null;
  }
  final categories = {for (final reason in report.reasons) reason.category};
  final assessment = report.riskLevel == RiskLevel.unknown
      ? l10n.shareWarningAssessmentUnknown
      : l10n.shareWarningAssessment(riskLevelWord(l10n, report.riskLevel));
  final advice = <String>[
    for (final category in kWarningAdviceOrder)
      if (categories.contains(category)) _adviceFor(l10n, category),
    l10n.shareWarningAdviceGeneral,
  ];
  final text = <String>[
    l10n.shareWarningHeading,
    assessment,
    '',
    l10n.shareWarningAdviceHeading,
    for (final line in advice) '• $line',
    '',
    l10n.shareWarningFooter,
  ].join('\n');
  return isShareableWarning(text) ? text : null;
}

String _adviceFor(AppLocalizations l10n, String category) => switch (category) {
  'credential_request' => l10n.shareWarningAdviceCredentials,
  'payment_request' => l10n.shareWarningAdvicePayment,
  'url_structure' => l10n.shareWarningAdviceLinks,
  'impersonation' => l10n.shareWarningAdviceImpersonation,
  _ => l10n.shareWarningAdviceUrgency,
};

/// The last line of defence: no digit, no link or address-like token, no
/// `@`, and no bidi or invisible control character. The text is built from
/// fixed sentences, so this fails only if a translation ever gains one.
bool isShareableWarning(String text) =>
    !_digit.hasMatch(text) &&
    !text.contains('@') &&
    !_linkLike.hasMatch(text) &&
    !_controls.hasMatch(text);

final RegExp _digit = RegExp(r'\p{Nd}', unicode: true);

final RegExp _linkLike = RegExp(
  r'(://|www\.|[A-Za-z0-9-]\.[A-Za-z]{2,})',
  caseSensitive: false,
);

/// Zero-width and bidi control characters: U+200B to U+200F, U+202A to
/// U+202E, U+2066 to U+2069 and U+FEFF. Built from code points so that no
/// control character sits in this source file.
final RegExp _controls = RegExp(
  '[${_span(0x200B, 0x200F)}${_span(0x202A, 0x202E)}'
  '${_span(0x2066, 0x2069)}${String.fromCharCode(0xFEFF)}]',
);

String _span(int from, int to) =>
    '${String.fromCharCode(from)}-${String.fromCharCode(to)}';

/// The platform boundary for the system share sheet (FR-16).
abstract interface class ShareOut {
  /// Opens the share sheet for [text]; returns whether it opened.
  Future<bool> shareText(String text, {required String title});
}

/// The real [ShareOut], over `MainActivity.kt`'s `phishguard/share_out`.
class MethodChannelShareOut implements ShareOut {
  /// Creates a [MethodChannelShareOut].
  const MethodChannelShareOut({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('phishguard/share_out');

  final MethodChannel _channel;

  @override
  Future<bool> shareText(String text, {required String title}) async {
    try {
      final opened = await _channel.invokeMethod<bool>(
        'shareText',
        <String, Object?>{'text': text, 'title': title},
      );
      return opened ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

/// Provides the app's [ShareOut]. Overridden with a fake in tests.
final shareOutProvider = Provider<ShareOut>(
  (ref) => const MethodChannelShareOut(),
);

/// Shows the preview of the warning for [report]; shares only on the user's
/// confirmation. Cancelling opens nothing and leaves the report unchanged.
Future<void> showShareWarningSheet(
  BuildContext context,
  WidgetRef ref,
  RiskReport report,
) async {
  final l10n = AppLocalizations.of(context)!;
  final text = buildShareableWarning(l10n, report);
  if (text == null) {
    return;
  }
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => _ShareWarningPreview(text: text),
  );
  if (confirmed != true || !context.mounted) {
    return;
  }
  final opened = await ref
      .read(shareOutProvider)
      .shareText(text, title: l10n.shareWarningSheetTitle);
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.shareWarningUnavailable)));
  }
}

class _ShareWarningPreview extends StatelessWidget {
  const _ShareWarningPreview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: kPagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              l10n.shareWarningSheetTitle,
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            AppNotice(
              key: const Key('share-warning-explanation'),
              message: l10n.shareWarningSheetExplanation,
              icon: Icons.privacy_tip_outlined,
            ),
            Container(
              key: const Key('share-warning-text'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: theme.colorScheme.outline),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                text,
                style: theme.textTheme.bodyMedium,
                textDirection: contentDirection(
                  text,
                  Directionality.of(context),
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppPrimaryButton(
              key: const Key('share-warning-confirm'),
              label: l10n.shareWarningShareAction,
              icon: Icons.share_outlined,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 12),
            AppSecondaryButton(
              key: const Key('share-warning-cancel'),
              label: l10n.shareWarningCancelAction,
              icon: Icons.close,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}
