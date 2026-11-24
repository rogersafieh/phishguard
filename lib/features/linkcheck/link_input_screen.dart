/// FR-24 link check: paste, review, confirm (the only transmission site).
///
/// WHY THE CONSENT PREVIEW IS INLINE RATHER THAN A SEPARATE SCREEN
/// --------------------------------------------------------------
/// The message flow uses a dedicated consent screen because 5,000 characters
/// of pasted message need their own space to be read before sending. A link is
/// short enough to display in full directly above the button, so a second
/// screen would add a step without adding information.
///
/// Constitution II is satisfied literally: before anything leaves the device
/// the user sees **exactly** what will be sent — their own text, echoed
/// read-only in a bordered block — to **which** service, with the
/// path/parameter warning, and must actively tap a button that stays disabled
/// until the input is valid.
///
/// Guarantees, each asserted by a widget test:
///  - **nothing is transmitted until the confirm button is tapped.** That
///    handler is the only caller of `UrlCheckService.start` in the app, and it
///    is wired to `onPressed` — never to `initState`, a listener, a
///    `TextField.onChanged` or navigation;
///  - **every send mints a fresh single-use `ConsentDecision`**, so a previous
///    confirmation can never authorise different text (FR-04);
///  - **leaving transmits nothing and clears the text** (Constitution VI);
///  - **the preview shows the exact bytes** that will be sent, taken from the
///    controller at the moment of the tap.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/data/connectivity/online_status.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart'
    show kMaxLinkCheckTextLength;
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/urlcheck/url_check_service.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The paste-and-confirm screen for a link check.
class LinkInputScreen extends ConsumerStatefulWidget {
  /// Creates the [LinkInputScreen].
  const LinkInputScreen({super.key});

  @override
  ConsumerState<LinkInputScreen> createState() => _LinkInputScreenState();
}

class _LinkInputScreenState extends ConsumerState<LinkInputScreen> {
  late final TextEditingController _controller;

  /// Mirrors the field so the preview and the button's enabled state follow
  /// every keystroke. Held in widget state, not a provider: the text is
  /// transient by design and must not outlive this screen.
  String _text = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Whether the current text may be submitted.
  ///
  /// Mirrors the server contract (1–2048, not whitespace-only) so invalid
  /// input is refused before transmission rather than after.
  bool get _isSubmittable {
    final trimmed = _text.trim();
    return trimmed.isNotEmpty && _text.length <= kMaxLinkCheckTextLength;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final offline = ref.watch(isOfflineProvider);
    final pending = ref.watch(urlCheckServiceProvider).isPending;
    final canConfirm = _isSubmittable && !offline && !pending;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.linkCheckTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.homeCheckLinkHint, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),

              TextField(
                controller: _controller,
                onChanged: (value) => setState(() => _text = value),
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                maxLines: 4,
                minLines: 2,
                autofocus: true,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: l10n.linkInputFieldLabel,
                  hintText: l10n.linkInputPlaceholder,
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                  helperText: l10n.linkInputHelp,
                  helperMaxLines: 3,
                  errorText: _errorText(l10n),
                  counterText: l10n.inputCounter(
                    _text.length,
                    kMaxLinkCheckTextLength,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // --- the consent block ------------------------------------
              // Everything the user needs in order to decide, immediately
              // above the only button that sends.
              AppSection(
                heading: l10n.linkConsentHeading,
                children: <Widget>[
                  // The exact bytes. Read-only, monospace, bidi-isolated so a
                  // right-to-left layout cannot reorder the host and make one
                  // domain look like another (NFR-14).
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.colorScheme.outline),
                      borderRadius: BorderRadius.circular(8),
                      color: theme.colorScheme.surfaceContainerLowest,
                    ),
                    child: Text(
                      _text.trim().isEmpty
                          ? l10n.linkInputPlaceholder
                          : bidiIsolateHost(_text),
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontFamily: 'monospace',
                        color: _text.trim().isEmpty
                            ? theme.colorScheme.onSurfaceVariant
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.linkConsentServiceTarget,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),

              // The one disclosure a user cannot be expected to think of
              // unprompted: a URL's path and query can carry secrets, and
              // they are transmitted too. Emphasised, not buried.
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

              // THE ONLY ACTION IN THIS FLOW THAT TRANSMITS ANYTHING.
              AppPrimaryButton(
                label: l10n.linkConsentConfirmAction,
                icon: Icons.send_outlined,
                onPressed: canConfirm ? _confirmAndSend : null,
              ),
              const SizedBox(height: 12),
              AppSecondaryButton(
                label: l10n.reportBackHomeAction,
                icon: Icons.home_outlined,
                onPressed: _leave,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Hebrew explanation of why the text cannot be submitted.
  ///
  /// Suppressed while the field is untouched, so the screen does not open in
  /// an error state.
  String? _errorText(AppLocalizations l10n) {
    if (_text.length > kMaxLinkCheckTextLength) {
      return l10n.linkInputErrorTooLong(kMaxLinkCheckTextLength);
    }
    if (_text.isNotEmpty && _text.trim().isEmpty) {
      return l10n.linkInputErrorEmpty;
    }
    return null;
  }

  /// Mints fresh single-use consent for the field's CURRENT value and starts
  /// the one authorised send.
  void _confirmAndSend() {
    final snapshot = _controller.text;

    // Defence in depth: re-check at the moment of transmission rather than
    // trusting the button's enabled state.
    if (snapshot.trim().isEmpty ||
        snapshot.length > kMaxLinkCheckTextLength) {
      return;
    }
    // Same for single-flight: `start` would no-op, and navigating on would
    // show findings for the earlier text rather than this one.
    if (ref.read(urlCheckServiceProvider).isPending) {
      return;
    }

    // Fresh decision per send: new requestId, new confirmedAt, snapshot bound
    // by value. A previous decision can never authorise this one.
    final decision = ConsentDecision.create(snapshotText: snapshot);

    // Not awaited: the result screen renders the pending state and owns the
    // outcome. `start` never throws — it maps failures into the state machine.
    unawaited(ref.read(urlCheckServiceProvider.notifier).start(decision));
    unawaited(context.push('/link/result'));
  }

  /// Leaves the flow, dropping the text and any finished result so neither
  /// lingers behind a screen that no longer shows it (Constitution VI).
  void _leave() {
    ref.read(urlCheckServiceProvider.notifier).reset();
    context.go('/home');
  }
}
