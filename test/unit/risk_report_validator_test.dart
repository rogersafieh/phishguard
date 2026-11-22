// T062: the client-side response validator fails closed (NFR-12, SC-007).
//
// This is belt-and-suspenders over the server's own schema check: a malformed
// or surprising payload must become a failure, never a report.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/errors/app_error.dart';
import 'package:phishguard/data/analysis/risk_report_validator.dart';

import '../support/harness.dart';

void main() {
  final rejects = throwsA(isA<SchemaInvalidError>());

  group('validateAndParseResponse', () {
    test('accepts a valid report', () {
      final parsed = validateAndParseResponse(validReportJson());
      expect(parsed.riskLevel, 'high');
      expect(parsed.reasons, hasLength(1));
      expect(parsed.recommendedActions, hasLength(1));
    });

    test('accepts each of the four risk levels', () {
      for (final level in <String>['low', 'medium', 'high', 'unknown']) {
        expect(
          validateAndParseResponse(validReportJson(riskLevel: level)).riskLevel,
          level,
        );
      }
    });

    test('rejects an empty reasons list', () {
      // FR-006: a report must carry at least one reason tied to the input.
      expect(
        () => validateAndParseResponse(
          validReportJson(reasons: const <Map<String, dynamic>>[]),
        ),
        rejects,
      );
    });

    test('rejects an empty recommendedActions list', () {
      expect(
        () => validateAndParseResponse(
          validReportJson(recommendedActions: const <String>[]),
        ),
        rejects,
      );
    });

    test('rejects a riskLevel of "certain"', () {
      expect(
        () => validateAndParseResponse(validReportJson(riskLevel: 'certain')),
        rejects,
      );
    });

    test('rejects a missing riskLevel', () {
      final json = validReportJson()..remove('riskLevel');
      expect(() => validateAndParseResponse(json), rejects);
    });

    // Constitution IV: the product must never present a numeric probability.
    // The mere PRESENCE of such a key fails the response, because a payload
    // offering one is not the contract we agreed to render.
    const probabilityKeys = <String>[
      'probability',
      'confidence',
      'score',
      'percent',
      'percentage',
      'certainty',
    ];

    for (final key in probabilityKeys) {
      test('rejects a response carrying a "$key" field', () {
        final json = validReportJson()..[key] = 0.97;
        expect(() => validateAndParseResponse(json), rejects);
      });
    }

    test('rejects a probability key regardless of case', () {
      final json = validReportJson()..['Probability'] = 0.5;
      expect(() => validateAndParseResponse(json), rejects);
    });

    test('rejects a structurally broken reasons entry', () {
      final json = validReportJson(
        reasons: const <Map<String, dynamic>>[<String, dynamic>{'text': 'x'}],
      );
      expect(() => validateAndParseResponse(json), rejects);
    });
  });
}
