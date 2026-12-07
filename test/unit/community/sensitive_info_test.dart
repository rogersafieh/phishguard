// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T819: the on-device personal-details detector (FR-28-03, -04;
// research R1, R3). All values are synthetic: well-known test numbers
// (123456782, the Visa and Mastercard test cards, the ISO example IBAN) and
// fabricated phone numbers.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/community/sensitive_info.dart';

const detector = SensitiveInfoDetector();

List<(SensitiveCategory, String)> found(String text) => [
      for (final m in detector.detect(text)) (m.category, m.value),
    ];

SensitiveMatch only(String text, SensitiveCategory category) {
  final matches = detector.detect(text).where((m) => m.category == category);
  expect(matches, hasLength(1), reason: 'in: $text');
  return matches.single;
}

void main() {
  group('validators', () {
    test('Israeli ID check digit', () {
      expect(isValidIsraeliId('123456782'), isTrue);
      expect(isValidIsraeliId('000000018'), isTrue);
      expect(isValidIsraeliId('18'), isFalse, reason: 'too short');
      expect(isValidIsraeliId('123456789'), isFalse);
      expect(isValidIsraeliId('000000000'), isFalse);
      expect(isValidIsraeliId('12345678a'), isFalse);
    });

    test('Luhn', () {
      expect(isLuhnValid('4111111111111111'), isTrue);
      expect(isLuhnValid('5555555555554444'), isTrue);
      expect(isLuhnValid('4111111111111112'), isFalse);
    });

    test('IBAN mod 97', () {
      expect(isValidIban('IL620108000000099999999'), isTrue);
      expect(isValidIban('IL62 0108 0000 0009 9999 999'), isTrue);
      expect(isValidIban('IL620108000000099999998'), isFalse);
      expect(isValidIban('IL62010800000009999999'), isFalse, reason: 'IL is 23 characters');
      expect(isValidIban('GB82WEST12345698765432'), isTrue);
    });
  });

  group('always removed, never keepable', () {
    final cases = <(String, SensitiveCategory, String)>[
      ('מספר הזהות שלך 123456782 נחסם', SensitiveCategory.israeliId, '123456782'),
      ('ת"ז: 12345678', SensitiveCategory.israeliId, '12345678'),
      ('ID 0000018 expired', SensitiveCategory.israeliId, '0000018'),
      ('Your ID 12345678-2 is on file', SensitiveCategory.israeliId, '12345678-2'),
      ('כרטיס 4111 1111 1111 1111 חויב', SensitiveCategory.paymentCard, '4111 1111 1111 1111'),
      ('card 5555-5555-5555-4444 declined', SensitiveCategory.paymentCard, '5555-5555-5555-4444'),
      ('הכרטיס המסתיים ב-1234 נחסם', SensitiveCategory.paymentCard, '1234'),
      ('your card ending in 9876 was used', SensitiveCategory.paymentCard, '9876'),
      ('IBAN IL620108000000099999999 credited', SensitiveCategory.bankAccount, 'IL620108000000099999999'),
      ('לחשבון 12-345-678901 בבנק', SensitiveCategory.bankAccount, '12-345-678901'),
      ('account 4433221 frozen', SensitiveCategory.bankAccount, '4433221'),
      ('קוד האימות שלך: 482913', SensitiveCategory.oneTimeCode, '482913'),
      ('Your OTP is 5521', SensitiveCategory.oneTimeCode, '5521'),
      ('739104 is your code', SensitiveCategory.oneTimeCode, '739104'),
      ('שלום דנה, החבילה ממתינה', SensitiveCategory.personName, 'דנה'),
      ('היי דנה כהן! זכית', SensitiveCategory.personName, 'דנה כהן'),
      ('Hi John, your parcel', SensitiveCategory.personName, 'John'),
      ('Dear Mary Smith,\nyour account', SensitiveCategory.personName, 'Mary Smith'),
      ('דוח חניה לרכב מספר 12-345-67 טרם שולם', SensitiveCategory.vehiclePlate, '12-345-67'),
      ('vehicle plate 1234567 fine', SensitiveCategory.vehiclePlate, '1234567'),
    ];
    for (final (text, category, value) in cases) {
      test('${category.name}: $value', () {
        final m = only(text, category);
        expect(m.value, value);
        expect(m.keepable, isFalse);
      });
    }
  });

  group('removed by default, keepable', () {
    final cases = <(String, String)>[
      ('התקשרו 050-0000123 עכשיו', '050-0000123'),
      ('call +972 50 000 0123 now', '+972 50 000 0123'),
      ('מוקד 03-0000000', '03-0000000'),
      ('חייגו 1-800-000-000', '1-800-000-000'),
      ('חייגו *0000 לשירות', '*0000'),
      ('ring +44 20 0000 0000', '+44 20 0000 0000'),
      ('טלפון 0500000123', '0500000123'),
    ];
    for (final (text, value) in cases) {
      test('phone: $value', () {
        final m = only(text, SensitiveCategory.phone);
        expect(m.value, value);
        expect(m.keepable, isTrue);
      });
    }

    test('e-mail', () {
      final m = only('כתבו ל-support@parcel-il.example', SensitiveCategory.email);
      expect(m.value, 'support@parcel-il.example');
      expect(m.keepable, isTrue);
    });
  });

  group('links', () {
    test('the host stays; path is keepable when plain; query always goes', () {
      const text = 'שלמו כאן https://parcel-il.example/pay/fee?id=556#top עכשיו';
      expect(found(text), [
        (SensitiveCategory.linkPath, '/pay/fee'),
        (SensitiveCategory.linkQuery, '?id=556#top'),
      ]);
      final path = only(text, SensitiveCategory.linkPath);
      expect(path.keepable, isTrue);
    });

    test('a path with 5+ digits or a token is not keepable', () {
      expect(
        only('https://parcel-il.example/pay/8812345', SensitiveCategory.linkPath).keepable,
        isFalse,
      );
      expect(
        only('https://x.example/t/aB3dE5gH7jK9mN1p', SensitiveCategory.linkPath).keepable,
        isFalse,
      );
      expect(isKeepableLinkPath('/il/track'), isTrue);
    });

    test('user information is always removed', () {
      expect(found('http://user:pw@login.example/'), [
        (SensitiveCategory.linkQuery, 'user:pw@'),
      ]);
    });

    test('bare hosts need a known TLD; numbers and names are not links', () {
      expect(findLinks('bit.ly/abc and pay-fine.test/x'), hasLength(2));
      expect(findLinks('pay 12.90 ש"ח now, Mr.Smith'), isEmpty);
      expect(found('www.parcel-il.example'), isEmpty, reason: 'a host alone is not personal');
    });

    test('a placeholder is never read as part of a path', () {
      expect(found('https://parcel-il.example/[נתיב הקישור הוסר][פרטי הקישור הוסרו]'), isEmpty);
      expect(found('https://parcel-il.example/[link path removed]'), isEmpty);
    });

    test('a context word inside a link is not context (regression)', () {
      // `?id=` once made the `ID` context claim the tail of the phone number.
      expect(found('לתשלום https://x.example/pay?id=556 או התקשרו 050-0000123'), [
        (SensitiveCategory.linkPath, '/pay'),
        (SensitiveCategory.linkQuery, '?id=556'),
        (SensitiveCategory.phone, '050-0000123'),
      ]);
    });

    test('an ID context never takes part of a grouped number', () {
      expect(found('ID 050-0000123'), [(SensitiveCategory.phone, '050-0000123')]);
    });

    test('digits inside a link are not phones or IDs', () {
      expect(found('https://x.example?ref=123456782'), [
        (SensitiveCategory.linkQuery, '?ref=123456782'),
      ]);
    });
  });

  group('false positives stay low', () {
    final clean = <String>[
      'החבילה שלך מעוכבת. לתשלום 12.90 ש"ח עד 07/12/2026',
      'שלום לקוח יקר, חשבונך יוקפא',
      'Dear customer, your parcel is waiting',
      'Hello there!',
      'שלום רב,',
      'מבצע 50% הנחה עד יום חמישי בשעה 23:59',
      'Order 2026-12-07 total 199.90',
      'קוד המבצע SALE',
      'יש לך 3 הודעות חדשות',
    ];
    for (final text in clean) {
      test(text, () => expect(found(text), isEmpty));
    }

    test('an invalid 9-digit number is not an ID', () {
      expect(found('ref 123456789 ok'), isEmpty);
    });

    test('a 9-digit valid ID with a landline shape is an ID (not keepable)', () {
      // 000000018 starts with 0, like a landline; the conservative reading wins.
      final m = detector.detect('מספר 000000018').single;
      expect(m.category, SensitiveCategory.israeliId);
      expect(m.keepable, isFalse);
    });
  });

  test('matches never overlap and are sorted', () {
    const text =
        'שלום דנה, ת"ז 123456782, כרטיס 4111111111111111, קוד 4829, '
        'טלפון 050-0000123, https://a.example/p/1?x=1 mail a@b.example';
    final matches = detector.detect(text);
    for (var i = 1; i < matches.length; i++) {
      expect(matches[i].start, greaterThanOrEqualTo(matches[i - 1].end));
    }
    expect(
      matches.map((m) => m.category).toSet(),
      containsAll(<SensitiveCategory>[
        SensitiveCategory.personName,
        SensitiveCategory.israeliId,
        SensitiveCategory.paymentCard,
        SensitiveCategory.oneTimeCode,
        SensitiveCategory.phone,
        SensitiveCategory.linkPath,
        SensitiveCategory.linkQuery,
        SensitiveCategory.email,
      ]),
    );
  });

  test('toString never shows the value', () {
    final m = detector.detect('ת"ז 123456782').single;
    expect(m.toString(), isNot(contains('123456782')));
  });

  test('2,000 characters are scanned quickly', () {
    final text = List.filled(40, 'שלום דנה, שלמו 12.90 ב-https://a.example/p?x=1 050-0000123 ').join();
    final watch = Stopwatch()..start();
    detector.detect(text.substring(0, 2000));
    expect(watch.elapsedMilliseconds, lessThan(200));
  });
}
