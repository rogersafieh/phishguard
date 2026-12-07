// NFR-14, FR-29: a message keeps its own direction in either interface.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/ui/content_direction.dart';

void main() {
  const rtl = TextDirection.rtl;
  const ltr = TextDirection.ltr;

  test('the first strong character decides', () {
    expect(contentDirection('שלום, your parcel', ltr), rtl);
    expect(contentDirection('Your parcel, שלום', rtl), ltr);
    expect(contentDirection('مرحبا', ltr), rtl);
  });

  test('leading neutrals are skipped', () {
    expect(contentDirection('  123 - https://x.test שלום', ltr), ltr);
    expect(contentDirection('  123 - !!! שלום x', ltr), rtl);
    expect(contentDirection('050-0000000 Hello', rtl), ltr);
  });

  test('a text with no strong character takes the interface direction', () {
    expect(contentDirection('', rtl), rtl);
    expect(contentDirection('', ltr), ltr);
    expect(contentDirection('123 456 !?', rtl), rtl);
    expect(contentDirection('123 456 !?', ltr), ltr);
  });
}
