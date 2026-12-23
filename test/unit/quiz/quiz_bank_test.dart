// Feature 013 (FR-31), T005: the quiz bank is complete, balanced and invented.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/learn/localized_text.dart';
import 'package:phishguard/domain/quiz/quiz_bank.dart';

void main() {
  test('has at least 8 questions, with both scams and legitimate messages', () {
    expect(kQuizQuestions.length, greaterThanOrEqualTo(8));
    expect(kQuizQuestions.where((q) => q.isScam), isNotEmpty);
    expect(kQuizQuestions.where((q) => !q.isScam), isNotEmpty);
  });

  test('every id is unique', () {
    final ids = kQuizQuestions.map((q) => q.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test(
    'every text exists in Hebrew and English, and every question has signs',
    () {
      for (final q in kQuizQuestions) {
        final texts = <LocalizedText>[q.message, q.explanation, ...q.signs];
        expect(q.signs, isNotEmpty, reason: q.id);
        for (final t in texts) {
          expect(t.he.trim(), isNotEmpty, reason: q.id);
          expect(t.en.trim(), isNotEmpty, reason: q.id);
          expect(
            RegExp('[\u0590-\u05FF]').hasMatch(t.he),
            isTrue,
            reason: q.id,
          );
        }
      }
    },
  );

  test('every address uses a reserved name or a documentation range', () {
    // Amendment 009 rule B.2: examples can never lead anywhere real.
    final address = RegExp(r'https?://([^/\s]+)');
    for (final q in kQuizQuestions) {
      for (final text in <String>[q.message.he, q.message.en]) {
        for (final m in address.allMatches(text)) {
          final host = m.group(1)!;
          expect(
            host.endsWith('.example') ||
                host.endsWith('example.com') ||
                host.startsWith('203.0.113.'),
            isTrue,
            reason: '${q.id}: $host',
          );
        }
      }
    }
  });

  test('legitimate explanations never call a message safe', () {
    // Constitution IV: describe signs, never certify safety.
    for (final q in kQuizQuestions.where((q) => !q.isScam)) {
      expect(q.explanation.he, isNot(contains('בטוח')), reason: q.id);
      expect(
        q.explanation.en.toLowerCase(),
        isNot(contains('safe')),
        reason: q.id,
      );
    }
  });

  test('LocalizedText falls back to Hebrew for an unknown code', () {
    const text = LocalizedText(he: 'שלום', en: 'Hello');
    expect(text.of('en'), 'Hello');
    expect(text.of('he'), 'שלום');
    expect(text.of('fr'), 'שלום');
  });
}
