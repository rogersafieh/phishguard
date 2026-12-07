// T714: FR-27-08. Every step rests on evidence the summary shows; independent
// verification is always first; nothing implies safety (research R7).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/data/urlcheck/url_check_dtos.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/features/evidence/evidence_adapters.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/features/evidence/recommendations.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/harness.dart';

UrlCheckResult linkWith(
  List<Map<String, dynamic>> findings, {
  String domain = 'example.com',
  String scheme = 'https',
}) {
  return urlCheckResultFromJson(
    validCheckUrlJson(
      urls: <Map<String, dynamic>>[
        <String, dynamic>{
          'index': 0,
          'host': domain,
          'registrableDomain': domain,
          'publicSuffix': 'com',
          'scheme': scheme,
          'hadExplicitScheme': true,
          'findings': findings,
        },
      ],
    ),
  );
}

void main() {
  final AppLocalizations en = AppLocalizationsEn();

  for (final MapEntry(key: lang, value: l10n) in <String, AppLocalizations>{
    'he': he,
    'en': en,
  }.entries) {
    group('[$lang]', () {
      List<String> texts(List<Recommendation> recs) =>
          recs.map((r) => r.text).toList();

      test('verification is first, even with no evidence at all', () {
        final recs = recommendationsFor(l10n);
        expect(recs.first.text, l10n.evidenceRecVerify);
        expect(recs.first.basis, <String>[l10n.evidenceBasisAlways]);
        expect(texts(recs), contains(l10n.evidenceRecNothingFound));
      });

      test('every recommendation names its basis', () {
        final recs = recommendationsFor(
          l10n,
          ai: buildReport(),
          link: linkWith(<Map<String, dynamic>>[
            checkFinding(kind: 'suspicious_indicator', code: 'shortened_link'),
          ]),
        );
        for (final rec in recs) {
          expect(rec.basis, isNotEmpty);
          expect(rec.basis.every((b) => b.trim().isNotEmpty), isTrue);
        }
      });

      test('a link indicator gives "don\'t open", based on the count', () {
        final recs = recommendationsFor(
          l10n,
          link: linkWith(<Map<String, dynamic>>[
            checkFinding(
              kind: 'suspicious_indicator',
              code: 'embedded_domain_in_subdomain',
            ),
          ]),
        );
        final rec = recs.firstWhere((r) => r.text == l10n.evidenceRecDontOpen);
        expect(rec.basis, <String>[l10n.evidenceBasisLinkIndicators(1)]);
        expect(texts(recs), isNot(contains(l10n.evidenceRecNothingFound)));
      });

      test(
        'an AI high or medium level gives "don\'t open" when a link exists',
        () {
          for (final level in <RiskLevel>[RiskLevel.high, RiskLevel.medium]) {
            final recs = recommendationsFor(
              l10n,
              ai: buildReport(riskLevel: level, reasons: const <RiskReason>[]),
              link: linkWith(const <Map<String, dynamic>>[]),
            );
            final rec = recs.firstWhere(
              (r) => r.text == l10n.evidenceRecDontOpen,
            );
            expect(rec.basis.single, startsWith(l10n.evidenceBasisAiLevel('')));
          }
        },
      );

      test('no link anywhere means no "don\'t open"', () {
        final recs = recommendationsFor(
          l10n,
          ai: buildReport(reasons: const <RiskReason>[]),
        );
        expect(texts(recs), isNot(contains(l10n.evidenceRecDontOpen)));
      });

      test('a shortened link and an insecure scheme each have a step', () {
        final recs = recommendationsFor(
          l10n,
          link: linkWith(<Map<String, dynamic>>[
            checkFinding(kind: 'observation', code: 'shortened_link'),
            checkFinding(kind: 'observation', code: 'insecure_scheme'),
          ]),
        );
        expect(
          recs.firstWhere((r) => r.text == l10n.evidenceRecShortened).basis,
          <String>[l10n.evidenceBasisLinkShortened],
        );
        expect(
          recs.firstWhere((r) => r.text == l10n.evidenceRecInsecure).basis,
          <String>[l10n.evidenceBasisLinkInsecure],
        );
      });

      test('the registered domain is named, isolated', () {
        final recs = recommendationsFor(
          l10n,
          link: linkWith(const <Map<String, dynamic>>[], domain: 'evil.ru'),
        );
        final rec = recs.firstWhere(
          (r) =>
              r.text == l10n.evidenceRecRealDomain(bidiIsolateHost('evil.ru')),
        );
        expect(rec.basis, <String>[l10n.evidenceBasisLinkDomain]);
      });

      test('AI reasons map to their steps, under the name of the AI', () {
        final recs = recommendationsFor(
          l10n,
          ai: buildReport(
            riskLevel: RiskLevel.low,
            reasons: const <RiskReason>[
              RiskReason(category: 'credential_request', text: 'a'),
              RiskReason(category: 'payment_request', text: 'b'),
              RiskReason(category: 'urgency', text: 'c'),
            ],
            recommendedActions: const <String>['advice from the model'],
          ),
        );
        expect(
          recs.firstWhere((r) => r.text == l10n.evidenceRecNeverShare).basis,
          <String>[
            l10n.evidenceBasisAiReason(
              aiCategoryText(l10n, 'credential_request'),
            ),
          ],
        );
        expect(texts(recs), contains(l10n.evidenceRecDontPay));
        expect(texts(recs), contains(l10n.evidenceRecSlowDown));
        final own = recs.firstWhere((r) => r.fromAi);
        expect(own.text, 'advice from the model');
        expect(own.basis, <String>[l10n.evidenceBasisAiAdvice]);
        expect(texts(recs), isNot(contains(l10n.evidenceRecNothingFound)));
      });

      test('deterministic: the same evidence gives the same steps', () {
        List<String> run() => texts(
          recommendationsFor(
            l10n,
            ai: buildReport(),
            link: linkWith(<Map<String, dynamic>>[
              checkFinding(kind: 'observation', code: 'insecure_scheme'),
            ]),
          ),
        );
        expect(run(), run());
      });
    });
  }

  test('no recommendation or basis implies safety', () {
    final forbidden = <String>[
      'בטוח לשימוש',
      'אין סיכון',
      'תקין לחלוטין',
      'ההודעה בטוחה',
      'safe to use',
      'no risk',
      'is safe',
      'legitimate',
    ];
    final en = AppLocalizationsEn();
    for (final l10n in <AppLocalizations>[he, en]) {
      final all = <Recommendation>[
        ...recommendationsFor(l10n),
        ...recommendationsFor(
          l10n,
          ai: buildReport(riskLevel: RiskLevel.low, reasons: const []),
          link: linkWith(<Map<String, dynamic>>[
            checkFinding(kind: 'unknown', code: 'no_evidence_found'),
          ]),
        ),
      ];
      for (final rec in all) {
        final text = '${rec.text} ${rec.basis.join(' ')}'.toLowerCase();
        for (final phrase in forbidden) {
          expect(text.contains(phrase), isFalse, reason: '"$phrase" in $text');
        }
      }
    }
  });
}
