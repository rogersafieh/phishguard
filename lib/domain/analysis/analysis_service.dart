/// Orchestrates one analysis from consent to a terminal state.
///
/// Riverpod [Notifier] over [AnalysisAttempt]. A custom sealed [AnalysisState]
/// is used instead of `AsyncValue` because the domain has `idle` and
/// `cancelled` states that `AsyncValue` cannot represent.
///
/// Guarantees (FR-009; analyze contract M2):
///  - single-flight: `start` is a no-op while an attempt is pending;
///  - single-use consent: a `ConsentDecision` authorizes exactly one upload;
///    reusing a consumed decision (e.g. after a failure or cancellation) is a
///    no-op and never starts a new request — a retry needs fresh consent;
///  - the `requestId` is the one minted at consent (fresh per user-initiated
///    upload — see `data-model.md` §1.2), never reused across attempts;
///  - a response that arrives after cancellation (or after the attempt was
///    superseded) is dropped and never becomes a report.
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/analysis_dtos.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/analysis/risk_report_validator.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/features/settings/app_language.dart';

/// Client version sent as `X-Client-Version` and in the request body.
///
/// Hard-coded for this slice; a later slice can source it from package
/// metadata at runtime.
const String kClientVersion = '1.0.0+1';

/// Orchestrates the paste → report flow for a single attempt at a time.
class AnalysisService extends Notifier<AnalysisAttempt> {
  @override
  AnalysisAttempt build() => const AnalysisAttempt.idle();

  /// Starts an analysis for a consented upload.
  ///
  /// No-op if an attempt is already pending (single-flight) or if [decision]
  /// has already been consumed (single-use consent — a reused decision cannot
  /// authorize a second upload; a retry requires a fresh [ConsentDecision]).
  /// Uses the consent's `requestId`; never mints or reuses a different one.
  Future<void> start(ConsentDecision decision) async {
    if (state.isPending) {
      return;
    }
    if (!decision.consume()) {
      return;
    }
    final requestId = decision.requestId;
    final cancelToken = CancelToken();
    final startedAt = DateTime.now();
    state = AnalysisAttempt(
      requestId: requestId,
      state: const PendingState(),
      startedAt: startedAt,
      cancelToken: cancelToken,
    );

    try {
      final installToken = await ref.read(installTokenProvider.future);
      final request = AnalyzeRequest(
        requestId: requestId,
        text: decision.snapshotText,
        clientVersion: kClientVersion,
        // The answer's language: the language the user chose for the app
        // (FR-29), never the message's (Feature 010). Only the two-letter
        // code is sent.
        localeHint: ref.read(appLanguageProvider).code,
      );
      final json = await ref.read(analysisApiProvider).analyze(
            body: request.toJson(),
            installToken: installToken,
            clientVersion: kClientVersion,
            cancelToken: cancelToken,
          );
      final report = RiskReport.fromDto(validateAndParseResponse(json));
      _settle(requestId, startedAt, DoneState(report));
    } on AppError catch (error) {
      final next = error is CancelledError
          ? const CancelledState()
          : FailedState(error);
      _settle(requestId, startedAt, next);
    } on Object {
      _settle(requestId, startedAt, const FailedState(InternalError()));
    }
  }

  /// Cancels the in-flight attempt, if any.
  ///
  /// Closes the HTTP connection (which the server propagates to the upstream
  /// model, best-effort) and moves to [CancelledState]. Any late response is
  /// subsequently dropped by [_settle]'s currency check.
  void cancel() {
    if (!state.isPending) {
      return;
    }
    state.cancelToken?.cancel();
    state = AnalysisAttempt(
      requestId: state.requestId,
      state: const CancelledState(),
      startedAt: state.startedAt,
      endedAt: DateTime.now(),
    );
  }

  /// Resets a terminal attempt back to idle so a new analysis can begin.
  void reset() {
    if (state.isPending) {
      return;
    }
    state = const AnalysisAttempt.idle();
  }

  /// Applies a terminal [next] state only if [requestId] is still the current
  /// pending attempt — dropping responses that arrive after cancellation or
  /// supersession.
  void _settle(String requestId, DateTime startedAt, AnalysisState next) {
    if (state.requestId != requestId || !state.isPending) {
      return;
    }
    state = AnalysisAttempt(
      requestId: requestId,
      state: next,
      startedAt: startedAt,
      endedAt: DateTime.now(),
    );
  }
}

/// Provides the [AnalysisService] and its current [AnalysisAttempt].
final analysisServiceProvider =
    NotifierProvider<AnalysisService, AnalysisAttempt>(AnalysisService.new);
