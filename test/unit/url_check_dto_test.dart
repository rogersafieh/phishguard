// T428: decoding the `/v1/check-url` response (FR-24).
//
// The tolerance tests are the important ones. An unrecognised `code` or `kind`
// must degrade to a sentinel, because a generated decoder's "throw on unknown
// enum value" would turn ONE new server-side finding into a whole-response
// failure — and the user would see an error instead of the other findings,
// making an older client look more reassuring than a newer one.
//
// Everything else must stay strict: per NFR-12 a response that does not match
// the contract is a failure, never a result.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/urlcheck/url_check_dtos.dart';
import 'package:phishguard/domain/urlcheck/url_check_result.dart';

import '../support/harness.dart';

void main() {
  group('a valid response decodes', () {
    test('maps the documented fields', () {
      final result = urlCheckResultFromJson(validCheckUrlJson());

      expect(result.requestId, '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f');
      expect(result.engineVersion, 'url-engine-m1');
      expect(result.policyVersion, 'url-check-1');
      expect(result.checkedAt, DateTime.utc(2026, 11, 24, 10, 30));
      expect(result.urls, hasLength(1));
      expect(result.foundNoUrl, isFalse);

      final url = result.urls.first;
      expect(url.index, 0);
      expect(url.host, 'bankleumi.co.il.evil.ru');
      expect(url.registrableDomain, 'evil.ru');
      expect(url.publicSuffix, 'ru');
      expect(url.scheme, 'https');
      expect(url.hadExplicitScheme, isTrue);
      expect(url.findings, hasLength(2));
    });

    test('classifies findings by kind', () {
      final url = urlCheckResultFromJson(validCheckUrlJson()).urls.first;

      expect(
        url.attentionFindings.map((f) => f.code),
        <UrlEvidenceCode>[UrlEvidenceCode.embeddedDomainInSubdomain],
      );
      expect(
        url.gapFindings.map((f) => f.code),
        <UrlEvidenceCode>[UrlEvidenceCode.brandRegistryCoverage],
      );
      expect(url.ofKind(UrlEvidenceKind.attribution), isEmpty);
    });

    test('keeps a finding provenance', () {
      final finding = urlCheckResultFromJson(validCheckUrlJson())
          .urls
          .first
          .findings
          .first;
      expect(finding.source, 'public_suffix_list');
      expect(finding.sourceVersion, 'psl-2026-11-10');
      expect(finding.rawCode, 'embedded_domain_in_subdomain');
      expect(finding.isRecognised, isTrue);
    });

    test('accepts an empty urls list as a complete answer', () {
      final result = urlCheckResultFromJson(
        validCheckUrlJson(urls: <Map<String, dynamic>>[]),
      );
      expect(result.urls, isEmpty);
      expect(result.foundNoUrl, isTrue);
    });

    test('accepts a null host and registrable domain', () {
      // The malformed-URL case: the engine reports the candidate with nulls.
      final result = urlCheckResultFromJson(
        validCheckUrlJson(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': null,
              'registrableDomain': null,
              'publicSuffix': null,
              'scheme': null,
              'hadExplicitScheme': false,
              'findings': <Map<String, dynamic>>[
                checkFinding(kind: 'limitation', code: 'url_parse_failed'),
              ],
            },
          ],
        ),
      );
      expect(result.urls.first.host, isNull);
      expect(result.urls.first.registrableDomain, isNull);
    });

    test('decodes every code the client knows', () {
      // Round-trips the whole enum through the wire table, so a renamed or
      // missing wire string is caught here rather than in production.
      for (final code in UrlEvidenceCode.values) {
        if (code == UrlEvidenceCode.unrecognised) {
          continue;
        }
        final wire = wireNameOfCode(code);
        expect(wire, isNotNull, reason: '$code has no wire name');
        final finding = findingFromJson(
          checkFinding(kind: 'observation', code: wire!),
        );
        expect(
          finding.code,
          code,
          reason: 'wire "$wire" decoded to the wrong code',
        );
      }
    });

    test('decodes every kind the server can send', () {
      const wireKinds = <String, UrlEvidenceKind>{
        'verified_malicious': UrlEvidenceKind.verifiedMalicious,
        'suspicious_indicator': UrlEvidenceKind.suspiciousIndicator,
        'attribution': UrlEvidenceKind.attribution,
        'observation': UrlEvidenceKind.observation,
        'limitation': UrlEvidenceKind.limitation,
        'unknown': UrlEvidenceKind.unknown,
      };
      for (final entry in wireKinds.entries) {
        final finding = findingFromJson(
          checkFinding(kind: entry.key, code: 'no_evidence_found'),
        );
        expect(finding.kind, entry.value);
      }
    });
  });

  group('an unknown code or kind degrades instead of throwing', () {
    test('an unknown code becomes the sentinel and keeps the raw value', () {
      final finding = findingFromJson(
        checkFinding(
          kind: 'suspicious_indicator',
          code: 'some_future_code_m2b',
        ),
      );
      expect(finding.code, UrlEvidenceCode.unrecognised);
      expect(finding.rawCode, 'some_future_code_m2b');
      expect(finding.isRecognised, isFalse);
      // The KIND still decoded, so the finding is still placed in the right
      // section rather than being hidden.
      expect(finding.kind, UrlEvidenceKind.suspiciousIndicator);
    });

    test('an unknown kind becomes unrecognised, not a guessed severity', () {
      final finding = findingFromJson(
        checkFinding(kind: 'some_future_kind', code: 'no_evidence_found'),
      );
      expect(finding.kind, UrlEvidenceKind.unrecognised);
      // Honest about not knowing: grouped with the gaps rather than guessed
      // into "needs attention" or "harmless".
      expect(finding.code, UrlEvidenceCode.noEvidenceFound);
    });

    test('an unrecognised-kind finding is grouped with the gaps', () {
      final result = urlCheckResultFromJson(
        validCheckUrlJson(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': 'example.com',
              'registrableDomain': 'example.com',
              'publicSuffix': 'com',
              'scheme': 'https',
              'hadExplicitScheme': true,
              'findings': <Map<String, dynamic>>[
                checkFinding(kind: 'future_kind', code: 'future_code'),
              ],
            },
          ],
        ),
      );
      final url = result.urls.first;
      expect(url.gapFindings, hasLength(1));
      expect(url.attentionFindings, isEmpty);
    });

    test('a whole response decodes even when every finding is unknown', () {
      // The scenario that matters: a server two milestones ahead. The user
      // must still see the domain and the rows, not an error screen.
      final result = urlCheckResultFromJson(
        validCheckUrlJson(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': 'evil.ru',
              'registrableDomain': 'evil.ru',
              'publicSuffix': 'ru',
              'scheme': 'https',
              'hadExplicitScheme': true,
              'findings': <Map<String, dynamic>>[
                checkFinding(kind: 'x', code: 'a'),
                checkFinding(kind: 'y', code: 'b'),
              ],
            },
          ],
        ),
      );
      expect(result.urls.first.registrableDomain, 'evil.ru');
      expect(result.urls.first.findings, hasLength(2));
    });
  });

  group('a malformed response is a failure, not a result', () {
    void expectsSchemaInvalid(Map<String, dynamic> json, String why) {
      expect(
        () => urlCheckResultFromJson(json),
        throwsA(isA<SchemaInvalidError>()),
        reason: why,
      );
    }

    test('rejects a missing field', () {
      final json = validCheckUrlJson()..remove('engineVersion');
      expectsSchemaInvalid(json, 'engineVersion is required');
    });

    test('rejects a wrong JSON type', () {
      expectsSchemaInvalid(
        validCheckUrlJson()..['urls'] = 'not a list',
        'urls must be a list',
      );
    });

    test('rejects an unparseable timestamp', () {
      expectsSchemaInvalid(
        validCheckUrlJson()..['checkedAt'] = 'not a date',
        'checkedAt must be ISO 8601',
      );
    });

    test('rejects a finding missing its source version', () {
      expectsSchemaInvalid(
        validCheckUrlJson(
          urls: <Map<String, dynamic>>[
            <String, dynamic>{
              'index': 0,
              'host': 'example.com',
              'registrableDomain': 'example.com',
              'publicSuffix': 'com',
              'scheme': 'https',
              'hadExplicitScheme': true,
              'findings': <Map<String, dynamic>>[
                <String, dynamic>{
                  'kind': 'observation',
                  'code': 'idn_host',
                  'source': 'unicode_script',
                },
              ],
            },
          ],
        ),
        'a finding without provenance is not usable evidence',
      );
    });

    test('REFUSES a response that carries a risk level', () {
      // The client half of Constitution IV. If a future server build, a proxy
      // or a misconfigured deployment ever put a riskLevel on this endpoint,
      // rendering it would be a verdict the check never earned.
      expectsSchemaInvalid(
        validCheckUrlJson()..['riskLevel'] = 'low',
        'a link check must never carry a risk level',
      );
      expectsSchemaInvalid(
        validCheckUrlJson()..['score'] = 0.2,
        'a link check must never carry a score',
      );
    });
  });
}
