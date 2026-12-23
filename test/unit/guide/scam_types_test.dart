// Feature 015 (FR-33), T002: the scam types guide is complete and invented.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/guide/scam_types.dart';
import 'package:phishguard/domain/learn/localized_text.dart';

void main() {
  test('covers the six required types, with unique ids', () {
    final ids = kScamTypes.map((t) => t.id).toList();
    expect(ids.toSet().length, ids.length);
    expect(
      ids,
      containsAll(<String>[
        'parcel',
        'fine',
        'bank',
        'family',
        'prize',
        'investment',
      ]),
    );
  });

  test('every type is complete in Hebrew and English', () {
    for (final t in kScamTypes) {
      expect(t.signs.length, greaterThanOrEqualTo(2), reason: t.id);
      expect(t.steps.length, greaterThanOrEqualTo(2), reason: t.id);
      final texts = <LocalizedText>[
        t.title,
        t.summary,
        t.example,
        ...t.signs,
        ...t.steps,
      ];
      for (final text in texts) {
        expect(text.he.trim(), isNotEmpty, reason: t.id);
        expect(text.en.trim(), isNotEmpty, reason: t.id);
        expect(
          RegExp('[\u0590-\u05FF]').hasMatch(text.he),
          isTrue,
          reason: '${t.id}: ${text.he}',
        );
      }
    }
  });

  test('every example address is reserved or a documentation range', () {
    final address = RegExp(r'https?://([^/\s]+)');
    for (final t in kScamTypes) {
      for (final text in <String>[t.example.he, t.example.en]) {
        for (final m in address.allMatches(text)) {
          final host = m.group(1)!;
          expect(
            host.endsWith('.example') || host.startsWith('203.0.113.'),
            isTrue,
            reason: '${t.id}: $host',
          );
        }
      }
    }
  });

  test('never calls anything safe (Constitution IV)', () {
    for (final t in kScamTypes) {
      for (final text in <LocalizedText>[t.summary, ...t.signs, ...t.steps]) {
        expect(text.he, isNot(contains('בטוח')), reason: t.id);
        expect(text.en.toLowerCase(), isNot(contains('safe')), reason: t.id);
      }
    }
  });

  test('scamTypeById finds a type and returns null for an unknown id', () {
    expect(scamTypeById('bank')?.id, 'bank');
    expect(scamTypeById('nope'), isNull);
  });
}
