// T113: AnalysisService is single-flight, drops late responses after cancel,
// and a superseding start discards the prior attempt's late response
// (FR-009; analyze contract M2). Also covers single-use consent: a reused
// ConsentDecision cannot start a second upload (FR-003; Constitution II).
// Complements the happy/schema paths in T066.

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';

/// Controllable fake: each `analyze` call parks on its own completer so the
/// test resolves responses at a chosen moment (after cancel / supersession).
class FakeAnalysisApi implements AnalysisApi {
  final List<Completer<Map<String, dynamic>>> calls =
      <Completer<Map<String, dynamic>>>[];

  @override
  Future<Map<String, dynamic>> analyze({
    required Map<String, dynamic> body,
    required String installToken,
    required String clientVersion,
    CancelToken? cancelToken,
  }) {
    final completer = Completer<Map<String, dynamic>>();
    calls.add(completer);
    return completer.future;
  }
}

/// A schema-valid success payload for [requestId].
Map<String, dynamic> _validReport(String requestId) => <String, dynamic>{
      'requestId': requestId,
      'riskLevel': 'low',
      'reasons': <Map<String, dynamic>>[
        <String, dynamic>{'category': 'neutral', 'text': 'ללא סימנים מובהקים'},
      ],
      'recommendedActions': <String>['המשיכו בזהירות'],
      'limitations': <String>[],
      'urlFindings': <Map<String, dynamic>>[],
      'modelVersion': 'test-model',
      'policyVersion': 'test-policy',
      'analyzedAt': '2026-01-01T00:00:00.000Z',
    };

/// Flushes pending microtasks (install-token read + analyze dispatch/settle).
Future<void> _drain() => Future<void>.delayed(Duration.zero);

void main() {
  late ProviderContainer container;
  late FakeAnalysisApi api;

  setUp(() {
    api = FakeAnalysisApi();
    container = ProviderContainer(
      overrides: [
        installTokenProvider.overrideWith((ref) async => 'tok'),
        analysisApiProvider.overrideWithValue(api),
      ],
    );
  });

  tearDown(() => container.dispose());

  AnalysisService service() =>
      container.read(analysisServiceProvider.notifier);
  AnalysisAttempt current() => container.read(analysisServiceProvider);

  test('single-flight: a second start while pending is a no-op', () async {
    final first = ConsentDecision.create(snapshotText: 'first');
    final second = ConsentDecision.create(snapshotText: 'second');

    unawaited(service().start(first));

    // The pending state is set synchronously, before the first await.
    expect(current().isPending, isTrue);
    expect(current().requestId, first.requestId);

    // The second start lands while the first is still pending → ignored.
    unawaited(service().start(second));
    await _drain();

    expect(api.calls, hasLength(1));
    expect(current().requestId, first.requestId);
    expect(current().isPending, isTrue);
  });

  test('a late success after cancel() is dropped (stays cancelled)', () async {
    final decision = ConsentDecision.create(snapshotText: 'text');

    unawaited(service().start(decision));
    await _drain();
    expect(api.calls, hasLength(1));

    service().cancel();
    expect(current().state, isA<CancelledState>());

    // The in-flight request resolves LATE with a valid report.
    api.calls.first.complete(_validReport(decision.requestId));
    await _drain();

    // It must NOT overwrite the cancelled state with a report.
    expect(current().state, isA<CancelledState>());
    expect(current().requestId, decision.requestId);
  });

  test("a superseding start drops the prior attempt's late response", () async {
    final first = ConsentDecision.create(snapshotText: 'first');
    final second = ConsentDecision.create(snapshotText: 'second');

    unawaited(service().start(first));
    await _drain();
    service().cancel();

    // A new attempt supersedes the cancelled one.
    unawaited(service().start(second));
    await _drain();
    expect(current().requestId, second.requestId);
    expect(current().isPending, isTrue);
    expect(api.calls, hasLength(2));

    // The FIRST (superseded) request resolves late → must be dropped.
    api.calls[0].complete(_validReport(first.requestId));
    await _drain();
    expect(current().requestId, second.requestId);
    expect(current().isPending, isTrue);

    // The SECOND (current) request resolves → becomes the report.
    api.calls[1].complete(_validReport(second.requestId));
    await _drain();
    expect(current().state, isA<DoneState>());
    expect(current().requestId, second.requestId);
  });

  group('single-use consent (a reused decision cannot upload again)', () {
    test('reuse after a successful report starts no second request', () async {
      final decision = ConsentDecision.create(snapshotText: 'text');

      unawaited(service().start(decision));
      await _drain();
      api.calls.first.complete(_validReport(decision.requestId));
      await _drain();
      expect(current().state, isA<DoneState>());
      expect(api.calls, hasLength(1));

      // Reusing the SAME (now consumed) decision must NOT hit the network.
      await service().start(decision);
      await _drain();
      expect(api.calls, hasLength(1));
      expect(current().state, isA<DoneState>());
    });

    test('reuse after cancellation starts no second request', () async {
      final decision = ConsentDecision.create(snapshotText: 'text');

      unawaited(service().start(decision));
      await _drain();
      service().cancel();
      expect(current().state, isA<CancelledState>());

      await service().start(decision);
      await _drain();
      expect(api.calls, hasLength(1));
      expect(current().state, isA<CancelledState>());
    });

    test('reuse after a failure starts no second request', () async {
      final decision = ConsentDecision.create(snapshotText: 'text');

      unawaited(service().start(decision));
      await _drain();
      api.calls.first.completeError(const NetworkError());
      await _drain();
      expect(current().state, isA<FailedState>());
      expect(api.calls, hasLength(1));

      await service().start(decision);
      await _drain();
      expect(api.calls, hasLength(1));
      expect(current().state, isA<FailedState>());
    });

    test('a FRESH decision after a terminal state does start a new request',
        () async {
      final first = ConsentDecision.create(snapshotText: 'text');

      unawaited(service().start(first));
      await _drain();
      api.calls.first.completeError(const NetworkError());
      await _drain();
      expect(current().state, isA<FailedState>());
      expect(api.calls, hasLength(1));

      // A new, explicit confirmation mints a fresh decision → retry allowed.
      final retry = ConsentDecision.create(snapshotText: 'text');
      unawaited(service().start(retry));
      await _drain();
      expect(api.calls, hasLength(2));
      expect(current().requestId, retry.requestId);
      expect(current().isPending, isTrue);
    });
  });
}
