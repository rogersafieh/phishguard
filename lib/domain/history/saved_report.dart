/// Saved report model for the on-phone check history (Feature 012).
///
/// A [SavedReport] is the outcome of one completed check, kept on this phone
/// only (PRD §11 ScanRecord, Constitution VI). It never holds the original
/// message text, the picture, a hostname or a URL: every free-text field is
/// masked before it gets here (see `history_masking.dart`).
library;

import 'package:phishguard/domain/analysis/risk_level.dart';

/// How the checked message reached the app.
enum InputKind {
  /// Typed or pasted into the input screen.
  pasted,

  /// Shared into the app from another app (FR-23).
  shared,

  /// Read from a screenshot on the phone (FR-03).
  screenshot;

  /// Parses a stored value, falling back to [pasted] for unknown values.
  static InputKind fromStored(String value) => InputKind.values.firstWhere(
    (k) => k.name == value,
    orElse: () => InputKind.pasted,
  );
}

/// One masked reason within a saved report (PRD §11 Finding).
class SavedFinding {
  /// Creates a [SavedFinding].
  const SavedFinding({
    required this.category,
    required this.text,
    this.maskedEvidence,
  });

  /// Restores a finding from its stored JSON form.
  factory SavedFinding.fromJson(Map<String, Object?> json) => SavedFinding(
    category: json['category']! as String,
    text: json['text']! as String,
    maskedEvidence: json['evidence'] as String?,
  );

  /// Server category driving the reason's icon, e.g. `urgency`.
  final String category;

  /// The masked explanation.
  final String text;

  /// A short masked quote, at most 120 characters.
  final String? maskedEvidence;

  /// The stored JSON form.
  Map<String, Object?> toJson() => <String, Object?>{
    'category': category,
    'text': text,
    if (maskedEvidence != null) 'evidence': maskedEvidence,
  };
}

/// The outcome of one completed check, as kept in the history.
class SavedReport {
  /// Creates a [SavedReport].
  const SavedReport({
    required this.id,
    required this.checkedAt,
    required this.inputKind,
    required this.riskLevel,
    required this.reasons,
    required this.recommendedActions,
    required this.limitations,
    required this.linkSignals,
    required this.modelVersion,
    required this.policyVersion,
  });

  /// Restores a report from its stored JSON form.
  factory SavedReport.fromJson(Map<String, Object?> json) => SavedReport(
    id: json['id']! as String,
    checkedAt: DateTime.parse(json['checkedAt']! as String),
    inputKind: InputKind.fromStored(json['inputKind']! as String),
    riskLevel: RiskLevel.fromWire(json['riskLevel']! as String),
    reasons: (json['reasons']! as List<Object?>)
        .map((e) => SavedFinding.fromJson(e! as Map<String, Object?>))
        .toList(growable: false),
    recommendedActions: _strings(json['actions']),
    limitations: _strings(json['limitations']),
    linkSignals: _strings(json['linkSignals']),
    modelVersion: json['modelVersion']! as String,
    policyVersion: json['policyVersion']! as String,
  );

  /// Random identifier, generated on save.
  final String id;

  /// When the check finished (the report's original time).
  final DateTime checkedAt;

  /// How the message reached the app.
  final InputKind inputKind;

  /// The categorical risk level.
  final RiskLevel riskLevel;

  /// Masked reasons.
  final List<SavedFinding> reasons;

  /// Masked recommended actions.
  final List<String> recommendedActions;

  /// Masked limitations of the evaluation.
  final List<String> limitations;

  /// Structural link flags (e.g. `shortened`), never a hostname.
  final List<String> linkSignals;

  /// Opaque model identifier.
  final String modelVersion;

  /// Opaque policy identifier.
  final String policyVersion;

  /// The stored JSON form.
  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'checkedAt': checkedAt.toIso8601String(),
    'inputKind': inputKind.name,
    'riskLevel': riskLevel.toWire(),
    'reasons': reasons.map((r) => r.toJson()).toList(growable: false),
    'actions': recommendedActions,
    'limitations': limitations,
    'linkSignals': linkSignals,
    'modelVersion': modelVersion,
    'policyVersion': policyVersion,
  };

  static List<String> _strings(Object? value) =>
      (value as List<Object?>? ?? const <Object?>[])
          .map((e) => e! as String)
          .toList(growable: false);
}
