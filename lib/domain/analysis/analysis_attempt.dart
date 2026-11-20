/// The lifecycle state of a single analysis (`data-model.md` §1.3).
///
/// Models the state machine idle → pending → done | failed | cancelled, with
/// single-flight enforced by the owning service (at most one `pending`).
library;

import 'package:dio/dio.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';

/// Base type for the analysis state machine.
sealed class AnalysisState {
  /// Const base constructor.
  const AnalysisState();
}

/// No analysis has started, or a terminal state was reset for a new attempt.
final class IdleState extends AnalysisState {
  /// Creates an [IdleState].
  const IdleState();
}

/// An analysis request is in flight.
final class PendingState extends AnalysisState {
  /// Creates a [PendingState].
  const PendingState();
}

/// The analysis completed and produced a report.
final class DoneState extends AnalysisState {
  /// Creates a [DoneState] carrying the produced [report].
  const DoneState(this.report);

  /// The successful risk report.
  final RiskReport report;
}

/// The analysis failed; no report was produced.
final class FailedState extends AnalysisState {
  /// Creates a [FailedState] carrying the [error].
  const FailedState(this.error);

  /// Why the analysis did not complete.
  final AppError error;
}

/// The analysis was cancelled by the user; no report was produced.
final class CancelledState extends AnalysisState {
  /// Creates a [CancelledState].
  const CancelledState();
}

/// An immutable snapshot of one analysis attempt and its metadata.
class AnalysisAttempt {
  /// Creates an [AnalysisAttempt].
  const AnalysisAttempt({
    required this.requestId,
    required this.state,
    this.startedAt,
    this.endedAt,
    this.cancelToken,
  });

  /// The initial idle attempt with no request in flight.
  const AnalysisAttempt.idle()
      : requestId = '',
        state = const IdleState(),
        startedAt = null,
        endedAt = null,
        cancelToken = null;

  /// Client-generated UUIDv4 identifying this attempt (empty when idle).
  final String requestId;

  /// Current lifecycle state.
  final AnalysisState state;

  /// When the `pending` state was entered, if started.
  final DateTime? startedAt;

  /// When a terminal state was reached, if ended.
  final DateTime? endedAt;

  /// Cancellation handle for the in-flight request, if pending.
  final CancelToken? cancelToken;

  /// Whether an analysis is currently in flight (single-flight guard).
  bool get isPending => state is PendingState;
}
