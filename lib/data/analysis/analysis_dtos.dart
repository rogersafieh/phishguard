/// Transport DTOs mirroring `contracts/risk-report.schema.json` and the
/// analyze request/error shapes. These are wire types only: `riskLevel` stays
/// a raw `String` here and is converted to the domain enum in the mapping
/// layer (`risk_report.dart`), keeping JSON concerns out of the domain.
library;

import 'package:freezed_annotation/freezed_annotation.dart';

part 'analysis_dtos.freezed.dart';
part 'analysis_dtos.g.dart';

/// Request body for `POST /v1/analyze`.
///
/// `data-model.md` §1.7: `text` 1–5000 and not whitespace-only;
/// `requestId` a UUIDv4; `localeHint` ISO 639-1, advisory only (FR-016),
/// default `he`; `clientVersion` semver.
@freezed
abstract class AnalyzeRequest with _$AnalyzeRequest {
  /// Creates an [AnalyzeRequest].
  const factory AnalyzeRequest({
    required String requestId,
    required String text,
    required String clientVersion,
    @Default('he') String localeHint,
  }) = _AnalyzeRequest;

  /// Deserialises an [AnalyzeRequest] from JSON.
  factory AnalyzeRequest.fromJson(Map<String, dynamic> json) =>
      _$AnalyzeRequestFromJson(json);
}

/// Success response for `POST /v1/analyze` (the raw risk report).
@freezed
abstract class AnalyzeResponse with _$AnalyzeResponse {
  /// Creates an [AnalyzeResponse].
  const factory AnalyzeResponse({
    required String requestId,
    required String riskLevel,
    required List<RiskReasonDto> reasons,
    required List<String> recommendedActions,
    required String modelVersion,
    required String policyVersion,
    required DateTime analyzedAt,
    @Default(<String>[]) List<String> limitations,
    @Default(<UrlFindingDto>[]) List<UrlFindingDto> urlFindings,
  }) = _AnalyzeResponse;

  /// Deserialises an [AnalyzeResponse] from JSON.
  factory AnalyzeResponse.fromJson(Map<String, dynamic> json) =>
      _$AnalyzeResponseFromJson(json);
}

/// One reason entry inside a risk report (`data-model.md` §1.5).
@freezed
abstract class RiskReasonDto with _$RiskReasonDto {
  /// Creates a [RiskReasonDto].
  const factory RiskReasonDto({
    required String category,
    required String text,
    String? evidenceSnippet,
  }) = _RiskReasonDto;

  /// Deserialises a [RiskReasonDto] from JSON.
  factory RiskReasonDto.fromJson(Map<String, dynamic> json) =>
      _$RiskReasonDtoFromJson(json);
}

/// One URL finding inside a risk report (`data-model.md` §1.6).
@freezed
abstract class UrlFindingDto with _$UrlFindingDto {
  /// Creates a [UrlFindingDto].
  const factory UrlFindingDto({
    required String host,
    @Default(<String>[]) List<String> flags,
    @Default(<String>[]) List<String> limits,
  }) = _UrlFindingDto;

  /// Deserialises a [UrlFindingDto] from JSON.
  factory UrlFindingDto.fromJson(Map<String, dynamic> json) =>
      _$UrlFindingDtoFromJson(json);
}

/// Error envelope wrapper returned for any non-2xx response.
@freezed
abstract class ErrorEnvelopeDto with _$ErrorEnvelopeDto {
  /// Creates an [ErrorEnvelopeDto].
  const factory ErrorEnvelopeDto({
    required ErrorBodyDto error,
  }) = _ErrorEnvelopeDto;

  /// Deserialises an [ErrorEnvelopeDto] from JSON.
  factory ErrorEnvelopeDto.fromJson(Map<String, dynamic> json) =>
      _$ErrorEnvelopeDtoFromJson(json);
}

/// The `error` body inside an [ErrorEnvelopeDto] (see `contracts/errors.md`).
@freezed
abstract class ErrorBodyDto with _$ErrorBodyDto {
  /// Creates an [ErrorBodyDto].
  const factory ErrorBodyDto({
    required String code,
    required String message,
    required String requestId,
    int? retryAfterMs,
  }) = _ErrorBodyDto;

  /// Deserialises an [ErrorBodyDto] from JSON.
  factory ErrorBodyDto.fromJson(Map<String, dynamic> json) =>
      _$ErrorBodyDtoFromJson(json);
}
