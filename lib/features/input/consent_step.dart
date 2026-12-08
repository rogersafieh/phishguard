/// S02b Consent (T053, T090, T091): the single gate before any upload.
///
/// An inline screen, deliberately not a dialog, so the user can read the full
/// text and the disclosures without a cramped scroll area.
///
/// Guarantees:
///  - **Nothing is transmitted until "confirm upload" is tapped.** This is the
///    only place in the app that calls `AnalysisService.start`, and it is
///    wired to an explicit `onPressed` — never to `initState`, a listener, or
///    navigation (FR-003, Constitution II).
///  - **The preview is editable** and the text sent is the field's value at the
///    moment of the tap, bound by value into a fresh [ConsentDecision] (T090;
///    cite `data-model.md: PastedMessage.text` and
///    `data-model.md: ConsentDecision.snapshotText`).
///  - **Every upload gets a fresh decision.** [ConsentDecision.create] mints a
///    new UUIDv4 `requestId` per confirmation, and a decision is single-use, so
///    a retry cannot reuse an earlier consent (FR-003; M2 no-reuse).
///  - **Cancelling returns to the editable input with edits preserved** and
///    transmits nothing (FR-003).
///  - **Offline blocks confirmation** with a plain Hebrew explanation; nothing
///    is queued and nothing is auto-sent when the network returns (FR-015).
///  - **Opened from the evidence summary** (`/consent?returnTo=evidence`,
///    FR-27-06) it is the same gate with the same guarantees; only the exit
///    differs: after starting the analysis it returns to the summary with an
///    [AiRunStarted] record instead of opening the report.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/data/connectivity/online_status.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/features/evidence/evidence_summary_screen.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The consent / preview step.
class ConsentStep extends ConsumerStatefulWidget {
  /// Creates the [ConsentStep]. [returnToEvidence] is set when the evidence
  /// summary opened it.
  const ConsentStep({this.returnToEvidence = false, super.key});

  /// Return to the evidence summary after starting, instead of opening the
  /// report (FR-27-06).
  final bool returnToEvidence;

  @override
  ConsumerState<ConsentStep> createState() => _ConsentStepState();
}

class _ConsentStepState extends ConsumerState<ConsentStep> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: ref.read(inputControllerProvider).text,
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final message = ref.watch(inputControllerProvider);
    final offline = ref.watch(isOfflineProvider);
    // Also gated on there being no attempt in flight. `AnalysisService.start`
    // is single-flight, so a second confirmation would silently no-op — and
    // the user would be taken to a report describing the PREVIOUSLY consented
    // text, which may differ from what they just approved. Disabling the
    // action keeps consent and report in step (FR-009).
    final pending = ref.watch(analysisServiceProvider).isPending;
    final canConfirm = message.isSubmittable && !offline && !pending;
    // Feature 011: text read from a screenshot. Say plainly that the picture
    // is not part of the upload (FR-04: see exactly what is sent).
    final fromScreenshot =
        textCameFromScreenshot(ref.watch(screenshotSessionProvider));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.consentTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.consentExplanation, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),

              // T091 / FR-003: name the categories NOT to include. Emphasised
              // because it is the one instruction that protects the user's
              // secrets before they leave the device.
              AppNotice(
                message: l10n.consentRedactionHint,
                icon: Icons.warning_amber_outlined,
                emphasis: true,
              ),
              if (fromScreenshot)
                AppNotice(
                  key: const Key('consent-picture-not-sent'),
                  message: l10n.consentPictureNotSentNotice,
                  icon: Icons.image_not_supported_outlined,
                ),

              // T090: the preview IS the editable source of truth. Only this
              // field's value at confirmation time is eligible for upload.
              Text(
                l10n.consentEditFieldLabel,
                style: theme.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _textController,
                onChanged:
                    ref.read(inputControllerProvider.notifier).onTextChanged,
                textDirection: contentDirection(
                  message.text,
                  Directionality.of(context),
                ),
                maxLines: 12,
                minLines: 4,
                keyboardType: TextInputType.multiline,
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  errorText: message.problem == PastedMessageProblem.tooLong
                      ? l10n.inputErrorTooLong(kMaxPastedTextLength)
                      : null,
                  counterText: l10n.inputCounter(
                    message.text.length,
                    kMaxPastedTextLength,
                  ),
                ),
              ),
              const SizedBox(height: 16),

              AppSection(
                heading: l10n.consentServiceTargetLabel,
                children: <Widget>[
                  Text(
                    l10n.consentServiceTargetValue,
                    style: theme.textTheme.bodyMedium,
                  ),
                ],
              ),

              if (offline)
                AppNotice(
                  message: l10n.offlineConfirmBlocked,
                  icon: Icons.wifi_off,
                  emphasis: true,
                )
              else
                AppNotice(
                  message: l10n.consentNothingSentYetNotice,
                  icon: Icons.lock_outline,
                ),

              // The ONLY action in the app that transmits anything.
              AppPrimaryButton(
                label: l10n.consentConfirmAction,
                icon: Icons.send_outlined,
                onPressed: canConfirm ? _confirmUpload : null,
              ),
              const SizedBox(height: 12),
              AppSecondaryButton(
                label: l10n.consentCancelAction,
                icon: Icons.arrow_back,
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mints a fresh single-use consent for the field's CURRENT value and starts
  /// the one authorised upload.
  void _confirmUpload() {
    final snapshot = _textController.text;
    // Defence in depth: re-check the rule at the moment of transmission
    // rather than trusting the button's enabled state (`data-model.md` §1.1).
    if (PastedMessage.empty().edit(snapshot).problem != null) {
      return;
    }
    // Same for the single-flight rule: `start` would no-op, and navigating on
    // would show a report for the earlier text rather than this one.
    if (ref.read(analysisServiceProvider).isPending) {
      return;
    }

    // Fresh decision per upload: new requestId, new confirmedAt, snapshot
    // bound by value. A previous decision can never authorise this send.
    final decision = ConsentDecision.create(snapshotText: snapshot);

    // Keep session state in step so the report's view-text modal and a later
    // "edit input" both see exactly what was sent.
    ref.read(inputControllerProvider.notifier).onTextChanged(snapshot);

    // Not awaited: the report screen renders the pending state and owns the
    // outcome. `start` never throws — it maps failures into the state machine.
    unawaited(ref.read(analysisServiceProvider.notifier).start(decision));
    if (widget.returnToEvidence) {
      context.pop(
        AiRunStarted(requestId: decision.requestId, sentText: snapshot),
      );
      return;
    }
    unawaited(context.push('/report'));
  }
}
