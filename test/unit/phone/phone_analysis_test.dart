// Feature 016 (FR-34): what the format of a phone number tells.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/phone/phone_analysis.dart';
import 'package:phishguard/domain/phone/phone_content.dart';

PhoneKind? kindOf(String input) => analysePhoneNumber(input).kind;

List<String> codes(PhoneAnalysis a) =>
    a.findings.map((f) => f.code).toList(growable: false);

void main() {
  group('Israeli mobile numbers', () {
    for (final input in <String>[
      '0501234567',
      '050-1234567',
      '050-123-4567',
      '050 123 4567',
      '(050) 123-4567',
      '052.123.4567',
      '+972501234567',
      '+972-50-123-4567',
      '00972501234567',
      '972501234567',
    ]) {
      test('"$input" is a mobile number', () {
        final a = analysePhoneNumber(input);
        expect(a.kind, PhoneKind.israeliMobile);
        expect(a.display, matches(RegExp(r'^05\d-\d{7}$')));
      });
    }

    test('is shown in the national form', () {
      expect(analysePhoneNumber('+972 54 765 4321').display, '054-7654321');
    });

    test('an Arabic-Indic keyboard reads the same as a Latin one', () {
      // Digits U+0660..U+0669 spell 0501234567.
      final arabic = String.fromCharCodes(<int>[
        0x0660, 0x0665, 0x0660, 0x0661, 0x0662, 0x0663, 0x0664, 0x0665, //
        0x0666, 0x0667,
      ]);
      expect(analysePhoneNumber(arabic).kind, PhoneKind.israeliMobile);
      expect(analysePhoneNumber(arabic).display, '050-1234567');
    });

    test('zero-width and direction marks carried by a copy are ignored', () {
      final marked =
          '${String.fromCharCode(0x200F)}050-1234567'
          '${String.fromCharCode(0x2069)}';
      expect(kindOf(marked), PhoneKind.israeliMobile);
    });
  });

  group('country code written the usual wrong ways', () {
    test('+972 followed by a 0 drops the 0 and says so', () {
      final a = analysePhoneNumber('+972 (0) 50-123-4567');
      expect(a.kind, PhoneKind.israeliMobile);
      expect(codes(a), contains('extra-zero'));
    });

    test('+972050... also drops the 0', () {
      final a = analysePhoneNumber('+9720501234567');
      expect(a.kind, PhoneKind.israeliMobile);
      expect(codes(a), contains('extra-zero'));
    });

    test('00972 and bare 972 say the + was added', () {
      expect(codes(analysePhoneNumber('00972501234567')), contains('no-plus'));
      expect(codes(analysePhoneNumber('972501234567')), contains('no-plus'));
    });

    test('a plain +972 number has neither note', () {
      final a = analysePhoneNumber('+972501234567');
      expect(codes(a), isNot(contains('extra-zero')));
      expect(codes(a), isNot(contains('no-plus')));
    });
  });

  group('other Israeli formats', () {
    test('landlines in the five area codes', () {
      for (final input in <String>[
        '02-5551234',
        '03-5551234',
        '04-5551234',
        '08-5551234',
        '09-5551234',
        '+97235551234',
      ]) {
        expect(kindOf(input), PhoneKind.israeliLandline, reason: input);
      }
      expect(analysePhoneNumber('035551234').display, '03-5551234');
    });

    test('an area code Israel does not use is not read as a landline', () {
      expect(analysePhoneNumber('05-5551234').isRecognised, isFalse);
      expect(analysePhoneNumber('06-5551234').isRecognised, isFalse);
      expect(analysePhoneNumber('01-5551234').isRecognised, isFalse);
    });

    test('072 to 079 are not tied to a place', () {
      for (final input in <String>[
        '072-1234567',
        '073-1234567',
        '074-1234567',
        '076-1234567',
        '077-1234567',
        '078-1234567',
        '079-1234567',
      ]) {
        expect(kindOf(input), PhoneKind.israeliVirtual, reason: input);
      }
    });

    test('070 and 071 are not in that range', () {
      expect(analysePhoneNumber('070-1234567').isRecognised, isFalse);
      expect(analysePhoneNumber('071-1234567').isRecognised, isFalse);
    });

    test('1-800, 1-700 and 1-900', () {
      expect(kindOf('1-800-123-456'), PhoneKind.tollFree);
      expect(kindOf('1800123456'), PhoneKind.tollFree);
      expect(kindOf('1-700-123-456'), PhoneKind.sharedCost);
      expect(kindOf('1-900-123-456'), PhoneKind.premiumRate);
      expect(analysePhoneNumber('1800123456').display, '1-800-123-456');
    });

    test('another 1-xxx service prefix is not guessed', () {
      expect(analysePhoneNumber('1-500-123-456').isRecognised, isFalse);
    });

    test('short service numbers start with a star', () {
      expect(kindOf('*2200'), PhoneKind.shortServiceNumber);
      expect(kindOf('*123'), PhoneKind.shortServiceNumber);
      expect(analysePhoneNumber('*2200').display, '*2200');
      expect(analysePhoneNumber('*').isRecognised, isFalse);
      expect(analysePhoneNumber('*1').isRecognised, isFalse);
      expect(analysePhoneNumber('*123456').isRecognised, isFalse);
      expect(
        analysePhoneNumber('*12a4').problem,
        PhoneProblem.invalidCharacters,
      );
    });

    test('3 to 6 digits with no prefix is a short number', () {
      expect(kindOf('100'), PhoneKind.shortNumber);
      expect(kindOf('37373'), PhoneKind.shortNumber);
      expect(kindOf('123456'), PhoneKind.shortNumber);
      expect(analysePhoneNumber('12').isRecognised, isFalse);
      expect(analysePhoneNumber('1234567').isRecognised, isFalse);
    });
  });

  group('numbers from outside Israel', () {
    test('a United Kingdom number', () {
      final a = analysePhoneNumber('+44 7911 123456');
      expect(a.kind, PhoneKind.international);
      expect(a.countryCode, '44');
      expect(a.display, '+447911123456');
    });

    test('longer codes win over shorter ones', () {
      expect(analysePhoneNumber('+971501234567').countryCode, '971');
      expect(analysePhoneNumber('+212612345678').countryCode, '212');
      expect(analysePhoneNumber('+12025550100').countryCode, '1');
    });

    test('Palestinian territories (+970) are not read as Israel (+972)', () {
      final a = analysePhoneNumber('+970591234567');
      expect(a.kind, PhoneKind.international);
      expect(a.countryCode, '970');
    });

    test('an unknown country code is still foreign, without a name', () {
      final a = analysePhoneNumber('+998 90 123 45 67');
      expect(a.kind, PhoneKind.international);
      expect(a.countryCode, isNull);
    });

    test('00 works like +', () {
      final a = analysePhoneNumber('0044 7911 123456');
      expect(a.kind, PhoneKind.international);
      expect(codes(a), contains('no-plus'));
    });

    test('too short or longer than 15 digits is not a number', () {
      expect(analysePhoneNumber('+44123').isRecognised, isFalse);
      expect(analysePhoneNumber('+441234567890123456').isRecognised, isFalse);
    });

    test('every named country code has a name in both languages', () {
      for (final code in kNamedCountryCodes) {
        final name = kCountryNames[code];
        expect(name, isNotNull, reason: code);
        expect(name!.he.trim(), isNotEmpty);
        expect(name.en.trim(), isNotEmpty);
      }
      expect(kCountryNames.length, kNamedCountryCodes.length);
    });
  });

  group('text that is not a number', () {
    test('empty and blank', () {
      expect(analysePhoneNumber('').problem, PhoneProblem.empty);
      expect(analysePhoneNumber('   ').problem, PhoneProblem.empty);
    });

    test('letters and symbols', () {
      expect(
        analysePhoneNumber('050-abc4567').problem,
        PhoneProblem.invalidCharacters,
      );
      expect(
        analysePhoneNumber('call me').problem,
        PhoneProblem.invalidCharacters,
      );
      expect(
        analysePhoneNumber('050+1234567').problem,
        PhoneProblem.invalidCharacters,
      );
    });

    test('a text longer than a number', () {
      expect(
        analysePhoneNumber('0' * (kMaxPhoneInputLength + 1)).problem,
        PhoneProblem.tooLong,
      );
    });

    test('the wrong number of digits', () {
      expect(analysePhoneNumber('050123456').isRecognised, isFalse);
      expect(analysePhoneNumber('05012345678').isRecognised, isFalse);
      expect(analysePhoneNumber('0').problem, PhoneProblem.unrecognisedFormat);
      expect(analysePhoneNumber('+').problem, PhoneProblem.unrecognisedFormat);
    });

    test('a link or an email address is not a number', () {
      expect(analysePhoneNumber('https://a.example/1').isRecognised, isFalse);
      expect(analysePhoneNumber('a@b.example').isRecognised, isFalse);
    });
  });

  group('what the result claims', () {
    test('a recognised number always ends with the two limitations', () {
      for (final input in <String>[
        '0501234567',
        '03-5551234',
        '+447911123456',
        '1-800-123-456',
        '*2200',
        '37373',
      ]) {
        final a = analysePhoneNumber(input);
        final limits = a.limitations.map((f) => f.code).toList();
        expect(limits, <String>['spoofing', 'format-only'], reason: input);
        expect(a.findings.last.isLimitation, isTrue);
        expect(a.observations, isNotEmpty);
      }
    });

    test('a number that could not be read has no findings', () {
      expect(analysePhoneNumber('abc').findings, isEmpty);
    });

    test('every code the analysis can produce has text in both languages', () {
      final inputs = <String>[
        '0501234567',
        '03-5551234',
        '072-1234567',
        '1800123456',
        '1700123456',
        '1900123456',
        '*2200',
        '37373',
        '+447911123456',
        '+972 (0) 501234567',
        '00972501234567',
      ];
      final seen = <String>{};
      for (final input in inputs) {
        seen.addAll(codes(analysePhoneNumber(input)));
      }
      for (final code in seen) {
        final text = kPhoneFindingText[code];
        expect(text, isNotNull, reason: code);
        expect(text!.he.trim(), isNotEmpty, reason: code);
        expect(text.en.trim(), isNotEmpty, reason: code);
      }
    });

    test('every kind and every problem has text in both languages', () {
      for (final kind in PhoneKind.values) {
        expect(kPhoneKindTitle[kind], isNotNull, reason: '$kind');
      }
      for (final problem in PhoneProblem.values) {
        expect(kPhoneProblemText[problem], isNotNull, reason: '$problem');
      }
    });

    test('no sentence calls a number a scam or safe', () {
      final banned = <RegExp>[
        RegExp(r'\bis (a )?scam\b', caseSensitive: false),
        RegExp(r'\bis safe\b', caseSensitive: false),
        RegExp(r'\bis (a )?fraud', caseSensitive: false),
        RegExp('בטוח'),
        RegExp('הונאה מוכחת'),
      ];
      for (final entry in kPhoneFindingText.entries) {
        for (final text in <String>[entry.value.he, entry.value.en]) {
          for (final pattern in banned) {
            expect(pattern.hasMatch(text), isFalse, reason: entry.key);
          }
        }
      }
    });
  });
}
