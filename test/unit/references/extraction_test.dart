// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T909: finding reference numbers (FR-30-01 to -04; research R5).
// Synthetic numbers only: postal numbers use the user-assigned country code
// ZZ, and fine numbers start with 99900.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/references/formats.dart';
import 'package:phishguard/domain/references/reference.dart';
import 'package:phishguard/domain/references/registry.dart';

List<String> values(String text) => [for (final f in findReferences(text)) f.candidate.value];

ReferenceFinding single(String text) => findReferences(text).single;

void main() {
  group('postal item numbers (S10 shape)', () {
    test('found anywhere, without context, in normal form', () {
      final f = single('החבילה RR123456785ZZ ממתינה');
      expect(f.candidate.value, 'RR123456785ZZ');
      expect(f.candidate.organisation, OrganisationId.israelPost);
      expect(f.candidate.kind, ReferenceKind.postalItem);
      expect(f.candidate.cue, ExtractionCue.s10Shape);
      expect(f.format, isA<FormatMatches>());
      expect(f.candidate.method, kReferenceExtractionMethod);
      expect(f.candidate.version, kReferenceExtractorVersion);
    });

    test('spaced as printed, and the range covers the printed form', () {
      const text = 'Item RR 123 456 785 ZZ is held';
      final c = single(text).candidate;
      expect(c.value, 'RR123456785ZZ');
      expect(text.substring(c.start, c.end), 'RR 123 456 785 ZZ');
      expect(c.raw, 'RR 123 456 785 ZZ');
    });

    test('contiguous lower case is accepted; spaced lower case is not', () {
      expect(values('item rr123456785zz held'), ['RR123456785ZZ']);
      expect(values('it is 123456789 at home'), isEmpty);
      expect(values('it is 123 456 789 at home'), isEmpty);
    });

    test('a wrong check digit is still found, with a mismatch', () {
      final f = single('RR123456784ZZ');
      expect(f.format, isA<FormatMismatch>());
    });

    test('not part of a longer token', () {
      expect(values('XRR123456785ZZ'), isEmpty);
      expect(values('RR123456785ZZ9'), isEmpty);
      expect(values('RR1234567851ZZ'), isEmpty);
    });

    test('next to Hebrew letters and punctuation', () {
      expect(values('מספר:RR123456785ZZ.'), ['RR123456785ZZ']);
      expect(values('(CP314159268ZZ)'), ['CP314159268ZZ']);
    });
  });

  group('postal numbers by context', () {
    test('after a tracking phrase when Israel Post is named: no documented format', () {
      final f = single('דואר ישראל: מספר המעקב שלך 7290012345678');
      expect(f.candidate.value, '7290012345678');
      expect(f.candidate.cue, ExtractionCue.postalContext);
      expect(f.format, isA<NoDocumentedFormat>());
    });

    test('English', () {
      expect(values('Israel Post: tracking number: AB12345678'), ['AB12345678']);
    });

    test('not when Israel Post is not named', () {
      expect(values('מספר מעקב 7290012345678 של השליח'), isEmpty);
      expect(values('tracking number 7290012345678'), isEmpty);
      expect(values('הדואר האלקטרוני: מספר מעקב 7290012345678'), isEmpty);
    });

    test('not with fewer than six digits, not a phone number', () {
      expect(values('דואר ישראל, מספר משלוח ABCDEFG12'), isEmpty);
      expect(values('דואר ישראל, מספר משלוח 0501234567'), isEmpty);
    });

    test('an S10 number after a tracking phrase is listed once, by its shape', () {
      final f = single('Israel Post tracking number RR123456785ZZ');
      expect(f.candidate.cue, ExtractionCue.s10Shape);
    });

    test('a link after the phrase is not read as the number', () {
      expect(values('Israel Post tracking number: https://x.example/123456789'), isEmpty);
    });
  });

  group('traffic fine numbers', () {
    test('after a fine word when the police are named: no documented format', () {
      final f = single('משטרת ישראל: נרשם לחובתך דוח תנועה מספר 99900012345');
      expect(f.candidate.value, '99900012345');
      expect(f.candidate.organisation, OrganisationId.israelPolice);
      expect(f.candidate.kind, ReferenceKind.trafficFine);
      expect(f.candidate.cue, ExtractionCue.fineContext);
      expect(f.format, isA<NoDocumentedFormat>());
    });

    test('Hebrew spellings and prefixes', () {
      for (final text in [
        'משטרה: דו"ח 99900012345',
        'משטרה: דו״ח מס׳ 99900012345',
        'בדוח התעבורה 99900012345',
        'הקנס שלך (תעבורה): 99900012345',
        'מספר הדוח: 99900-012345 משטרה',
      ]) {
        expect(values(text), ['99900012345'], reason: text);
      }
    });

    test('English', () {
      expect(values('Police: your traffic fine no. 99900 012345 is unpaid'), ['99900012345']);
      expect(values('Traffic ticket number 99900012345'), ['99900012345']);
    });

    test('not when neither the police nor traffic is named (municipal parking is out of scope)', () {
      expect(values('קנס חניה מספר 99900012345 מהעירייה'), isEmpty);
    });

    test('phones, amounts and dates near a fine word are not fine numbers', () {
      for (final text in [
        'משטרה: לבירור הדוח התקשרו 050-0000123',
        'משטרה: לבירור הדוח 0500000123',
        'Police fine: call +972500000123',
        'משטרה: קנס של 25000 ש"ח',
        'משטרה: קנס של 25000 ₪',
        'Police fine of NIS 25000',
        'משטרה: דוח מתאריך 12/03/2026',
        'משטרה: קנס 250',
      ]) {
        expect(values(text), isEmpty, reason: text);
      }
    });

    test('not inside a longer word or a longer number', () {
      expect(values('משטרה: דוחות 99900012345'), isEmpty);
      expect(values('משטרה: דוח 1234567890123456789'), isEmpty);
    });
  });

  group('several numbers', () {
    test('listed in order of position; the same number once', () {
      const text = 'משטרה: דוח 99900012345. דואר: RR123456785ZZ, שוב RR 123 456 785 ZZ, ועוד דוח 99900054321';
      expect(values(text), ['99900012345', 'RR123456785ZZ', '99900054321']);
    });

    test('no number, no finding', () {
      expect(findReferences('שלום, מה שלומך?'), isEmpty);
      expect(findReferences(''), isEmpty);
    });
  });

  test('5,000 characters in well under 20 ms', () {
    final text = List.filled(50, 'משטרת ישראל: דוח 99900012345, החבילה RR123456785ZZ ממתינה. ').join();
    final watch = Stopwatch()..start();
    for (var i = 0; i < 10; i++) {
      findReferences(text);
    }
    expect(watch.elapsedMilliseconds / 10, lessThan(20));
  });
}
