/// Transport DTOs mirroring `contracts/risk-report.schema.json` and the
/// analyze request/error shapes. These are wire types only: `riskLevel` stays
/// a raw `String` here and is converted to the domain enum in the mapping
/// layer (`risk_report.dart`), keeping JSON concerns out of the domain.
///
/// PRIVACY: `toString()` IS A LEAK CHANNEL. Freezed generates a `toString`
/// that interpolates every field, so the default implementation on the DTOs
/// below would print the user's pasted message, an evidence quote from it, or
/// a hostname taken out of it. Nothing in the app interpolates a DTO today,
/// but `toString` is what any future log line, exception message, crash
/// reporter or debugger inspection reaches for — and by then the leak is
/// silent (NFR-07, Constitution VI).
///
/// So every DTO that can carry user content declares
/// `@Freezed(toStringOverride: false)`. No `toString` is generated for it and
/// none is written by hand, so these types fall back to `Object.toString()`
/// and render as `Instance of '_AnalyzeRequest'` — no field is interpolated
/// at all.
///
/// That is deliberately stronger than a hand-redacted `toString`: there is no
/// field list to keep in sync, so adding a sensitive field later cannot
/// reintroduce the leak. Debug output is correspondingly opaque; read the
/// specific field you need instead of printing the object. (A hand-written
/// `toString` on the class body would not help anyway — Freezed generates the
/// concrete class with `implements`, not `extends`, so the instance you hold
/// never inherits it.)
///
/// `toStringOverride` affects ONLY `toString`: `fromJson`/`toJson`, `==`,
/// `hashCode` and `copyWith` are generated exactly as before.
///
/// `test/unit/dto_tostring_test.dart` locks this down and survives
/// regeneration: drop the annotation and Freezed puts the leaky `toString`
/// back, and those tests fail immediately.
library;

import 'package:freezed_annotation/freezed_annotation.dart';

part 'analysis_dtos.freezed.dart';
part 'analysis_dtos.g.dart';

/// Request body for `POST /v1/analyze`.
///
/// `data-model.md` §1.7: `text` 1–5000 and not whitespace-only;
/// `requestId` a UUIDv4; `localeHint` the app language code (FR-29), which the
/// answer is written in (Feature 010), default `he`; `clientVersion` semver.
@Freezed(toStringOverride: false)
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
@Freezed(toStringOverride: false)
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
@Freezed(toStringOverride: false)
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
@Freezed(toStringOverride: false)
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
// Suppressed too, so the rule for this file is uniform and auditable: NO DTO
// here generates a `toString`. The envelope carries no text itself, but a
// field added later would otherwise start printing.
@Freezed(toStringOverride: false)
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
@Freezed(toStringOverride: false)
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
