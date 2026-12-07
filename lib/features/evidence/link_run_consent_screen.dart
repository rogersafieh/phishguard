/// FR-27-07: the confirmation for running the link check from the summary.
///
/// Guarantees:
///  - **Only the web addresses are sent** (research R3, Amendment 005 §B.4):
///    the `http(s)` addresses found on the device, one per line, in order, up
///    to the check's length limit. The rest of the message never leaves the
///    device, and any address that does not fit is counted and disclosed.
///  - **Nothing is transmitted until "confirm" is tapped**, with a fresh
///    single-use [ConsentDecision] bound to exactly the text shown
///    (Constitution II). Cancelling sends nothing.
///  - **Offline blocks confirmation**; nothing is queued (FR-015).
///  - Addresses are shown as inert, bidi-isolated monospace text, never as
///    links (NFR-13, NFR-14).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/core/utils/url_extract.dart';
import 'package:phishguard/data/connectivity/online_status.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart'
    show kMaxLinkCheckTextLength;
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The addresses the link run sends, and how many did not fit.
final class LinkRunPayload {
  /// Creates the payload.
  const LinkRunPayload({required this.addresses, required this.omitted});

  /// Builds the payload for [subject] (research R3).
  factory LinkRunPayload.forText(String subject) {
    final addresses = <String>[];
    var length = 0;
    var omitted = 0;
    for (final uri in extractUrls(subject)) {
      final address = uri.toString();
      final added = (addresses.isEmpty ? 0 : 1) + address.length;
      if (length + added > kMaxLinkCheckTextLength) {
        omitted++;
        continue;
      }
      addresses.add(address);
      length += added;
    }
    return LinkRunPayload(addresses: addresses, omitted: omitted);
  }

  /// The addresses sent, in order.
  final List<String> addresses;

  /// How many found addresses were left out.
  final int omitted;

  /// Exactly what is transmitted.
  String get text => addresses.join('\n');
}

/// The link-run confirmation screen.
class LinkRunConsentScreen extends ConsumerWidget {
  /// Creates the screen for [subject].
  const LinkRunConsentScreen({required this.subject, super.key});

  /// The summary's text. Only its addresses are sent.
  final String subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final payload = LinkRunPayload.forText(subject);
    final offline = ref.watch(isOfflineProvider);
    final pending = ref.watch(urlCheckServiceProvider).isPending;
    final canConfirm = payload.addresses.isNotEmpty && !offline && !pending;

    return Scaffold(
      appBar: AppBar(title: _Title(l10n.linkRunTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(l10n.linkRunIntro, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              AppSection(
                heading: l10n.linkConsentHeading,
                children: <Widget>[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.colorScheme.outline),
                      borderRadius: BorderRadius.circular(8),
                      color: theme.colorScheme.surfaceContainerLowest,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (final address in payload.addresses)
                          Text(
                            bidiIsolateHost(address),
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontFamily: 'monospace',
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.linkConsentServiceTarget,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),
              if (payload.omitted > 0)
                AppNotice(
                  message: l10n.linkRunOmitted(payload.omitted),
                  icon: Icons.content_cut,
                  emphasis: true,
                ),
              AppNotice(
                message: l10n.linkConsentTokenWarning,
                icon: Icons.key_outlined,
                emphasis: true,
              ),
              AppNotice(
                message: l10n.linkConsentNoExternal,
                icon: Icons.cloud_off_outlined,
              ),
              AppNotice(
                message: l10n.linkConsentNoStorage,
                icon: Icons.delete_outline,
              ),
              AppNotice(
                message: l10n.linkConsentNoAiNotice,
                icon: Icons.memory_outlined,
              ),
              if (offline)
                AppNotice(
                  message: l10n.offlineConfirmBlocked,
                  icon: Icons.wifi_off,
                  emphasis: true,
                )
              else
                AppNotice(
                  message: l10n.linkConsentNothingSentYetNotice,
                  icon: Icons.lock_outline,
                ),
              // THE ONLY ACTION ON THIS SCREEN THAT TRANSMITS ANYTHING.
              AppPrimaryButton(
                key: const Key('link-run-confirm'),
                label: l10n.linkConsentConfirmAction,
                icon: Icons.send_outlined,
                onPressed: canConfirm
                    ? () => _confirm(context, ref, payload)
                    : null,
              ),
              const SizedBox(height: 12),
              AppSecondaryButton(
                key: const Key('link-run-cancel'),
                label: l10n.linkRunCancel,
                icon: Icons.arrow_back,
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _confirm(BuildContext context, WidgetRef ref, LinkRunPayload payload) {
    final text = payload.text;
    // Defence in depth: re-check at the moment of transmission.
    if (text.isEmpty || text.length > kMaxLinkCheckTextLength) return;
    if (ref.read(urlCheckServiceProvider).isPending) return;

    final decision = ConsentDecision.create(snapshotText: text);
    unawaited(ref.read(urlCheckServiceProvider.notifier).start(decision));
    context.pop(
      LinkRunStarted(
        requestId: decision.requestId,
        sentCount: payload.addresses.length,
        omittedCount: payload.omitted,
      ),
    );
  }
}

/// The app bar title, shrunk rather than cut off at large text sizes, so the
/// whole name stays readable (NFR-08).
class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text),
  );
}
