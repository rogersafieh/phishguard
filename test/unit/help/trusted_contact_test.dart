// Feature 014 (FR-32), T003: trusted contact validation.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/help/help_content.dart';
import 'package:phishguard/domain/help/trusted_contact.dart';

void main() {
  group('normalizePhone', () {
    test('accepts mobile and landline numbers, removing separators', () {
      expect(normalizePhone('0501234567'), '0501234567');
      expect(normalizePhone('050-123-4567'), '0501234567');
      expect(normalizePhone(' 050 123 4567 '), '0501234567');
      expect(normalizePhone('03-1234567'), '031234567');
      expect(normalizePhone('+972 50 123 4567'), '+972501234567');
    });

    test('refuses what is not an Israeli phone number', () {
      expect(normalizePhone(''), isNull);
      expect(normalizePhone('12345'), isNull);
      expect(normalizePhone('0001234567'), isNull);
      expect(normalizePhone('05012345678901'), isNull);
      expect(normalizePhone('050123456a'), isNull);
      expect(normalizePhone('tel:0501234567'), isNull);
      expect(normalizePhone('+9720501234567'), isNull);
    });
  });

  test('tryCreate trims the name and needs both parts valid', () {
    final contact = TrustedContact.tryCreate('  דנה  ', '050-1234567');
    expect(contact?.name, 'דנה');
    expect(contact?.phone, '0501234567');
    expect(TrustedContact.tryCreate('   ', '0501234567'), isNull);
    expect(TrustedContact.tryCreate('דנה', '123'), isNull);
    expect(
      TrustedContact.tryCreate('a' * (kTrustedNameMaxLength + 1), '0501234567'),
      isNull,
    );
  });

  test('the official numbers are 119 and 100, digits only', () {
    final numbers = {for (final c in kOfficialContacts) c.id: c.number};
    expect(numbers, {'cyber': '119', 'police': '100'});
  });

  test('every help text exists in Hebrew and English', () {
    for (final step in kHelpSteps) {
      expect(step.he.trim(), isNotEmpty);
      expect(step.en.trim(), isNotEmpty);
    }
    for (final c in kOfficialContacts) {
      expect(c.name.en.trim(), isNotEmpty);
      expect(c.whenToCall.he.trim(), isNotEmpty);
    }
  });
}
