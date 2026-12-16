// Shared set-up for the Feature 012 history tests.

import 'package:phishguard/data/history/in_memory_history_repository.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/history/saved_report.dart';
import 'package:phishguard/features/history/history_providers.dart';

import '../../support/harness.dart';

/// A saved report with the given fields.
SavedReport savedReport(
  String id, {
  DateTime? at,
  RiskLevel level = RiskLevel.high,
  InputKind kind = InputKind.pasted,
  String reason = 'השולח לוחץ לפעול מהר',
  List<String> linkSignals = const <String>[],
}) =>
    SavedReport(
      id: id,
      checkedAt: at ?? DateTime.now().subtract(const Duration(hours: 1)),
      inputKind: kind,
      riskLevel: level,
      reasons: <SavedFinding>[
        SavedFinding(
          category: 'urgency',
          text: reason,
          maskedEvidence: 'שלמו ב-⟦link⟧ תוך 24 שעות',
        ),
      ],
      recommendedActions: const <String>['אל תלחצו על הקישור'],
      limitations: const <String>[],
      linkSignals: linkSignals,
      modelVersion: 'm',
      policyVersion: 'p',
    );

/// Overrides with [repository] as the history.
List<Override> historyOverrides(
  InMemoryHistoryRepository repository,
) =>
    <Override>[
      ...offlineSafeOverrides(),
      historyRepositoryProvider.overrideWithValue(repository),
    ];
