// Feature 010, T1013: a build without a server address refuses every request
// before anything is sent, and says "not configured", not "no connection".

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/urlcheck/url_check_api.dart';

/// Records every request that would reach the network.
final class RecordingAdapter implements HttpClientAdapter {
  int calls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    return ResponseBody.fromString('{}', 200);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late RecordingAdapter adapter;
  late Dio dio;

  setUp(() {
    adapter = RecordingAdapter();
    dio = Dio()
      ..httpClientAdapter = adapter
      ..interceptors.add(const NotConfiguredInterceptor());
  });

  test('the AI check is refused as not configured, and nothing is sent', () {
    expect(
      AnalysisApi(dio).analyze(
        body: <String, dynamic>{'requestId': 'r', 'text': 'secret text'},
        installToken: 't',
        clientVersion: '1.0.0',
      ),
      throwsA(isA<NotConfiguredError>()),
    );
    expect(adapter.calls, 0);
  });

  test('the link check is refused as not configured, and nothing is sent', () {
    expect(
      UrlCheckApi(dio).check(
        body: <String, dynamic>{'requestId': 'r', 'text': 'https://a.example'},
        installToken: 't',
        clientVersion: '1.0.0',
      ),
      throwsA(isA<NotConfiguredError>()),
    );
    expect(adapter.calls, 0);
  });
}
