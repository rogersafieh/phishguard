/// Domain interface for the on-phone check history (Feature 012,
/// contracts/history-repository.md).
library;

import 'package:phishguard/domain/history/saved_report.dart';

/// Stores saved reports on this phone only.
abstract interface class HistoryRepository {
  /// Loads the history and purges expired reports. Safe to call twice.
  Future<void> open({DateTime? now});

  /// All saved reports, newest first.
  List<SavedReport> get reports;

  /// Whether [open] found an unreadable history and started empty.
  bool get historyWasReset;

  /// Emits the current list after every change.
  Stream<List<SavedReport>> watch();

  /// Saves one (already masked) report and purges expired ones.
  Future<void> save(SavedReport report, {DateTime? now});

  /// Deletes one report and its findings.
  Future<void> delete(String id);

  /// Deletes everything and makes old data unrecoverable.
  Future<void> deleteAll();
}
