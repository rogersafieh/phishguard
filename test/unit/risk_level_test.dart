// T061: RiskLevel.fromWire over every valid value and over garbage.
// Cite `data-model.md: RiskReport.riskLevel` (enum of exactly 4).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/analysis/risk_level.dart';

void main() {
  group('RiskLevel.fromWire', () {
    test('parses each of the four permitted values', () {
      expect(RiskLevel.fromWire('low'), RiskLevel.low);
      expect(RiskLevel.fromWire('medium'), RiskLevel.medium);
      expect(RiskLevel.fromWire('high'), RiskLevel.high);
      expect(RiskLevel.fromWire('unknown'), RiskLevel.unknown);
    });

    test('exposes exactly four levels and no more', () {
      // A fifth level would be a product decision, not an implementation
      // detail: Constitution IV fixes the vocabulary at four.
      expect(RiskLevel.values, hasLength(4));
    });

    test('round-trips through toWire', () {
      for (final level in RiskLevel.values) {
        expect(RiskLevel.fromWire(level.toWire()), level);
      }
    });

    const garbage = <String>[
      'certain',
      'safe',
      'critical',
      'LOW',
      'Low',
      ' low',
      'low ',
      '',
      '0.97',
      'null',
      'אדום',
    ];

    for (final value in garbage) {
      test('throws FormatException on "$value" rather than coercing', () {
        // Strict by design: an unrecognised level is a schema violation, never
        // silently mapped to `unknown` (NFR-12).
        expect(
          () => RiskLevel.fromWire(value),
          throwsA(isA<FormatException>()),
        );
      });
    }
  });
}
