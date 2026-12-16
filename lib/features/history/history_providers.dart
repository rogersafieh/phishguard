/// Riverpod wiring for the check history (Feature 012).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/data/history/in_memory_history_repository.dart';
import 'package:phishguard/domain/history/history_repository.dart';
import 'package:phishguard/domain/history/saved_report.dart';

/// The history store. `main.dart` overrides it with the encrypted on-phone
/// repository, opened before the first frame; the default keeps reports in
/// memory only.
final historyRepositoryProvider = Provider<HistoryRepository>(
  (_) => InMemoryHistoryRepository(),
);

/// The saved reports, newest first, updated after every change.
final savedReportsProvider = StreamProvider<List<SavedReport>>((ref) async* {
  final repository = ref.watch(historyRepositoryProvider);
  yield repository.reports;
  yield* repository.watch();
});

/// The current list, or empty while it loads.
final savedReportListProvider = Provider<List<SavedReport>>(
  (ref) =>
      ref.watch(savedReportsProvider).value ??
      ref.watch(historyRepositoryProvider).reports,
);

/// How many reports are saved (FR-006).
final savedReportCountProvider = Provider<int>(
  (ref) => ref.watch(savedReportListProvider).length,
);
