// T115: the privacy log interceptor must emit ONLY requestId, status, and
// duration_ms — never bodies, pasted text, full URLs, querystrings, install
// tokens, or header values (NFR-07, Constitution VI).

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';

/// Captures the error the interceptor forwards instead of letting the base
/// handler complete its future with an error (which, with no listener, would
/// surface as an unhandled async error). Overriding `next` keeps the test
/// deterministic and lets it positively assert the error was forwarded, not
/// swallowed — so a real failure cannot hide behind a catch-all zone.
class _RecordingErrorHandler extends ErrorInterceptorHandler {
  DioException? forwarded;

  @override
  void next(DioException err) => forwarded = err;
}

/// Values that must never appear in a log line, planted across every part of
/// the request/response that the interceptor can see.
const List<String> _secrets = <String>[
  'PASTED SECRET TEXT', // request body (pasted message)
  'RESPONSE SECRET BODY', // response body
  'SECRET QUERY VALUE', // querystring
  'INSTALL-TOKEN-XYZ', // install token header
  'CLIENT-VERSION-9.9.9', // other header value
  'api.secret-host.example', // host / full URL
  '/v1/analyze', // path
];

RequestOptions _loadedRequest() => RequestOptions(
      path: '/v1/analyze',
      baseUrl: 'https://api.secret-host.example',
      queryParameters: <String, dynamic>{'trace': 'SECRET QUERY VALUE'},
      data: <String, dynamic>{
        'requestId': 'req-123',
        'text': 'PASTED SECRET TEXT',
      },
      headers: <String, dynamic>{
        'X-Install-Token': 'INSTALL-TOKEN-XYZ',
        'X-Client-Version': 'CLIENT-VERSION-9.9.9',
      },
    );

void _expectSafe(String line, {required String status}) {
  expect(line, contains('requestId=req-123'));
  expect(line, contains('status=$status'));
  expect(line, contains('duration_ms='));
  for (final secret in _secrets) {
    expect(line, isNot(contains(secret)), reason: 'log leaked: $secret');
  }
}

void main() {
  test('a successful response logs only safe metadata', () {
    final logs = <String>[];
    final interceptor = PrivacyLogInterceptor(sink: logs.add);
    final options = _loadedRequest();

    interceptor
      ..onRequest(options, RequestInterceptorHandler())
      ..onResponse(
        Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <String, dynamic>{
            'riskLevel': 'low',
            'leak': 'RESPONSE SECRET BODY',
          },
        ),
        ResponseInterceptorHandler(),
      );

    expect(logs, hasLength(1));
    _expectSafe(logs.single, status: '200');
  });

  test('an error response logs only safe metadata', () {
    final logs = <String>[];
    final interceptor = PrivacyLogInterceptor(sink: logs.add);
    final options = _loadedRequest();
    final handler = _RecordingErrorHandler();
    final error = DioException(
      requestOptions: options,
      type: DioExceptionType.badResponse,
      response: Response<Map<String, dynamic>>(
        requestOptions: options,
        statusCode: 429,
        data: <String, dynamic>{
          'error': <String, dynamic>{'message': 'RESPONSE SECRET BODY'},
        },
      ),
    );

    interceptor
      ..onRequest(options, RequestInterceptorHandler())
      ..onError(error, handler);

    // The interceptor must forward the error unchanged (not swallow it) …
    expect(handler.forwarded, same(error));
    // … and must have logged exactly one safe line for it.
    expect(logs, hasLength(1));
    _expectSafe(logs.single, status: '429');
  });
}
