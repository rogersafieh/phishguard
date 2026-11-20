/// The four categorical risk levels
/// (`data-model.md` §1.4 → RiskReport.riskLevel).
library;

/// A categorical phishing-risk assessment.
///
/// These are the only permitted outcomes. There is no numeric probability
/// and no "safe" guarantee (Constitution IV).
enum RiskLevel {
  /// No significant manipulation signals were detected in the input.
  low,

  /// Signals were detected that warrant independent verification.
  medium,

  /// A strong accumulation of manipulation signals was detected.
  high,

  /// The information was insufficient to form a confident category.
  unknown;

  /// Parses the wire value, throwing [FormatException] on any other string.
  ///
  /// Strict by design: an unrecognised level is treated as a schema
  /// violation, never silently coerced (NFR-12).
  static RiskLevel fromWire(String value) => switch (value) {
        'low' => RiskLevel.low,
        'medium' => RiskLevel.medium,
        'high' => RiskLevel.high,
        'unknown' => RiskLevel.unknown,
        _ => throw FormatException('Unknown risk level: $value'),
      };

  /// The wire representation, matching the schema enum values.
  String toWire() => name;
}
