/// Holds the session's [PastedMessage] (T051).
///
/// Session-only: the text lives in this notifier for the duration of the
/// paste → report flow and is never written to disk (Constitution VI). It is
/// the single source of truth for both the input screen and the consent step,
/// so cancelling the consent step returns to an editable field with the user's
/// edits intact (FR-003) and the report's "view the text I analysed" modal can
/// read the live value instead of the report (FR-007).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/analysis/pasted_message.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';

/// Owns the editable suspicious text for the current session.
class InputController extends Notifier<PastedMessage> {
  @override
  PastedMessage build() => PastedMessage.empty();

  /// Records an edit from either the input field or the consent preview.
  ///
  /// Length and whitespace rules are NOT enforced here — over-long text is
  /// allowed to exist in the field so the user can see the counter and trim
  /// it. Submission is gated on [PastedMessage.isSubmittable] by the UI
  /// (cite `data-model.md: PastedMessage.text`, 1–5000 and not
  /// whitespace-only).
  void onTextChanged(String next) {
    if (next == state.text) {
      return;
    }
    state = state.edit(next);
  }

  /// Clears the text, keeping the session alive.
  void clear() => onTextChanged('');

  /// Drops the whole message, for when the user leaves the flow.
  ///
  /// Called on the way back to Home so the suspicious text does not linger in
  /// memory behind a screen that no longer displays it. A screenshot the text
  /// was read from goes with it (Feature 011, Constitution VI).
  void reset() {
    state = PastedMessage.empty();
    ref.read(screenshotSessionProvider.notifier).clear();
  }
}

/// Provides the session's editable [PastedMessage].
final inputControllerProvider =
    NotifierProvider<InputController, PastedMessage>(InputController.new);
