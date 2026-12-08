// T704, T717: the FR-27 adapters map every result and every failure to a
// section in that check's own words (research R4, R5, R6).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/core/utils/bidi.dart';
import 'package:phishguard/data/urlcheck/url_check_dtos.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';
import 'package:phishguard/domain/analysis/risk_report.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';
import 'package:phishguard/features/evidence/evidence_adapters.dart';
import 'package:phishguard/features/evidence/evidence_model.dart';
import 'package:phishguard/l10n/app_localizations.dart';
import 'package:phishguard/l10n/app_localizations_en.dart';

import '../../support/harness.dart';

UrlCheckResult linkResult({List<Map<String, dynamic>>? urls}) =>
    urlCheckResultFromJson(validCheckUrlJson(urls: urls));

List<EvidenceItem> allItems(CheckSection section) => <EvidenceItem>[
  for (final g in section.groups) ...g.items,
];

void main() {
  final AppLocalizations en = AppLocalizationsEn();
  final languages = <String, AppLocalizations>{'he': he, 'en': en};

  for (final MapEntry(key: lang, value: l10n) in languages.entries) {
    group('[$lang] AI analysis section', () {
      test(
        'done: the level is on the AI section, reasons are AI assessments',
        () {
          final report = buildReport(
            reasons: const <RiskReason>[
              RiskReason(
                category: 'credential_request',
                text: 'asks for a code',
                evidenceSnippet: 'SECRET-SNIPPET',
              ),
            ],
            limitations: const <String>['limited to the wording'],
            urlFindings: const <UrlFinding>[
              UrlFinding(host: 'evil.example', flags: <String>['lookalike']),
            ],
          );
          final s = aiSection(l10n, AiDone(report));

          expect(s.kind, CheckKind.aiAnalysis);
          expect(s.status, CheckStatus.done);
          expect(s.aiLevel, RiskLevel.high);
          final items = allItems(s);
          expect(
            items.map((i) => i.evidenceClass),
            everyElement(EvidenceClass.aiAssessment),
          );
          expect(items.first.text, contains(l10n.evidenceAiCategoryCredential));
          expect(items.first.text, contains('asks for a code'));
          // The snippet is never shown: the default view does not echo the
          // message.
          expect(items.any((i) => i.text.contains('SECRET')), isFalse);
          expect(items.last.value, 'evil.example');
          // The model's own words keep their own direction (Feature 010).
          expect(s.limitations, <String>[
            bidiIsolateContent('limited to the wording'),
          ]);
          expect(
            items.first.text,
            endsWith(bidiIsolateContent('asks for a code')),
          );

          final p = s.provenance!;
          expect(p.checkName, l10n.evidenceCheckAi);
          expect(p.ranWhere, l10n.evidenceRanAiServer);
          expect(p.versions, contains('claude-haiku-5-5'));
          expect(p.versions, contains('1.0.0'));
          expect(p.at, isNotNull);
          expect(p.synthetic, isFalse);
          expect(s.note, isNull);
          expect(s.run, isA<NoRun>());
        },
      );

      test('done on an edited text carries the note', () {
        final s = aiSection(l10n, AiDone(buildReport(), edited: true));
        expect(s.note, l10n.evidenceAiEditedNote);
      });

      test('not performed is never a result, and offers a run', () {
        final s = aiSection(l10n, const AiNotRun());
        expect(s.status, CheckStatus.notPerformed);
        expect(s.statusReason, l10n.evidenceNotPerformedBody);
        expect(s.aiLevel, isNull);
        expect(s.groups, isEmpty);
        expect(s.provenance, isNull);
        expect(s.run, isA<RunAvailable>());
      });

      test('running shows no evidence and no offer', () {
        final s = aiSection(l10n, const AiRunning());
        expect(s.status, CheckStatus.running);
        expect(s.aiLevel, isNull);
        expect(s.run, isA<NoRun>());
      });

      test('offline and busy block the run, with a reason', () {
        final off = aiSection(
          l10n,
          const AiNotRun(),
          context: const RunContext(offline: true),
        );
        expect((off.run as RunBlocked).reason, l10n.evidenceRunOffline);
        final busy = aiSection(
          l10n,
          const AiNotRun(),
          context: const RunContext(busy: true),
        );
        expect((busy.run as RunBlocked).reason, l10n.evidenceRunBusy);
      });
    });

    group('[$lang] link structure section', () {
      test('done: the real domain is a verified observation', () {
        final s = linkSection(l10n, LinkDone(linkResult()));
        expect(s.kind, CheckKind.linkStructure);
        expect(s.status, CheckStatus.done);
        expect(s.aiLevel, isNull, reason: 'a level belongs to the AI only');
        final items = allItems(s);
        final domain = items.firstWhere((i) => i.value == 'evil.ru');
        expect(domain.evidenceClass, EvidenceClass.verifiedObservation);
        expect(domain.text, l10n.evidenceLinkLeadsTo);
      });

      test('indicators are suspicious indicators needing attention, first', () {
        final items = allItems(linkSection(l10n, LinkDone(linkResult())));
        final indicator = items.firstWhere(
          (i) => i.evidenceClass == EvidenceClass.suspiciousIndicator,
        );
        expect(indicator.attention, isTrue);
        // Order: the domain, then attention, then facts, then gaps.
        final classes = items.skip(1).map((i) => i.evidenceClass).toList();
        expect(classes.first, EvidenceClass.suspiciousIndicator);
        expect(classes.last, EvidenceClass.limitation);
      });

      test('every evidence kind maps per research R4', () {
        expect(
          classOf(UrlEvidenceKind.observation),
          EvidenceClass.verifiedObservation,
        );
        expect(
          classOf(UrlEvidenceKind.attribution),
          EvidenceClass.verifiedObservation,
        );
        expect(
          classOf(UrlEvidenceKind.verifiedMalicious),
          EvidenceClass.verifiedObservation,
        );
        expect(
          classOf(UrlEvidenceKind.suspiciousIndicator),
          EvidenceClass.suspiciousIndicator,
        );
        for (final kind in <UrlEvidenceKind>[
          UrlEvidenceKind.limitation,
          UrlEvidenceKind.unknown,
          UrlEvidenceKind.unrecognised,
        ]) {
          expect(classOf(kind), EvidenceClass.limitation);
        }
      });

      test('no_evidence_found is a limitation, never a clean result', () {
        final result = linkResult(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': 'example.com',
              'registrableDomain': 'example.com',
              'publicSuffix': 'com',
              'scheme': 'https',
              'hadExplicitScheme': true,
              'findings': <Map<String, dynamic>>[
                checkFinding(kind: 'unknown', code: 'no_evidence_found'),
              ],
            },
          ],
        );
        final items = allItems(linkSection(l10n, LinkDone(result)));
        final none = items.firstWhere(
          (i) => i.text == l10n.evidenceNoEvidenceFound,
        );
        expect(none.evidenceClass, EvidenceClass.limitation);
        expect(none.attention, isFalse);
      });

      test('an unrecognised code is kept, as a limitation', () {
        final result = linkResult(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': 'example.com',
              'registrableDomain': 'example.com',
              'publicSuffix': 'com',
              'scheme': 'https',
              'hadExplicitScheme': true,
              'findings': <Map<String, dynamic>>[
                checkFinding(kind: 'some_new_kind', code: 'some_new_code'),
              ],
            },
          ],
        );
        final items = allItems(linkSection(l10n, LinkDone(result)));
        expect(items, hasLength(2));
        expect(items.last.evidenceClass, EvidenceClass.limitation);
        expect(items.last.text.trim(), isNotEmpty);
      });

      test('a host without a known domain is a limitation, still inert', () {
        final result = linkResult(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': '192.0.2.1',
              'registrableDomain': null,
              'publicSuffix': null,
              'scheme': 'http',
              'hadExplicitScheme': true,
              'findings': <Map<String, dynamic>>[],
            },
          ],
        );
        final item = allItems(linkSection(l10n, LinkDone(result))).single;
        expect(item.evidenceClass, EvidenceClass.limitation);
        expect(item.value, '192.0.2.1');
      });

      test('provenance names the engine, policy, time and what was sent', () {
        final mine = linkSection(
          l10n,
          LinkDone(linkResult(), sentAddresses: 2),
        ).provenance!;
        expect(mine.versions, contains('url-engine-m1'));
        expect(mine.versions, contains('url-check-1'));
        expect(mine.ranWhere, l10n.evidenceRanLinkServer);
        expect(mine.sent, l10n.evidenceSentAddresses(2));
        final theirs = linkSection(l10n, LinkDone(linkResult())).provenance!;
        expect(theirs.sent, l10n.evidenceSentLinkText);
      });

      test('the standing limitations are always listed', () {
        final s = linkSection(l10n, LinkDone(linkResult()));
        expect(s.limitations, contains(l10n.linkResultNotVerdictNotice));
        expect(s.limitations, contains(l10n.linkResultRegistryInactiveNotice));
      });

      test('several links get one group each, with headings', () {
        final two = validCheckUrlJson();
        final urls = (two['urls'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        final second = Map<String, dynamic>.of(urls.first)..['index'] = 1;
        final s = linkSection(
          l10n,
          LinkDone(linkResult(urls: <Map<String, dynamic>>[...urls, second])),
        );
        expect(s.groups, hasLength(2));
        expect(s.groups[1].heading, l10n.linkResultUrlHeading(2));
      });

      test('no address in the text is "not applicable", with the reason', () {
        final s = linkSection(l10n, const LinkNoAddress());
        expect(s.status, CheckStatus.notApplicable);
        expect(s.statusReason, l10n.evidenceLinkNoAddress);
        expect(s.run, isA<NoRun>());
      });

      test('not performed offers a run', () {
        final s = linkSection(l10n, const LinkNotRun());
        expect(s.status, CheckStatus.notPerformed);
        expect(s.run, isA<RunAvailable>());
      });
    });

    group('[$lang] honest unavailable states (research R6)', () {
      test('not configured: unavailable, no retry, no level', () {
        final s = aiSection(l10n, const AiFailed(NotConfiguredError()));
        expect(s.status, CheckStatus.unavailable);
        expect(s.statusReason, l10n.evidenceAiNotConfigured);
        expect(s.aiLevel, isNull);
        expect(s.groups, isEmpty);
        expect(s.run, isA<NoRun>());
      });

      test('a rate limit and a refusal are not offered again', () {
        for (final error in <AppError>[
          const RateLimitedError(),
          const RateLimitedError(retryAfter: Duration(seconds: 20)),
          const RefusedError(),
        ]) {
          final s = linkSection(l10n, LinkFailed(error));
          expect(s.status, CheckStatus.unavailable);
          expect(s.run, isA<NoRun>(), reason: '$error');
        }
        final wait = linkSection(
          l10n,
          const LinkFailed(RateLimitedError(retryAfter: Duration(seconds: 20))),
        );
        expect(wait.statusReason, l10n.failureRateLimitedWithWait(1));
      });

      test(
        'transient failures offer a retry (which asks for consent again)',
        () {
          for (final error in <AppError>[
            const NetworkError(),
            const TimeoutError(),
            const UpstreamError(),
            const InternalError(),
            const SchemaInvalidError(),
            const UnauthorizedError(),
            const BadRequestError(),
          ]) {
            final ai = aiSection(l10n, AiFailed(error));
            final link = linkSection(l10n, LinkFailed(error));
            for (final s in <CheckSection>[ai, link]) {
              expect(s.status, CheckStatus.unavailable, reason: '$error');
              expect(s.statusReason, isNotEmpty);
              expect(s.run, isA<RetryAvailable>(), reason: '$error');
            }
          }
        },
      );

      test('a retry offline is blocked, not hidden', () {
        final s = aiSection(
          l10n,
          const AiFailed(NetworkError()),
          context: const RunContext(offline: true),
        );
        expect(s.run, isA<RunBlocked>());
      });

      test('a cancel is "not performed", never a result', () {
        final ai = aiSection(l10n, const AiFailed(CancelledError()));
        final link = linkSection(l10n, const LinkFailed(CancelledError()));
        for (final s in <CheckSection>[ai, link]) {
          expect(s.status, CheckStatus.notPerformed);
          expect(s.statusReason, l10n.evidenceCancelledBody);
          expect(s.run, isA<RunAvailable>());
        }
      });

      test('every failure has a reason in this language', () {
        for (final error in <AppError>[
          const NetworkError(),
          const TimeoutError(),
          const SchemaInvalidError(),
          const RefusedError(),
          const UpstreamError(),
          const NotConfiguredError(),
          const RateLimitedError(),
          const UnauthorizedError(),
          const BadRequestError(),
          const CancelledError(),
          const InternalError(),
        ]) {
          for (final kind in CheckKind.values) {
            expect(failureReason(l10n, error, kind).trim(), isNotEmpty);
          }
        }
      });
    });
  }

  test('the model has no field for a combined verdict', () {
    // FR-27-05. If someone adds one, this list must change on purpose.
    const summary = EvidenceSummary(
      sections: <CheckSection>[],
      recommendations: <Recommendation>[],
    );
    expect(summary.sections, isEmpty);
    expect(summary.recommendations, isEmpty);
  });

  test('a level outside a completed AI section is rejected', () {
    expect(
      () => CheckSection(
        kind: CheckKind.linkStructure,
        title: 't',
        status: CheckStatus.notPerformed,
        scope: 's',
        aiLevel: RiskLevel.high,
      ),
      throwsAssertionError,
    );
    expect(
      () => CheckSection(
        kind: CheckKind.aiAnalysis,
        title: 't',
        status: CheckStatus.unavailable,
        scope: 's',
      ),
      throwsAssertionError,
      reason: 'unavailable needs a reason',
    );
    expect(
      () => CheckSection(
        kind: CheckKind.aiAnalysis,
        title: 't',
        status: CheckStatus.done,
        scope: 's',
      ),
      throwsAssertionError,
      reason: 'done needs provenance',
    );
  });
}
