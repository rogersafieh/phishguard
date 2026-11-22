// T066: AnalysisService state transitions, driven through a fake API.
// No network, no API key. Complements T113 (cancellation / late responses).

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/analysis_api.dart';
import 'package:phishguard/data/analysis/install_token.dart';
import 'package:phishguard/domain/analysis/analysis_attempt.dart';
import 'package:phishguard/domain/analysis/analysis_service.dart';
import 'package:phishguard/domain/analysis/consent_decision.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';

import '../support/harness.dart';

void main() {
  late FakeAnalysisApi api;
  late ProviderContainer container;

  ProviderContainer build(FakeAnalysisApi fake) {
    return ProviderContainer(
      overrides: <Override>[
        analysisApiProvider.overrideWithValue(fake),
        installTokenProvider.overrideWith((ref) async => 'a' * 40),
      ],
    );
  }

  setUp(() {
    api = FakeAnalysisApi();
    container = build(api);
  });

  tearDown(() => container.dispose());

  AnalysisService service() =>
      container.read(analysisServiceProvider.notifier);

  AnalysisAttempt attempt() => container.read(analysisServiceProvider);

  test('starts idle with no request id', () {
    expect(attempt().state, isA<IdleState>());
    expect(attempt().requestId, isEmpty);
    expect(api.sentBodies, isEmpty);
  });

  test('start moves to pending and uses the consent requestId', () async {
    final decision = ConsentDecision.create(snapshotText: 'הודעה חשודה');
    final pending = service().start(decision);

    expect(attempt().state, isA<PendingState>());
    expect(attempt().requestId, decision.requestId);
    expect(attempt().isPending, isTrue);

    await pending;
  });

  test('a successful response transitions to done(report)', () async {
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));

    final state = attempt().state;
    expect(state, isA<DoneState>());
    expect((state as DoneState).report.riskLevel, RiskLevel.high);
    expect(attempt().endedAt, isNotNull);
  });

  test('uploads exactly the consented snapshot text', () async {
    const consented = 'זה הטקסט שאושר לשליחה';
    await service().start(ConsentDecision.create(snapshotText: consented));

    expect(api.sentTexts, <String>[consented]);
  });

  test('a schema-invalid response transitions to failed(SchemaInvalid)',
      () async {
    // NFR-12: a surprising payload must never become a report.
    api.response = validReportJson()..['riskLevel'] = 'certain';
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));

    final state = attempt().state;
    expect(state, isA<FailedState>());
    expect((state as FailedState).error, isA<SchemaInvalidError>());
  });

  test('a response carrying a probability field also fails', () async {
    api.response = validReportJson()..['probability'] = 0.97;
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));

    expect(attempt().state, isA<FailedState>());
  });

  test('a network failure transitions to failed(NetworkError)', () async {
    api.error = const NetworkError();
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));

    final state = attempt().state;
    expect(state, isA<FailedState>());
    expect((state as FailedState).error, isA<NetworkError>());
  });

  test('a rate-limit failure preserves the retry-after hint', () async {
    api.error = const RateLimitedError(retryAfter: Duration(minutes: 7));
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));

    final error = (attempt().state as FailedState).error;
    expect(error, isA<RateLimitedError>());
    expect((error as RateLimitedError).retryAfter, const Duration(minutes: 7));
  });

  test('an unknown result reaches the UI as a report, not a failure',
      () async {
    // FR-007: `unknown` is a successful analysis. It must land in DoneState so
    // the screen offers "edit input and analyse again", never a retry.
    api.response = validReportJson(riskLevel: 'unknown');
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));

    final state = attempt().state;
    expect(state, isA<DoneState>());
    expect((state as DoneState).report.riskLevel, RiskLevel.unknown);
  });

  test('a consumed decision cannot start a second upload', () async {
    final decision = ConsentDecision.create(snapshotText: 'הודעה');
    await service().start(decision);
    service().reset();

    await service().start(decision);

    // Still exactly one upload: a retry needs fresh consent (FR-003, M2).
    expect(api.sentBodies, hasLength(1));
    expect(attempt().state, isA<IdleState>());
  });

  test('reset returns a terminal attempt to idle', () async {
    await service().start(ConsentDecision.create(snapshotText: 'הודעה'));
    expect(attempt().state, isA<DoneState>());

    service().reset();
    expect(attempt().state, isA<IdleState>());
    expect(attempt().requestId, isEmpty);
  });
}
