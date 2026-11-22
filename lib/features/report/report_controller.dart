/// S03 Report view state (T057).
///
/// Projects the domain [AnalysisAttempt] onto the four things the report
/// screen can show, so the screen never switches on domain states itself:
///
///  - [ReportProgress]  — in flight, cancel offered (FR-009);
///  - [ReportReady]     — a validated report; `unknown` swaps the retry
///    affordance for "edit input and analyse again" (FR-007);
///  - [ReportFailure]   — no risk level, retry + edit offered (FR-010);
///  - [ReportCancelled] — user cancelled; honest best-effort wording (FR-009).
///
/// Both recovery actions deliberately route back through the consent step or
/// the input screen: a new upload always needs a fresh `ConsentDecision`, so
/// neither action can re-send on its own (FR-003; M2 no-reuse).
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';

/// What the report screen should render.
sealed class ReportViewState {
  /// Const base constructor.
  const ReportViewState();
}

/// Nothing has been submitted in this session.
final class ReportAbsent extends ReportViewState {
  /// Creates a [ReportAbsent].
  const ReportAbsent();
}

/// The analysis is in flight.
final class ReportProgress extends ReportViewState {
  /// Creates a [ReportProgress].
  const ReportProgress();
}

/// A validated report is available.
final class ReportReady extends ReportViewState {
  /// Creates a [ReportReady] for [report].
  const ReportReady(this.report);

  /// The validated report.
  final RiskReport report;

  /// Whether to offer "edit input and analyse again" instead of a retry.
  ///
  /// True only for `unknown`: a report was produced, so "retry analysis"
  /// would misrepresent a successful analysis as a failure (FR-007).
  bool get offersEditAndReanalyse => report.riskLevel == RiskLevel.unknown;
}

/// The analysis did not complete; no risk level may be shown (FR-010).
final class ReportFailure extends ReportViewState {
  /// Creates a [ReportFailure] for [error].
  const ReportFailure(this.error);

  /// Why the analysis did not complete.
  final AppError error;
}

/// The user cancelled the in-flight analysis.
final class ReportCancelled extends ReportViewState {
  /// Creates a [ReportCancelled].
  const ReportCancelled();
}

/// Projects the current [AnalysisAttempt] onto a [ReportViewState].
final reportViewStateProvider = Provider<ReportViewState>((ref) {
  final attempt = ref.watch(analysisServiceProvider);
  return switch (attempt.state) {
    IdleState() => const ReportAbsent(),
    PendingState() => const ReportProgress(),
    DoneState(:final report) => ReportReady(report),
    FailedState(:final error) => ReportFailure(error),
    CancelledState() => const ReportCancelled(),
  };
});

/// Cancels the in-flight analysis (FR-009).
void cancelAnalysis(WidgetRef ref) =>
    ref.read(analysisServiceProvider.notifier).cancel();

/// Retries after a failure, via a fresh explicit confirmation.
///
/// Clears the terminal attempt and returns to the consent step rather than
/// re-sending: the previous `ConsentDecision` is single-use and a new upload
/// requires new consent (FR-003). The user's text is preserved.
void retryAnalysis(WidgetRef ref, BuildContext context) {
  ref.read(analysisServiceProvider.notifier).reset();
  final router = GoRouter.of(context);
  // `pop` asserts when there is nothing to pop, which would crash the retry
  // button on any stack we did not anticipate. Fall back to the consent step.
  if (router.canPop()) {
    router.pop();
  } else {
    router.go('/consent');
  }
}

/// Returns to the editable input with the text preserved.
///
/// Used by `unknown` ("edit input and analyse again") and by the failure
/// state's "edit input" action. Pops back past the consent step so the user
/// lands on the field itself.
void editInputAgain(WidgetRef ref, BuildContext context) {
  ref.read(analysisServiceProvider.notifier).reset();
  final router = GoRouter.of(context);
  if (!router.canPop()) {
    router.go('/input');
    return;
  }
  router.pop(); // leave /report
  if (router.canPop()) {
    router.pop(); // leave /consent, landing on /input
  }
}

/// Leaves the flow entirely and drops the session text from memory.
///
/// Uses `go`, not `pushReplacement`: the latter swaps only the top route, so
/// the compose screens would stay on the stack and the Android back button
/// would land the user on a stale consent step holding text the app has just
/// discarded. `go` resets the stack to Home.
void leaveFlow(WidgetRef ref, BuildContext context, VoidCallback clearInput) {
  ref.read(analysisServiceProvider.notifier).reset();
  clearInput();
  GoRouter.of(context).go('/home');
}
