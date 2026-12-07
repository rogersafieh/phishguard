// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T900: presentation-only bidi isolation of links and redaction
// placeholders in right-to-left text (NFR-14). The evidence never changes:
// removing the isolates gives back the input exactly.

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/core/utils/bidi.dart';

final String lri = String.fromCharCode(0x2066);
final String fsi = String.fromCharCode(0x2068);
final String pdi = String.fromCharCode(0x2069);

String strip(String s) => s.replaceAll(RegExp('[\u2066-\u2069]'), '');

const sanitised = 'לתשלום: https://parcel-il.example/[נתיב קישור הוסר][פרטי קישור הוסרו] או התקשרו 050-0000123 [מספר זהות הוסר]';

/// The left edge of the glyph at [index] in [painter], laid out on one line
/// in a right-to-left paragraph.
double leftOf(TextPainter painter, int index) => painter
    .getBoxesForSelection(TextSelection(baseOffset: index, extentOffset: index + 1))
    .single
    .left;

TextPainter layout(String text) => TextPainter(
      text: TextSpan(text: text, style: const TextStyle(fontSize: 10)),
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: 100000);

void main() {
  group('isolateForDisplay', () {
    test('a link and its attached placeholders form one left-to-right isolate', () {
      final shown = isolateForDisplay(sanitised);
      expect(
        shown,
        'לתשלום: ${lri}https://parcel-il.example/$fsi[נתיב קישור הוסר]$pdi$fsi[פרטי קישור הוסרו]$pdi$pdi או התקשרו 050-0000123 $fsi[מספר זהות הוסר]$pdi',
      );
    });

    test('removing the isolates gives back the evidence exactly', () {
      for (final text in [
        sanitised,
        '',
        'no links here',
        'שלום [שם הוסר], הקישור https://a.example/x.',
        '(https://a.example/[link path removed]), then https://b.test',
        'Hi [name removed], see https://a.example/[link path removed]?x=[link details removed]#frag',
        'http://[::1]/ and HTTPS://UPPER.EXAMPLE/Path',
        'https://',
        'כתובת: https://מבחן.example/נתיב',
        '[' * 3 + ']' * 3,
      ]) {
        expect(strip(isolateForDisplay(text)), text, reason: text);
      }
    });

    test('the isolates it adds are balanced', () {
      final shown = isolateForDisplay('${sanitised * 3} https://x.example/[a] [b]');
      final opened = RegExp('[\u2066\u2068]').allMatches(shown).length;
      expect(RegExp(pdi).allMatches(shown).length, opened);
    });

    test('sentence punctuation after a link stays outside its isolate', () {
      expect(isolateForDisplay('ראו https://a.example/x.'), 'ראו ${lri}https://a.example/x$pdi.');
      expect(isolateForDisplay('(https://a.example)'), '(${lri}https://a.example$pdi)');
    });

    test('a placeholder after a space is not part of the link', () {
      expect(
        isolateForDisplay('https://a.example [קוד הוסר]'),
        '${lri}https://a.example$pdi $fsi[קוד הוסר]$pdi',
      );
    });

    test('a directional control from the message ends the link, so no isolate holds one', () {
      final rlo = String.fromCharCode(0x202E);
      final text = 'https://a.example/${rlo}evil';
      final shown = isolateForDisplay(text);
      expect(shown, '${lri}https://a.example/$pdi${rlo}evil');
      expect(strip(shown), text);
    });

    test('a bracketed token holding a directional control is left alone', () {
      final text = '[a${String.fromCharCode(0x202E)}b]';
      expect(isolateForDisplay(text), text);
    });
  });

  group('laid out in a right-to-left paragraph', () {
    test('without isolates the removed path is drawn left of the scheme (the defect)', () {
      final painter = layout(sanitised);
      final scheme = sanitised.indexOf('https');
      final path = sanitised.indexOf('[נתיב');
      expect(leftOf(painter, path), lessThan(leftOf(painter, scheme)));
    });

    test('with isolates the link reads left to right, scheme, host, then the removed path', () {
      final shown = isolateForDisplay(sanitised);
      final painter = layout(shown);
      final scheme = shown.indexOf('https');
      final host = shown.indexOf('parcel-il');
      final path = shown.indexOf('[נתיב');
      final query = shown.indexOf('[פרטי');
      expect(leftOf(painter, scheme), lessThan(leftOf(painter, host)));
      expect(leftOf(painter, host), lessThan(leftOf(painter, path)));
      expect(leftOf(painter, path), lessThan(leftOf(painter, query)));
      // The Hebrew before the link stays to its right.
      expect(leftOf(painter, shown.indexOf('לתשלום')), greaterThan(leftOf(painter, query)));
    });
  });
}
