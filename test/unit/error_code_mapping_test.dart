// Regression: every error `code` the proxy can emit maps to the AppError
// variant `contracts/errors.md` specifies.
//
// WHY THIS EXISTS
// ---------------
// `UPSTREAM_ERROR` was documented in the contract as `failed(UpstreamError)`
// and simply never implemented, so it fell through the mapping's `_` arm to
// `InternalError`. The visible effect was a real misdiagnosis: a locally-run
// Worker with no Anthropic key returned 502 UPSTREAM_ERROR and the app said
// "something failed on the service side", which sent the reader looking for a
// server bug that did not exist.
//
// The contract is the source of truth, so this walks it code by code.

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';

void main() {
  /// Builds the DioException a non-2xx envelope response produces.
  DioException envelope(String code, {int status = 502, int? retryAfterMs}) {
    final body = <String, dynamic>{
      'error': <String, dynamic>{
        'code': code,
        'message': 'static server message',
        'requestId': '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f',
        'retryAfterMs': ?retryAfterMs,
      },
    };
    final options = RequestOptions(path: '/v1/analyze');
    return DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response<Map<String, dynamic>>(
        requestOptions: options,
        statusCode: status,
        data: body,
      ),
    );
  }

  /// Runs a response carrying [code] through the real client and returns the
  /// AppError it produced.
  Future<AppError> errorFor(String code, {int status = 502}) async {
    final dio = Dio()
      ..httpClientAdapter = _ThrowingAdapter(envelope(code, status: status));
    try {
      await AnalysisApi(dio).analyze(
        body: <String, dynamic>{'requestId': 'r', 'text': 't'},
        installToken: 'a' * 40,
        clientVersion: '1.0.0+1',
      );
      fail('expected $code to throw');
    } on AppError catch (error) {
      return error;
    }
  }

  group('contract codes map to the documented variants', () {
    final expected = <String, Type>{
      'BAD_REQUEST': BadRequestError,
      'UNAUTHORIZED': UnauthorizedError,
      'RATE_LIMITED': RateLimitedError,
      'UPSTREAM_TIMEOUT': TimeoutError,
      'REQUEST_TIMEOUT': TimeoutError,
      'UPSTREAM_ERROR': UpstreamError,
      'SCHEMA_INVALID': SchemaInvalidError,
      'CANCELLED': CancelledError,
      'NOT_CONFIGURED': NotConfiguredError,
      'INTERNAL': InternalError,
    };

    for (final entry in expected.entries) {
      test('${entry.key} → ${entry.value}', () async {
        expect(await errorFor(entry.key), isA<AppError>());
        expect((await errorFor(entry.key)).runtimeType, entry.value);
      });
    }
  });

  group('the two codes this change fixed', () {
    test('UPSTREAM_ERROR is no longer swallowed as InternalError', () async {
      final error = await errorFor('UPSTREAM_ERROR');
      expect(error, isA<UpstreamError>());
      expect(error, isNot(isA<InternalError>()));
    });

    test('NOT_CONFIGURED (503) is distinct from an internal failure', () async {
      final error = await errorFor('NOT_CONFIGURED', status: 503);
      expect(error, isA<NotConfiguredError>());
      expect(error, isNot(isA<InternalError>()));
    });
  });

  group('unrecognised and malformed responses still fail closed', () {
    test('an unknown future code becomes InternalError', () async {
      expect(await errorFor('SOME_FUTURE_CODE'), isA<InternalError>());
    });

    test('an envelope-less error body becomes InternalError', () async {
      final options = RequestOptions(path: '/v1/analyze');
      final dio = Dio()
        ..httpClientAdapter = _ThrowingAdapter(
          DioException(
            requestOptions: options,
            type: DioExceptionType.badResponse,
            response: Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 500,
              data: <String, dynamic>{'oops': true},
            ),
          ),
        );

      await expectLater(
        AnalysisApi(dio).analyze(
          body: <String, dynamic>{'requestId': 'r', 'text': 't'},
          installToken: 'a' * 40,
          clientVersion: '1.0.0+1',
        ),
        throwsA(isA<InternalError>()),
      );
    });
  });

  group('transport failures are still distinguished from server failures', () {
    // The distinction that made the original misdiagnosis possible to spot:
    // an unreachable service must NOT look like a service-side fault.
    Future<void> expectType(DioExceptionType type, Matcher matcher) async {
      final options = RequestOptions(path: '/v1/analyze');
      final dio = Dio()
        ..httpClientAdapter = _ThrowingAdapter(
          DioException(requestOptions: options, type: type),
        );

      await expectLater(
        AnalysisApi(dio).analyze(
          body: <String, dynamic>{'requestId': 'r', 'text': 't'},
          installToken: 'a' * 40,
          clientVersion: '1.0.0+1',
        ),
        throwsA(matcher),
      );
    }

    test('connectionError → NetworkError, not a server fault', () async {
      await expectType(DioExceptionType.connectionError, isA<NetworkError>());
    });

    test('connectionTimeout → TimeoutError', () async {
      await expectType(DioExceptionType.connectionTimeout, isA<TimeoutError>());
    });

    test('receiveTimeout → TimeoutError', () async {
      await expectType(DioExceptionType.receiveTimeout, isA<TimeoutError>());
    });
  });

  test('RATE_LIMITED still carries its retry hint', () async {
    final dio = Dio()
      ..httpClientAdapter = _ThrowingAdapter(
        envelope('RATE_LIMITED', status: 429, retryAfterMs: 420000),
      );

    try {
      await AnalysisApi(dio).analyze(
        body: <String, dynamic>{'requestId': 'r', 'text': 't'},
        installToken: 'a' * 40,
        clientVersion: '1.0.0+1',
      );
      fail('expected a throw');
    } on RateLimitedError catch (error) {
      expect(error.retryAfter, const Duration(minutes: 7));
    }
  });
}

/// An adapter that fails every request with a fixed [DioException].
class _ThrowingAdapter implements HttpClientAdapter {
  _ThrowingAdapter(this.error);

  final DioException error;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      throw error;
}
