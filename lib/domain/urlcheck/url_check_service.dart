/// Orchestrates one AI-free link check from consent to a terminal state
/// (FR-24).
///
/// A sealed state rather than `AsyncValue`, matching the analysis flow, because
/// the domain has an `idle` state that `AsyncValue` cannot represent.
///
/// Guarantees, each with a test behind it:
///  - **single transmission site.** Only `start` sends, and only the confirm
///    button calls `start`;
///  - **single-use consent.** A [ConsentDecision] authorises exactly one send.
///    A consumed decision is a no-op, so a retry needs fresh consent
///    (Constitution II);
///  - **single-flight.** `start` is a no-op while a check is in flight, so a
///    double tap cannot produce two requests;
///  - **the `requestId` is the one minted at consent**, never reused;
///  - **a late response is dropped.** If the attempt was superseded or reset,
///    the arriving result is discarded rather than shown against text the user
///    has since changed.
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart';
import 'package:phishguard/data/urlcheck/url_check_dtos.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart'
    show kClientVersion;
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';

/// State of one link-check attempt.
sealed class UrlCheckState {
  /// Const base constructor.
  const UrlCheckState();
}

/// Nothing has been submitted.
final class UrlCheckIdle extends UrlCheckState {
  /// Creates a [UrlCheckIdle].
  const UrlCheckIdle();
}

/// A check is in flight.
final class UrlCheckPending extends UrlCheckState {
  /// Creates a [UrlCheckPending].
  const UrlCheckPending();
}

/// A check completed and produced findings.
final class UrlCheckDone extends UrlCheckState {
  /// Creates a [UrlCheckDone] carrying [result].
  const UrlCheckDone(this.result);

  /// The findings.
  final UrlCheckResult result;
}

/// A check failed. No findings are shown for a failed attempt (FR-012).
final class UrlCheckFailed extends UrlCheckState {
  /// Creates a [UrlCheckFailed] carrying [error].
  const UrlCheckFailed(this.error);

  /// Why it failed.
  final AppError error;
}

/// One link-check attempt.
class UrlCheckAttempt {
  /// Creates a [UrlCheckAttempt].
  const UrlCheckAttempt({
    required this.state,
    this.requestId,
    this.cancelToken,
    this.text,
  });

  /// The idle attempt.
  const UrlCheckAttempt.idle()
      : state = const UrlCheckIdle(),
        requestId = null,
        cancelToken = null,
        text = null;

  /// Current state.
  final UrlCheckState state;

  /// The request this attempt is keyed by, or null while idle.
  final String? requestId;

  /// Token that aborts the in-flight request, or null.
  final CancelToken? cancelToken;

  /// The text that was sent, held in memory only so the evidence summary
  /// (FR-27) can be opened for the same text. Never persisted, cleared with
  /// the attempt on [UrlCheckService.reset].
  final String? text;

  /// Whether a check is in flight.
  bool get isPending => state is UrlCheckPending;
}

/// Runs one link check at a time.
class UrlCheckService extends Notifier<UrlCheckAttempt> {
  @override
  UrlCheckAttempt build() => const UrlCheckAttempt.idle();

  /// Starts a check for a consented submission.
  ///
  /// No-op if a check is already in flight, or if [decision] has already been
  /// consumed — a reused decision can never authorise a second send, so a
  /// retry requires a fresh [ConsentDecision] (Constitution II).
  Future<void> start(ConsentDecision decision) async {
    if (state.isPending) {
      return;
    }
    if (!decision.consume()) {
      return;
    }

    final requestId = decision.requestId;
    final cancelToken = CancelToken();
    state = UrlCheckAttempt(
      state: const UrlCheckPending(),
      requestId: requestId,
      cancelToken: cancelToken,
      text: decision.snapshotText,
    );

    try {
      final installToken = await ref.read(installTokenProvider.future);
      final json = await ref.read(urlCheckApiProvider).check(
            body: <String, dynamic>{
              'requestId': requestId,
              'text': decision.snapshotText,
              'clientVersion': kClientVersion,
            },
            installToken: installToken,
            clientVersion: kClientVersion,
            cancelToken: cancelToken,
          );
      _settle(requestId, UrlCheckDone(urlCheckResultFromJson(json)));
    } on AppError catch (error) {
      _settle(requestId, UrlCheckFailed(error));
    } on Object {
      // Anything unexpected — including a decoding failure that escaped the
      // DTO layer — becomes an honest failure rather than a half-built result.
      _settle(requestId, const UrlCheckFailed(InternalError()));
    }
  }

  /// Cancels the in-flight check, if any.
  void cancel() {
    if (!state.isPending) {
      return;
    }
    state.cancelToken?.cancel();
    state = UrlCheckAttempt(
      state: const UrlCheckFailed(CancelledError()),
      requestId: state.requestId,
      text: state.text,
    );
  }

  /// Resets a terminal attempt back to idle.
  ///
  /// Called when the user leaves the flow, so a finished check does not linger
  /// behind a screen that no longer shows it (Constitution VI).
  void reset() {
    if (state.isPending) {
      return;
    }
    state = const UrlCheckAttempt.idle();
  }

  /// Applies a terminal state, unless this attempt is no longer current.
  ///
  /// The currency check is what stops a slow response being rendered against
  /// text the user has since replaced: if `requestId` has moved on, or the
  /// attempt was reset, the arriving result is dropped.
  void _settle(String requestId, UrlCheckState next) {
    if (state.requestId != requestId || !state.isPending) {
      return;
    }
    state = UrlCheckAttempt(
      state: next,
      requestId: requestId,
      text: state.text,
    );
  }
}

/// Provides the link-check service.
final urlCheckServiceProvider =
    NotifierProvider<UrlCheckService, UrlCheckAttempt>(UrlCheckService.new);
