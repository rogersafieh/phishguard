/// Domain model for a completed risk analysis (`data-model.md` §1.4–§1.6).
///
/// This is a pure domain type with no transport concerns. It deliberately
/// does NOT carry the original pasted text (Constitution VI); the source text
/// is only ever read from live session state via the "view the text I
/// analysed" affordance, never from the report.
library;

import 'package:phishguard/data/analysis/analysis_dtos.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';

/// A single reason supporting the risk assessment.
class RiskReason {
  /// Creates a [RiskReason].
  const RiskReason({
    required this.category,
    required this.text,
    this.evidenceSnippet,
  });

  /// Maps a transport [RiskReasonDto] to a domain [RiskReason].
  factory RiskReason.fromDto(RiskReasonDto dto) => RiskReason(
        category: dto.category,
        text: dto.text,
        evidenceSnippet: dto.evidenceSnippet,
      );

  /// Server-chosen category driving the reason's icon (e.g. `urgency`).
  final String category;

  /// The Hebrew statement shown to the user.
  final String text;

  /// Optional short, pre-redacted quote from the input (≤ 120 chars).
  final String? evidenceSnippet;
}

/// A URL detected in the input, rendered as non-interactive text only.
class UrlFinding {
  /// Creates a [UrlFinding].
  const UrlFinding({
    required this.host,
    this.flags = const <String>[],
    this.limits = const <String>[],
  });

  /// Maps a transport [UrlFindingDto] to a domain [UrlFinding].
  factory UrlFinding.fromDto(UrlFindingDto dto) => UrlFinding(
        host: dto.host,
        flags: dto.flags,
        limits: dto.limits,
      );

  /// Normalised lowercase hostname, no scheme, no path.
  final String host;

  /// Structural signal flags (e.g. `shortened`, `look_alike_domain`).
  final List<String> flags;

  /// Caveats about the finding (e.g. "shortened; destination unknown").
  final List<String> limits;
}

/// The categorical outcome of one completed analysis.
class RiskReport {
  /// Creates a [RiskReport].
  const RiskReport({
    required this.requestId,
    required this.riskLevel,
    required this.reasons,
    required this.recommendedActions,
    required this.limitations,
    required this.urlFindings,
    required this.modelVersion,
    required this.policyVersion,
    required this.analyzedAt,
  });

  /// Maps a validated transport [AnalyzeResponse] to a domain [RiskReport].
  ///
  /// Assumes structural validation already passed (see
  /// `risk_report_validator.dart`); still parses `riskLevel` strictly.
  factory RiskReport.fromDto(AnalyzeResponse dto) => RiskReport(
        requestId: dto.requestId,
        riskLevel: RiskLevel.fromWire(dto.riskLevel),
        reasons: dto.reasons.map(RiskReason.fromDto).toList(),
        recommendedActions: dto.recommendedActions,
        limitations: dto.limitations,
        urlFindings: dto.urlFindings.map(UrlFinding.fromDto).toList(),
        modelVersion: dto.modelVersion,
        policyVersion: dto.policyVersion,
        analyzedAt: dto.analyzedAt,
      );

  /// Correlation id for this analysis (for log correlation; not shown).
  final String requestId;

  /// The categorical risk level.
  final RiskLevel riskLevel;

  /// At least one reason tied to the input.
  final List<RiskReason> reasons;

  /// At least one recommended next action.
  final List<String> recommendedActions;

  /// Limits of the evaluation (may include a language-scope caveat).
  final List<String> limitations;

  /// URLs found in the input, always rendered non-interactively.
  final List<UrlFinding> urlFindings;

  /// Opaque model identifier that produced this report.
  final String modelVersion;

  /// Opaque prompt/schema policy version.
  final String policyVersion;

  /// When the client decoded the response (device-local time).
  final DateTime analyzedAt;
}
