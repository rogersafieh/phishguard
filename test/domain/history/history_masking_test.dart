import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/domain/history/history_masking.dart';
import 'package:phishguard/domain/history/saved_report.dart';

void main() {
  group('maskForHistory', () {
    test('masks full URLs and www addresses', () {
      expect(
        maskForHistory('Go to https://paypa1.com/login?x=1 now'),
        'Go to $kLinkPlaceholder now',
      );
      expect(
        maskForHistory('visit www.bank-leumi.secure.xyz today'),
        'visit $kLinkPlaceholder today',
      );
    });

    test('masks bare hostnames, with or without a path', () {
      expect(maskForHistory('myuniversity.edu/renewal'), kLinkPlaceholder);
      expect(
        maskForHistory('הקישור israelpost-delivery.top חשוד'),
        'הקישור $kLinkPlaceholder חשוד',
      );
    });

    test('masks emails including the domain', () {
      final out = maskForHistory('write to israel@example.com please');
      expect(out, isNot(contains('israel')));
      expect(out, isNot(contains('example.com')));
      expect(out, contains('***@***'));
    });

    test('masks phone numbers and digit runs', () {
      final out = maskForHistory('call 050-1234567 or id 123456789');
      expect(out, isNot(contains('1234567')));
      expect(out, isNot(contains('123456789')));
    });

    test('leaves ordinary Hebrew and English words alone', () {
      const text = 'ההודעה דורשת פעולה דחופה. The sender pressures you.';
      expect(maskForHistory(text), text);
    });
  });

  group('savedReportFromRiskReport', () {
    final report = RiskReport(
      requestId: 'req-1',
      riskLevel: RiskLevel.high,
      reasons: const <RiskReason>[
        RiskReason(
          category: 'urgency',
          text: 'The link paypa1.com imitates PayPal',
          evidenceSnippet: 'pay at https://paypa1.com/x within 24h, ref 98765',
        ),
      ],
      recommendedActions: const <String>['Call 03-1234567 to verify'],
      limitations: const <String>['Shortened link'],
      urlFindings: const <UrlFinding>[
        UrlFinding(host: 'paypa1.com', flags: <String>['look_alike_domain']),
        UrlFinding(host: 'bit.ly', flags: <String>['shortened']),
      ],
      modelVersion: 'm1',
      policyVersion: 'p1',
      analyzedAt: DateTime(2026, 12, 16, 10),
    );

    test('keeps the outcome, drops hostnames and the request id', () {
      final saved = savedReportFromRiskReport(
        report,
        InputKind.shared,
        id: 'id-1',
      );
      final stored = saved.toJson().toString();

      expect(saved.riskLevel, RiskLevel.high);
      expect(saved.inputKind, InputKind.shared);
      expect(saved.checkedAt, DateTime(2026, 12, 16, 10));
      expect(saved.linkSignals, <String>['look_alike_domain', 'shortened']);
      expect(stored, isNot(contains('paypa1')));
      expect(stored, isNot(contains('bit.ly')));
      expect(stored, isNot(contains('req-1')));
      expect(stored, isNot(contains('1234567')));
      expect(stored, isNot(contains('98765')));
    });

    test('survives a JSON round trip', () {
      final saved = savedReportFromRiskReport(
        report,
        InputKind.pasted,
        id: 'id-1',
      );
      final back = SavedReport.fromJson(saved.toJson());
      expect(back.toJson(), saved.toJson());
    });
  });
}
