/// A history kept in memory only (Feature 012).
///
/// The default when no on-phone repository was opened (widget tests, and any
/// entry point that does not set one up). Nothing is written anywhere.
library;

import 'dart:async';

import 'package:phishguard/domain/history/history_repository.dart';
import 'package:phishguard/domain/history/retention.dart';
import 'package:phishguard/domain/history/saved_report.dart';

/// Keeps saved reports in memory.
class InMemoryHistoryRepository implements HistoryRepository {
  /// Creates an in-memory history, optionally pre-filled with [initial].
  InMemoryHistoryRepository([List<SavedReport> initial = const []])
    : _reports = sortNewestFirst(initial);

  List<SavedReport> _reports;
  final StreamController<List<SavedReport>> _changes =
      StreamController<List<SavedReport>>.broadcast();

  @override
  List<SavedReport> get reports => List.unmodifiable(_reports);

  @override
  bool get historyWasReset => false;

  @override
  Stream<List<SavedReport>> watch() => _changes.stream;

  @override
  Future<void> open({DateTime? now}) async {
    _reports = purgeExpired(_reports, now ?? DateTime.now());
    _changes.add(reports);
  }

  @override
  Future<void> save(SavedReport report, {DateTime? now}) async {
    _reports = purgeExpired(<SavedReport>[
      report,
      ..._reports.where((r) => r.id != report.id),
    ], now ?? DateTime.now());
    _changes.add(reports);
  }

  @override
  Future<void> delete(String id) async {
    _reports = _reports.where((r) => r.id != id).toList(growable: false);
    _changes.add(reports);
  }

  @override
  Future<void> deleteAll() async {
    _reports = const <SavedReport>[];
    _changes.add(reports);
  }
}
