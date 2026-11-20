/// A user's explicit consent to upload a specific text (`data-model.md` §1.2).
///
/// Bound by value: the `snapshotText` is the exact text that will be
/// transmitted, captured at the moment the user confirmed. Later edits to the
/// input do NOT change a decision already made. A new upload requires a new
/// decision (Constitution II — consent per upload).
///
/// Single-use: a decision authorizes exactly ONE upload. Once consumed, it
/// can never authorize another — so a retry after a failure or
/// cancellation requires a fresh, explicit confirmation (FR-003; M2 no-reuse).
/// The fields are immutable; only the one-way consumed latch can change, and
/// only forward.
///
/// This type is defined here as a foundation data model; it is *populated* by
/// the consent step in a later phase.
library;

import 'package:uuid/uuid.dart';

/// A single-use record of one consent-to-upload decision.
class ConsentDecision {
  /// Creates a [ConsentDecision] with explicit values (for tests and
  /// deserialisation). Prefer [ConsentDecision.create] in app code so the
  /// `requestId` is always freshly minted and never reused.
  ConsentDecision({
    required this.snapshotText,
    required this.requestId,
    required this.confirmedAt,
  });

  /// Creates a fresh, single-use consent decision for [snapshotText].
  ///
  /// Mints a new UUIDv4 `requestId` and stamps `confirmedAt` to now on every
  /// call. This is the ONLY way app code should create a decision: it makes
  /// each upload — including a retry after failure — structurally carry a
  /// fresh id and a fresh snapshot, so an earlier id or snapshot cannot be
  /// accidentally reused (M2; Constitution II — consent per upload).
  factory ConsentDecision.create({required String snapshotText}) =>
      ConsentDecision(
        snapshotText: snapshotText,
        requestId: const Uuid().v4(),
        confirmedAt: DateTime.now(),
      );

  /// The exact text that will be uploaded (1–5000, not whitespace-only).
  final String snapshotText;

  /// Fresh UUIDv4 minted at confirmation; keys the whole attempt.
  final String requestId;

  /// When the user confirmed the upload (device-local time).
  final DateTime confirmedAt;

  bool _consumed = false;

  /// Whether this decision has already authorized an upload.
  bool get isConsumed => _consumed;

  /// Claims this decision for a single upload.
  ///
  /// Returns `true` exactly once — on the first call — and `false` on every
  /// subsequent call. The authorization layer calls this before sending; a
  /// `false` result means the decision was already used and MUST NOT start a
  /// new request, enforcing one explicit consent per upload (FR-003; M2). The
  /// latch is one-way: it never resets.
  bool consume() {
    if (_consumed) {
      return false;
    }
    _consumed = true;
    return true;
  }
}
