/// S02 Input (T052): paste or type the suspicious text.
///
/// Hebrew RTL multiline field with a live character counter. The primary
/// action is DISABLED — not merely warned about — while the text is empty,
/// whitespace-only, or over [kMaxPastedTextLength], so invalid input can
/// never reach the consent step and therefore can never be transmitted
/// (FR-002). Continuing opens the consent step; it does not send anything.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/ui/app_widgets.dart';
import 'package:phishguard/core/ui/content_direction.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/features/input/input_controller.dart';
import 'package:phishguard/features/screenshot/screenshot_screen.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';
import 'package:phishguard/features/sharing/shared_text_origin.dart';
import 'package:phishguard/l10n/app_localizations.dart';

/// The suspicious-text input screen.
class InputScreen extends ConsumerStatefulWidget {
  /// Creates the [InputScreen].
  const InputScreen({super.key});

  @override
  ConsumerState<InputScreen> createState() => _InputScreenState();
}

class _InputScreenState extends ConsumerState<InputScreen> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    // Seeded from session state so returning from the consent step (or from a
    // failed analysis) restores the user's edits (FR-003, FR-010).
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
    // AC-09: text the user did not type needs an explanation of where it came
    // from. Tied to the text still being present, so clearing the field also
    // clears a notice that would no longer describe anything.
    final fromAnotherApp =
        ref.watch(sharedTextOriginProvider) != null && message.text.isNotEmpty;
    // Feature 011: text read from a screenshot is unverified; say so, and keep
    // the picture one tap away for comparison while editing.
    final screenshot = ref.watch(screenshotSessionProvider);
    final fromScreenshot =
        textCameFromScreenshot(screenshot) && message.text.isNotEmpty;

    // Keep the field in step with session state when it was changed elsewhere
    // (e.g. edited in the consent preview, then "back to editing").
    //
    // Done through `ref.listen` rather than inline in `build`: assigning to a
    // TextEditingController notifies its listeners synchronously, and the
    // field we are building is one of them, so doing it here would mark a
    // widget dirty during build. `listen` fires after the frame instead.
    ref.listen<PastedMessage>(inputControllerProvider, (previous, next) {
      if (_textController.text == next.text) {
        return;
      }
      _textController.value = TextEditingValue(
        text: next.text,
        selection: TextSelection.collapsed(offset: next.text.length),
      );
    });

    return Scaffold(
      appBar: AppBar(title: Text(l10n.inputTitle)),
      body: SafeArea(
        child: Padding(
          padding: kPagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _textController,
                  onChanged:
                      ref.read(inputControllerProvider.notifier).onTextChanged,
                  // NFR-14, FR-29: the message keeps its own direction; an
                  // empty field follows the interface.
                  textDirection: contentDirection(
                    message.text,
                    Directionality.of(context),
                  ),
                  maxLines: null,
                  expands: true,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.inputFieldLabel,
                    hintText: l10n.inputPlaceholder,
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                    errorText: _errorText(l10n, message),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      l10n.inputCounter(
                        message.text.length,
                        kMaxPastedTextLength,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: message.problem == PastedMessageProblem.tooLong
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: message.text.isEmpty
                        ? null
                        : ref.read(inputControllerProvider.notifier).clear,
                    child: Text(l10n.inputClearAction),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (fromAnotherApp)
                AppNotice(
                  message: l10n.inputFromSharedAppNotice,
                  icon: Icons.share_outlined,
                ),
              if (fromScreenshot) ...<Widget>[
                AppNotice(
                  key: const Key('input-from-screenshot'),
                  message: l10n.inputFromScreenshotNotice,
                  icon: Icons.document_scanner_outlined,
                  emphasis: true,
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    key: const Key('input-compare-picture'),
                    onPressed: () => unawaited(
                      showPictureViewer(context, screenshot.picture!),
                    ),
                    icon: const Icon(Icons.image_search_outlined),
                    label: Text(l10n.inputComparePictureAction),
                  ),
                ),
              ],
              AppNotice(
                message: l10n.inputNothingSentYetNotice,
                icon: Icons.lock_outline,
              ),
              AppPrimaryButton(
                label: l10n.inputContinueAction,
                icon: Icons.arrow_forward,
                onPressed: message.isSubmittable ? _continueToConsent : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens the consent step. Sends nothing (FR-002).
  ///
  /// Also drops the "came from another app" provenance: the user has now read
  /// the text in the field and chosen to go on, so the notice has done its job
  /// and should not follow them back here after an edit.
  void _continueToConsent() {
    ref.read(sharedTextOriginProvider.notifier).clear();
    unawaited(context.push('/consent'));
  }

  /// Hebrew explanation of why the text cannot be submitted (FR-002).
  ///
  /// Suppressed while the field is untouched so the screen does not open in an
  /// error state.
  String? _errorText(AppLocalizations l10n, PastedMessage message) {
    return switch (message.problem) {
      PastedMessageProblem.tooLong =>
        l10n.inputErrorTooLong(kMaxPastedTextLength),
      PastedMessageProblem.empty when message.text.isNotEmpty =>
        l10n.inputErrorEmpty,
      _ => null,
    };
  }
}
