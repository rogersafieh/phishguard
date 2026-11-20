/// Client-side structural re-validation of the analysis response.
///
/// Belt-and-suspenders over the server's schema check (NFR-12, Constitution
/// III): a malformed or surprising payload MUST become a failure, never a
/// report. Operates on the raw decoded JSON so it can also reject forbidden
/// keys that DTO decoding would silently drop.
library;

import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_dtos.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';

/// Keys that would imply a numeric probability or safety guarantee, which the
/// product forbids (Constitution IV). Their mere presence fails validation.
const Set<String> _forbiddenKeys = {
  'probability',
  'confidence',
  'score',
  'percent',
  'percentage',
  'certainty',
};

/// Validates [json] and returns a parsed [AnalyzeResponse].
///
/// Throws [SchemaInvalidError] if: `riskLevel` is not one of the four
/// permitted values; `reasons` or `recommendedActions` is missing/empty; a
/// forbidden numeric-probability key is present; or decoding otherwise fails.
AnalyzeResponse validateAndParseResponse(Map<String, dynamic> json) {
  for (final key in json.keys) {
    if (_forbiddenKeys.contains(key.toLowerCase())) {
      throw const SchemaInvalidError();
    }
  }

  final riskLevel = json['riskLevel'];
  if (riskLevel is! String || !_isKnownRiskLevel(riskLevel)) {
    throw const SchemaInvalidError();
  }

  if (!_isNonEmptyList(json['reasons']) ||
      !_isNonEmptyList(json['recommendedActions'])) {
    throw const SchemaInvalidError();
  }

  try {
    return AnalyzeResponse.fromJson(json);
  } on Object {
    throw const SchemaInvalidError();
  }
}

bool _isKnownRiskLevel(String value) {
  try {
    RiskLevel.fromWire(value);
    return true;
  } on FormatException {
    return false;
  }
}

bool _isNonEmptyList(Object? value) => value is List && value.isNotEmpty;
