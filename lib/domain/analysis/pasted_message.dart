/// The user's in-session suspicious text (`data-model.md` §1.1).
///
/// Session-only and transient: it lives in memory for as long as the
/// paste → report flow is active and is NEVER serialised to disk
/// (Constitution VI). Nothing in this type persists itself; the owning
/// Riverpod notifier is disposed when the flow ends.
library;

/// Upper bound on the text length (`data-model.md: PastedMessage.text`).
///
/// Mirrors the server's `MAX_TEXT_LENGTH` in
/// `server/src/schemas/analyze_request.ts`; the UI disables its primary
/// action past this so an over-long body is never transmitted.
const int kMaxPastedTextLength = 5000;

/// Why a [PastedMessage] may not be submitted.
enum PastedMessageProblem {
  /// Empty or whitespace-only (`data-model.md: PastedMessage.text`).
  empty,

  /// Longer than [kMaxPastedTextLength] characters.
  tooLong,
}

/// An immutable snapshot of the current editable input.
class PastedMessage {
  /// Creates a [PastedMessage].
  const PastedMessage({
    required this.text,
    required this.createdAt,
    required this.lastEditedAt,
  });

  /// The empty initial message, before the user has typed anything.
  PastedMessage.empty()
      : text = '',
        createdAt = DateTime.now(),
        lastEditedAt = DateTime.now();

  /// The current editable value (1–[kMaxPastedTextLength], not
  /// whitespace-only — cite `data-model.md: PastedMessage.text`).
  final String text;

  /// First keystroke or paste (device-local).
  final DateTime createdAt;

  /// Last edit (device-local, `>= createdAt`).
  final DateTime lastEditedAt;

  /// Returns a copy carrying [next] as the current value.
  PastedMessage edit(String next) => PastedMessage(
        text: next,
        createdAt: createdAt,
        lastEditedAt: DateTime.now(),
      );

  /// Why this text cannot be submitted, or `null` when it is submittable.
  ///
  /// Checked here and again in the service layer immediately before an
  /// `AnalyzeRequest` is built (defence in depth, per `data-model.md` §1.1).
  PastedMessageProblem? get problem {
    if (text.length > kMaxPastedTextLength) {
      return PastedMessageProblem.tooLong;
    }
    if (text.trim().isEmpty) {
      return PastedMessageProblem.empty;
    }
    return null;
  }

  /// Whether this text satisfies every rule for transmission.
  bool get isSubmittable => problem == null;
}
