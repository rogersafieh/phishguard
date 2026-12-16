/// Retention and filtering rules for the check history (Feature 012).
library;

import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/history/saved_report.dart';

/// How long a saved report is kept (PRD §11, Constitution VI).
const Duration kHistoryRetention = Duration(days: 30);

/// Drops reports older than [kHistoryRetention] at [now]. Reports dated in
/// the future (a changed clock) are kept. Returns newest first.
List<SavedReport> purgeExpired(List<SavedReport> reports, DateTime now) {
  final cutoff = now.subtract(kHistoryRetention);
  return sortNewestFirst(
    reports.where((r) => !r.checkedAt.isBefore(cutoff)).toList(),
  );
}

/// Sorts newest first (FR-007).
List<SavedReport> sortNewestFirst(List<SavedReport> reports) =>
    [...reports]..sort((a, b) => b.checkedAt.compareTo(a.checkedAt));

/// The History screen's filter (FR-008). Not stored.
class HistoryFilter {
  /// Creates a [HistoryFilter]. Empty [levels] means every level; a null
  /// bound leaves that side of the date range open.
  const HistoryFilter({this.levels = const <RiskLevel>{}, this.from, this.to});

  /// Risk levels to keep; empty keeps all.
  final Set<RiskLevel> levels;

  /// First day included (date only).
  final DateTime? from;

  /// Last day included (date only).
  final DateTime? to;

  /// Whether any filter is active.
  bool get isActive => levels.isNotEmpty || from != null || to != null;

  /// A copy with the given fields replaced.
  HistoryFilter copyWith({
    Set<RiskLevel>? levels,
    DateTime? from,
    DateTime? to,
    bool clearDates = false,
  }) => HistoryFilter(
    levels: levels ?? this.levels,
    from: clearDates ? null : (from ?? this.from),
    to: clearDates ? null : (to ?? this.to),
  );
}

/// Applies [filter] to [reports], keeping order.
List<SavedReport> applyFilter(List<SavedReport> reports, HistoryFilter filter) {
  final from = filter.from == null
      ? null
      : DateTime(filter.from!.year, filter.from!.month, filter.from!.day);
  final toExclusive = filter.to == null
      ? null
      : DateTime(
          filter.to!.year,
          filter.to!.month,
          filter.to!.day,
        ).add(const Duration(days: 1));
  return reports
      .where((r) {
        if (filter.levels.isNotEmpty && !filter.levels.contains(r.riskLevel)) {
          return false;
        }
        if (from != null && r.checkedAt.isBefore(from)) {
          return false;
        }
        if (toExclusive != null && !r.checkedAt.isBefore(toExclusive)) {
          return false;
        }
        return true;
      })
      .toList(growable: false);
}
