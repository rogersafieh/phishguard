/// HTTP client for the AI-free link check (FR-24).
///
/// Reuses the single configured [Dio] instance from the analysis layer, so the
/// base URL, the timeouts and — importantly — the privacy log interceptor are
/// shared. That interceptor logs only `requestId`, `status` and `duration_ms`,
/// never the URL being checked (NFR-07).
///
/// The client talks ONLY to the project-owned proxy. It never contacts an AI
/// provider, a reputation service, or the address being checked (Constitution,
/// "Network boundary" and "No network access to a checked URL, ever").
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart' show dioProvider;
import 'package:phishguard/data/analysis/analysis_dtos.dart';

/// Endpoint path, joined onto the configured base URL.
const String _checkUrlPath = '/v1/check-url';

/// Upper bound on the text a link check will submit.
///
/// Mirrors the server's `MAX_CHECK_URL_TEXT_LENGTH`. Enforced client-side too
/// so an over-long paste is refused before it is transmitted rather than
/// after — the server would reject it anyway, and sending it first would mean
/// uploading something we already know is invalid.
const int kMaxLinkCheckTextLength = 2048;

/// Thin client over [Dio] for `/v1/check-url`.
class UrlCheckApi {
  /// Creates a [UrlCheckApi] over the given Dio instance.
  const UrlCheckApi(this._dio);

  final Dio _dio;

  /// POSTs [body] to `/v1/check-url` and returns the decoded JSON map.
  ///
  /// Throws an [AppError] variant on any failure.
  Future<Map<String, dynamic>> check({
    required Map<String, dynamic> body,
    required String installToken,
    required String clientVersion,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _checkUrlPath,
        data: body,
        cancelToken: cancelToken,
        options: Options(
          headers: <String, String>{
            'X-Install-Token': installToken,
            'X-Client-Version': clientVersion,
          },
        ),
      );
      final data = response.data;
      if (data == null) {
        throw const SchemaInvalidError();
      }
      return data;
    } on DioException catch (error) {
      throw _mapError(error);
    }
  }

  AppError _mapError(DioException error) {
    if (CancelToken.isCancel(error)) {
      return const CancelledError();
    }
    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.transformTimeout =>
        const TimeoutError(),
      DioExceptionType.connectionError ||
      DioExceptionType.badCertificate =>
        const NetworkError(),
      DioExceptionType.cancel => const CancelledError(),
      DioExceptionType.badResponse ||
      DioExceptionType.unknown =>
        _mapByEnvelope(error),
    };
  }

  AppError _mapByEnvelope(DioException error) {
    final envelope = _envelopeOf(error);
    return switch (envelope?.code) {
      'BAD_REQUEST' => const BadRequestError(),
      'UNAUTHORIZED' => const UnauthorizedError(),
      'RATE_LIMITED' => RateLimitedError(
          retryAfter: envelope?.retryAfterMs == null
              ? null
              : Duration(milliseconds: envelope!.retryAfterMs!),
        ),
      'SCHEMA_INVALID' => const SchemaInvalidError(),
      'CANCELLED' => const CancelledError(),
      // NOT_CONFIGURED should be unreachable here: this endpoint needs no
      // provider secret, which is the whole point of FR-24. Mapped anyway
      // rather than guessed at, so a misconfigured deployment produces an
      // honest, specific failure instead of a generic one.
      'NOT_CONFIGURED' => const NotConfiguredError(),
      'UPSTREAM_TIMEOUT' => const TimeoutError(),
      'UPSTREAM_ERROR' => const UpstreamError(),
      _ => const InternalError(),
    };
  }

  ErrorBodyDto? _envelopeOf(DioException error) {
    final data = error.response?.data;
    if (data is Map<String, dynamic>) {
      try {
        return ErrorEnvelopeDto.fromJson(data).error;
      } on Object {
        return null;
      }
    }
    return null;
  }
}

/// Provides the [UrlCheckApi] client.
final urlCheckApiProvider = Provider<UrlCheckApi>(
  (ref) => UrlCheckApi(ref.watch(dioProvider)),
);
