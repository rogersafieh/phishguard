// Feature 012, T013: a completed report is saved once while saving is on;
// nothing is saved when saving is off or the check did not complete.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/history/in_memory_history_repository.dart';
import 'package:phishguard/data/sharing/shared_text_channel.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/features/history/history_providers.dart';
import 'package:phishguard/features/history/history_settings.dart';
import 'package:phishguard/features/history/report_archiver.dart';
import 'package:phishguard/features/sharing/shared_text_origin.dart';

import '../../support/harness.dart';

class _ScriptedAnalysis extends AnalysisService {
  @override
  AnalysisAttempt build() => const AnalysisAttempt.idle();

  void emit(AnalysisState next, {String requestId = 'r1'}) =>
      state = AnalysisAttempt(requestId: requestId, state: next);
}

void main() {
  late InMemoryHistoryRepository repository;
  late ProviderContainer container;

  setUp(() {
    repository = InMemoryHistoryRepository();
    container = ProviderContainer(
      overrides: <Override>[
        historyRepositoryProvider.overrideWithValue(repository),
        analysisServiceProvider.overrideWith(_ScriptedAnalysis.new),
      ],
    )..read(reportArchiverProvider);
  });
  tearDown(() => container.dispose());

  _ScriptedAnalysis analysis() =>
      container.read(analysisServiceProvider.notifier) as _ScriptedAnalysis;

  test('saves a completed report once, masked, as pasted', () async {
    final report = buildReport();
    analysis()
      ..emit(const PendingState())
      ..emit(DoneState(report))
      ..emit(DoneState(report));
    await pumpEventQueue();

    expect(repository.reports, hasLength(1));
    final saved = repository.reports.single;
    expect(saved.riskLevel, report.riskLevel);
    expect(saved.checkedAt, report.analyzedAt);
    expect(saved.inputKind, InputKind.pasted);
  });

  test('marks a shared message as shared', () async {
    container.read(sharedTextOriginProvider.notifier).origin =
        SharedTextSource.share;
    analysis().emit(DoneState(buildReport()));
    await pumpEventQueue();

    expect(repository.reports.single.inputKind, InputKind.shared);
  });

  test('saves nothing when saving is off', () async {
    await container
        .read(historySettingsProvider.notifier)
        .setSaveHistory(value: false);
    analysis().emit(DoneState(buildReport()));
    await pumpEventQueue();

    expect(repository.reports, isEmpty);
  });

  test('saves nothing for a cancelled check', () async {
    analysis()
      ..emit(const PendingState())
      ..emit(const CancelledState());
    await pumpEventQueue();

    expect(repository.reports, isEmpty);
  });
}
