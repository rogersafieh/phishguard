/// Low-level HTTP client for the analysis proxy.
///
/// Owns the single configured [Dio] instance and maps transport outcomes to
/// [AppError]s. Its logging interceptor records ONLY `requestId`, `status`,
/// and `duration_ms` — never request/response bodies, never full URLs
/// (NFR-07, Constitution VI).
library;

import 'dart:developer' as developer;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phishguard/core/env/env.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_dtos.dart';

/// Overall client-side request budget: the server caps work at 30 s; the extra
/// 5 s is slack for connection setup and response transfer.
const Duration _requestTimeout = Duration(seconds: 35);

/// Analyze endpoint path (joined onto the configured base URL).
const String _analyzePath = '/v1/analyze';

/// Thin client over [Dio] for the analyze endpoint.
class AnalysisApi {
  /// Creates an [AnalysisApi] over the given Dio instance.
  const AnalysisApi(this._dio);

  final Dio _dio;

  /// POSTs [body] to `/v1/analyze` and returns the decoded JSON map.
  ///
  /// Throws an [AppError] variant on any failure. [cancelToken] cancels the
  /// in-flight request (closing the connection, which the server propagates
  /// to the upstream model — see FR-009).
  Future<Map<String, dynamic>> analyze({
    required Map<String, dynamic> body,
    required String installToken,
    required String clientVersion,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _analyzePath,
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
    final code = _codeOf(error);
    return switch (code) {
      'BAD_REQUEST' => const BadRequestError(),
      'UNAUTHORIZED' => const UnauthorizedError(),
      'RATE_LIMITED' => RateLimitedError(retryAfter: _retryAfterOf(error)),
      'UPSTREAM_TIMEOUT' => const TimeoutError(),
      'REQUEST_TIMEOUT' => const TimeoutError(),
      'UPSTREAM_ERROR' => const UpstreamError(),
      'SCHEMA_INVALID' => const SchemaInvalidError(),
      'CANCELLED' => const CancelledError(),
      'NOT_CONFIGURED' => const NotConfiguredError(),
      // Any code we do not recognise — including a future one — is treated as
      // an internal failure rather than guessed at.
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

  String? _codeOf(DioException error) => _envelopeOf(error)?.code;

  Duration? _retryAfterOf(DioException error) {
    final ms = _envelopeOf(error)?.retryAfterMs;
    return ms == null ? null : Duration(milliseconds: ms);
  }
}

/// Receives a single formatted, privacy-safe log line.
///
/// Injected only so tests can capture output; production writes to
/// `dart:developer` log.
typedef AnalysisLogSink = void Function(String message);

/// Interceptor that logs only non-sensitive metadata about each request.
///
/// It emits exactly one line per request outcome containing only `requestId`,
/// `status`, and `duration_ms` — never bodies, headers, install tokens, or
/// full URLs (NFR-07, Constitution VI). Public and `@visibleForTesting` so the
/// privacy guarantee can be asserted directly by injecting a capturing sink.
@visibleForTesting
class PrivacyLogInterceptor extends Interceptor {
  /// Creates the interceptor. [sink] defaults to the `dart:developer` log
  /// under the `analysis_api` name; tests pass a capturing sink instead.
  PrivacyLogInterceptor({AnalysisLogSink? sink}) : _sink = sink ?? _defaultSink;

  static const String _startKey = 'started_at_ms';

  final AnalysisLogSink _sink;

  static void _defaultSink(String message) =>
      developer.log(message, name: 'analysis_api');

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) {
    options.extra[_startKey] = DateTime.now().millisecondsSinceEpoch;
    handler.next(options);
  }

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _log(response.requestOptions, response.statusCode);
    handler.next(response);
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) {
    _log(err.requestOptions, err.response?.statusCode);
    handler.next(err);
  }

  void _log(RequestOptions options, int? status) {
    final start = options.extra[_startKey];
    final durationMs = start is int
        ? DateTime.now().millisecondsSinceEpoch - start
        : -1;
    final requestId = _requestIdOf(options);
    _sink(
      'requestId=$requestId status=${status ?? '-'} '
      'duration_ms=$durationMs',
    );
  }

  String _requestIdOf(RequestOptions options) {
    final data = options.data;
    if (data is Map && data['requestId'] is String) {
      return data['requestId'] as String;
    }
    return '-';
  }
}

/// Refuses every request, before anything is sent, when the build has no
/// server address (Feature 010, T1013).
///
/// Without it a build made without `--dart-define=API_BASE_URL=...` sent a
/// relative request that failed as a connection error, and the user read "no
/// connection" when the truth is "this build has no service". The refusal is
/// the server's own NOT_CONFIGURED envelope, so it maps to
/// [NotConfiguredError] and reaches the same screens and words as a server
/// that has no AI key.
@visibleForTesting
class NotConfiguredInterceptor extends Interceptor {
  /// Creates the interceptor.
  const NotConfiguredInterceptor();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final data = options.data;
    final requestId =
        data is Map && data['requestId'] is String ? data['requestId'] : '-';
    handler.reject(
      DioException(
        requestOptions: options,
        type: DioExceptionType.badResponse,
        response: Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 503,
          data: <String, dynamic>{
            'error': <String, dynamic>{
              'code': 'NOT_CONFIGURED',
              'message': 'This build has no server address.',
              'requestId': requestId,
            },
          },
        ),
      ),
    );
  }
}

/// Provides the single configured [Dio] instance.
final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      connectTimeout: _requestTimeout,
      sendTimeout: _requestTimeout,
      receiveTimeout: _requestTimeout,
    ),
  )..interceptors.add(PrivacyLogInterceptor());
  // Injected at build time via --dart-define; empty in unconfigured runs.
  dio.options.baseUrl = Env.apiBaseUrl;
  if (!Env.isConfigured) {
    dio.interceptors.add(const NotConfiguredInterceptor());
  }
  ref.onDispose(dio.close);
  return dio;
});

/// Provides the [AnalysisApi] client.
final analysisApiProvider = Provider<AnalysisApi>(
  (ref) => AnalysisApi(ref.watch(dioProvider)),
);
