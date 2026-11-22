// T065: the redaction helpers. These guard the log interceptor and the
// defensive re-truncation of server-supplied evidence snippets
// (cite `data-model.md: RiskReason.evidenceSnippet` — max 120 chars).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/redact.dart';

void main() {
  group('maskDigits', () {
    test('masks runs of two or more digits, preserving length', () {
      expect(maskDigits('קוד 123456'), 'קוד ******');
      expect(maskDigits('כרטיס 4580123412341234'),
          'כרטיס ****************');
    });

    test('leaves a lone digit intact', () {
      expect(maskDigits('עד 3 בחודש'), 'עד 3 בחודש');
      expect(maskDigits('1'), '1');
    });

    test('masks every run in a string independently', () {
      expect(maskDigits('12 ו-345 ו-6'), '** ו-*** ו-6');
    });

    test('is a no-op for text without digits', () {
      expect(maskDigits('אין כאן ספרות'), 'אין כאן ספרות');
      expect(maskDigits(''), '');
    });
  });

  group('maskEmail', () {
    test('keeps the first character and the domain', () {
      expect(maskEmail('jane.doe@example.com'), 'j***@example.com');
    });

    test('masks several addresses in one string', () {
      expect(
        maskEmail('a@x.com, bob@y.co.il'),
        'a***@x.com, b***@y.co.il',
      );
    });

    test('over-masks rather than under-masks adjacent punctuation', () {
      // The local-part character class includes `-`, so a hyphen touching the
      // address is absorbed into the mask. That errs toward hiding more than
      // necessary, which is the right direction for a privacy helper.
      expect(maskEmail('ו-bob@y.co.il'), 'ו-***@y.co.il');
    });

    test('no local part survives masking', () {
      expect(maskEmail('jane.doe@example.com'), isNot(contains('ane.doe')));
      expect(maskEmail('secret.user@bank.example'), isNot(contains('ecret')));
    });

    test('is a no-op without an address', () {
      expect(maskEmail('אין כאן אימייל'), 'אין כאן אימייל');
    });
  });

  group('maskPhone', () {
    test('keeps only the last two digits of a phone-like run', () {
      // The match class includes whitespace, so the space before the number is
      // absorbed into the mask — again over-masking rather than under-masking.
      expect(maskPhone('התקשרו 050-123-4567'), 'התקשרו***67');
    });

    test('handles an international prefix and parentheses', () {
      expect(maskPhone('+972 (3) 123-4567'), '***67');
    });

    test('no full number survives masking', () {
      for (final input in <String>[
        '050-123-4567',
        '+972 3 1234567',
        '03-1234567',
      ]) {
        final masked = maskPhone(input);
        final digits = masked.replaceAll(RegExp(r'\D'), '');
        expect(digits.length, lessThanOrEqualTo(2), reason: input);
      }
    });

    test('leaves a short digit run alone', () {
      expect(maskPhone('123456'), '123456');
    });
  });

  group('truncateSnippet', () {
    test('returns input unchanged at or below the limit', () {
      expect(truncateSnippet('abc', 10), 'abc');
      expect(truncateSnippet('abcde', 5), 'abcde');
    });

    test('truncates with a single ellipsis and never exceeds the limit', () {
      final out = truncateSnippet('a' * 200, 120);
      expect(out.length, 120);
      expect(out.endsWith('…'), isTrue);
      expect(out.substring(0, 119), 'a' * 119);
    });

    test('enforces the 120-character evidence-snippet bound', () {
      // data-model.md §1.5: evidenceSnippet is at most 120 characters.
      expect(truncateSnippet('ש' * 500, 120).length, lessThanOrEqualTo(120));
    });

    test('handles a limit of one', () {
      expect(truncateSnippet('abc', 1), '…');
    });
  });
}
