// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T909: the UPU S10 check digit, as documented (research R2).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/references/formats.dart';

void main() {
  test("the standard's worked example: 47312482 gives S = 200 and C = 9", () {
    expect(s10CheckDigit('47312482'), 9);
  });

  test("the page's identifier RR 28704377 5 IN: S = 231, C = 11 becomes 5", () {
    expect(s10CheckDigit('28704377'), 5);
    expect(checkS10('RR287043775IN'), isA<FormatMatches>());
  });

  test('C = 10 becomes 0', () {
    // Search for a serial whose raw value is 10 (S mod 11 == 1).
    const weights = [8, 6, 4, 2, 3, 5, 9, 7];
    for (var n = 0; n < 1000; n++) {
      final serial = n.toString().padLeft(8, '0');
      var s = 0;
      for (var i = 0; i < 8; i++) {
        s += int.parse(serial[i]) * weights[i];
      }
      if (s % 11 == 1) {
        expect(s10CheckDigit(serial), 0, reason: serial);
        return;
      }
    }
    fail('no serial with S mod 11 == 1 found');
  });

  test('a single-digit change is caught unless the standard maps both to one digit', () {
    // The documented mapping writes 11 as 5, so a change that moves the raw
    // value between 5 and 11 keeps the check digit. That is the standard's
    // property, not the app's; every other change is caught.
    const valid = 'RR123456785ZZ';
    expect(checkS10(valid), isA<FormatMatches>());
    var caught = 0;
    var collisions = 0;
    for (var i = 2; i < 10; i++) {
      for (var d = 0; d < 10; d++) {
        final changed = valid.replaceRange(i, i + 1, '$d');
        if (changed == valid) continue;
        final r = checkS10(changed);
        if (s10CheckDigit(changed.substring(2, 10)) == 5) {
          expect(r, isA<FormatMatches>(), reason: changed);
          collisions++;
        } else {
          expect(r, isA<FormatMismatch>(), reason: changed);
          expect((r as FormatMismatch).reason, FormatMismatchReason.checkDigit);
          caught++;
        }
      }
    }
    expect(caught, greaterThan(collisions * 5));
  });

  test('a value without the S10 shape has no documented format', () {
    for (final v in ['12345678901', 'RR12345678ZZ', 'R1234567855ZZ', '', '99900012345']) {
      expect(checkS10(v), isA<NoDocumentedFormat>(), reason: v);
    }
  });

  test('the result names its source', () {
    final r = checkS10('RR123456785ZZ') as FormatMatches;
    expect(r.standard.id, 'UPU-S10');
    expect(r.standard.source, contains('S10'));
  });

  test('a serial that is not eight digits is refused', () {
    expect(() => s10CheckDigit('1234567'), throwsArgumentError);
    expect(() => s10CheckDigit('1234567a'), throwsArgumentError);
  });
}
