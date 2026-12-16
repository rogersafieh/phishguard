import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/history/retention.dart';
import 'package:phishguard/domain/history/saved_report.dart';

SavedReport report(String id, DateTime at, [RiskLevel level = RiskLevel.low]) =>
    SavedReport(
      id: id,
      checkedAt: at,
      inputKind: InputKind.pasted,
      riskLevel: level,
      reasons: const <SavedFinding>[],
      recommendedActions: const <String>[],
      limitations: const <String>[],
      linkSignals: const <String>[],
      modelVersion: 'm',
      policyVersion: 'p',
    );

void main() {
  final now = DateTime(2026, 12, 16, 12);

  group('purgeExpired', () {
    test('keeps 29 days, removes 31 days, keeps the future', () {
      final kept = purgeExpired(<SavedReport>[
        report('old', now.subtract(const Duration(days: 31)), RiskLevel.high),
        report('recent', now.subtract(const Duration(days: 29))),
        report('future', now.add(const Duration(days: 2))),
      ], now);
      expect(kept.map((r) => r.id), <String>['future', 'recent']);
    });
  });

  group('applyFilter', () {
    final all = <SavedReport>[
      report('a', DateTime(2026, 12, 15, 9), RiskLevel.high),
      report('b', DateTime(2026, 12, 10, 9), RiskLevel.medium),
      report('c', DateTime(2026, 12, 1, 9), RiskLevel.high),
    ];

    test('no filter keeps everything', () {
      expect(applyFilter(all, const HistoryFilter()).length, 3);
    });

    test('filters by level', () {
      final out = applyFilter(
        all,
        const HistoryFilter(levels: <RiskLevel>{RiskLevel.high}),
      );
      expect(out.map((r) => r.id), <String>['a', 'c']);
    });

    test('filters by an inclusive date range', () {
      final out = applyFilter(
        all,
        HistoryFilter(from: DateTime(2026, 12, 10), to: DateTime(2026, 12, 15)),
      );
      expect(out.map((r) => r.id), <String>['a', 'b']);
    });

    test('combines level and dates', () {
      final out = applyFilter(
        all,
        HistoryFilter(
          levels: const <RiskLevel>{RiskLevel.high},
          from: DateTime(2026, 12, 5),
        ),
      );
      expect(out.map((r) => r.id), <String>['a']);
    });
  });
}
