/// Saves every completed report to the history while saving is on
/// (Feature 012, FR-001, research R7).
///
/// One place decides what is saved: only a valid report (`DoneState`) is.
/// Failed and cancelled attempts, and link-check-only results (which never
/// reach the analysis service), are not.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/history/history_masking.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/features/screenshot/screenshot_session.dart';
import 'package:phishguard/features/sharing/shared_text_origin.dart';
import 'package:uuid/uuid.dart';

/// Watches the analysis and saves each new report once. Read it once at the
/// app root to start it.
final reportArchiverProvider = Provider<void>((ref) {
  final savedRequests = <String>{};
  ref.listen<AnalysisAttempt>(analysisServiceProvider, (previous, next) {
    final state = next.state;
    if (state is! DoneState) {
      return;
    }
    final report = state.report;
    if (!savedRequests.add(report.requestId)) {
      return;
    }
    if (!ref.read(historySettingsProvider).saveHistory) {
      return;
    }
    final saved = savedReportFromRiskReport(
      report,
      currentInputKind(ref),
      id: const Uuid().v4(),
    );
    unawaited(ref.read(historyRepositoryProvider).save(saved));
  });
});

/// How the text being analysed reached the app.
InputKind currentInputKind(Ref ref) {
  if (textCameFromScreenshot(ref.read(screenshotSessionProvider))) {
    return InputKind.screenshot;
  }
  if (ref.read(sharedTextOriginProvider) != null) {
    return InputKind.shared;
  }
  return InputKind.pasted;
}
