// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 006: the normalisation pipeline, pinned with explicit code points.
//
// All non-ASCII input is written as \u escapes so no source file holds
// bidirectional text, and so each case is a code-point statement.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';

String n(String s) => normaliseForMatching(s);

void main() {
  group('golden table (a change here is a change to every rule)', () {
    // (name, input, expected)
    final cases = <(String, String, String)>[
      ('ascii case fold', 'Hello WORLD', 'hello world'),
      ('whitespace runs and ends', '  a \t\n b\u00A0\u00A0c  ', 'a b c'),
      ('compat spaces', 'a\u2003b\u3000c\u202Fd', 'a b c d'),
      (
        'fullwidth letters and digits',
        '\uFF21\uFF42\uFF43\uFF11\uFF12',
        'abc12',
      ),
      ('fullwidth dot in a host', 'example\uFF0Ecom', 'example.com'),
      ('latin ligatures', '\uFB01\uFB02\uFB03', 'fiflffi'),
      ('math bold letters', '\u{1D400}\u{1D41A}\u{1D7D8}', 'Aa0'.toLowerCase()),
      ('math monospace digits', '\u{1D7F6}\u{1D7FF}', '09'),
      // Invisible and bidi characters are removed.
      ('zero width inside a word', 'pa\u200By\u200Cpa\u200Dl\u2060', 'paypal'),
      ('bom and soft hyphen', '\uFEFFpay\u00ADment', 'payment'),
      (
        'bidi overrides and isolates',
        '\u202Eabc\u202C \u2066def\u2069',
        'abc def',
      ),
      ('lrm rlm alm', 'a\u200Eb\u200Fc\u061Cd', 'abcd'),
      ('variation selector and tag', 'a\uFE0Fb\u{E0041}c', 'abc'),
      ('control characters', 'a\u0000b\u0007c\u007Fd', 'abcd'),
      ('unpaired surrogate', 'a\uD800b', 'ab'),
      // Hebrew.
      (
        'hebrew points removed',
        '\u05E9\u05B8\u05C1\u05DC\u05D5\u05B9\u05DD',
        '\u05E9\u05DC\u05D5\u05DD',
      ),
      ('hebrew cantillation removed', '\u05D0\u0591\u05D1', '\u05D0\u05D1'),
      (
        'hebrew final letters kept',
        '\u05DD\u05DE\u05DF\u05E0',
        '\u05DD\u05DE\u05DF\u05E0',
      ),
      (
        'geresh and gershayim',
        '\u05D2\u05F3 \u05E9\u05F4\u05D7',
        "\u05D2' \u05E9\"\u05D7",
      ),
      (
        'maqaf to hyphen',
        '\u05DC\u05BE\u05D3\u05D5\u05D0\u05E8',
        '\u05DC-\u05D3\u05D5\u05D0\u05E8',
      ),
      ('hebrew presentation shin', '\uFB2A\uFB49', '\u05E9\u05E9'),
      ('hebrew presentation alef lamed', '\uFB4F', '\u05D0\u05DC'),
      // Arabic.
      (
        'arabic tashkeel removed',
        '\u062F\u064E\u0641\u0652\u0639',
        '\u062F\u0641\u0639',
      ),
      (
        'arabic tatweel removed',
        '\u062F\u0640\u0640\u0641\u0639',
        '\u062F\u0641\u0639',
      ),
      (
        'arabic alef variants folded',
        '\u0622\u0623\u0625',
        '\u0627\u0627\u0627',
      ),
      ('alef maksura to yeh', '\u0649', '\u064A'),
      ('ta marbuta kept', '\u0629', '\u0629'),
      (
        'arabic presentation forms b',
        '\uFE8D\uFEDF\uFEE3\uFEE8',
        '\u0627\u0644\u0645\u0646',
      ),
      ('lam alef ligature', '\uFEFB', '\u0644\u0627'),
      ('arabic punctuation', '\u060C\u061B\u061F', ',;?'),
      (
        'arabic-indic digits',
        '\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667\u0668\u0669',
        '0123456789',
      ),
      ('extended arabic-indic digits', '\u06F0\u06F1\u06F9', '019'),
      ('arabic decimal and thousands', '1\u066C000\u066B50', '1,000.50'),
      // Dashes and quotes.
      ('dashes', 'a\u2010b\u2013c\u2014d\u2212e', 'a-b-c-d-e'),
      ('curly quotes', '\u2018a\u2019 \u201Cb\u201D', '\'a\' "b"'),
      // T651: standard NFKC and full case folding cover what the former
      // subset did not.
      ('superscript and circled digits', '\u00B2\u2460', '21'),
      ('arabic presentation forms a', '\uFB8E\uFDF2', '\u06A9\u0627\u0644\u0644\u0647'),
      ('hebrew presentation forms decompose, points removed', '\uFB2E\uFB4B\uFB1D', '\u05D0\u05D5\u05D9'),
      ('composed and decomposed latin are equal', 'cafe\u0301', 'caf\u00E9'),
      ('composed and decomposed arabic are equal', '\u0627\u0653', '\u0627'),
      ('hangul jamo compose', '\u1100\u1161', '\uAC00'),
      ('sharp s and final sigma fold', 'STRA\u1E9EE \u03A3\u03BF\u03C2', 'strasse \u03C3\u03BF\u03C3'),
      ('dotted capital i', '\u0130STANBUL', 'istanbul'),
      ('kelvin and ohm signs', '\u212A\u2126', 'k\u03C9'),
      ('isolated tashkeel forms are removed like tashkeel', '\u062F\uFE76\u0641\uFE70', '\u062F\u0641'),
    ];
    for (final (name, input, expected) in cases) {
      test(name, () => expect(n(input), expected));
    }
  });

  group('properties', () {
    test('idempotent', () {
      for (final s in [
        'Pa\u200Byp\u0640al \uFB2A \u0660\u0661',
        '  \u05E9\u05B8\u05DC\u05D5\u05DD  ',
        '\uFF21\uFF22 \u{1D400}',
      ]) {
        expect(n(n(s)), n(s));
      }
    });

    test('empty and whitespace-only inputs', () {
      expect(n(''), '');
      expect(n(' \t\n\u00A0\u200B '), '');
    });

    test('a zero-width character cannot split a phrase apart', () {
      expect(n('pay\u200Bment'), n('payment'));
    });

    test('digits written in any supported system normalise equally', () {
      expect(n('\u0660\u0665\u0660'), '050');
      expect(n('\u06F0\u06F5\u06F0'), '050');
      expect(n('\uFF10\uFF15\uFF10'), '050');
    });

    test('NO cross-script confusable folding (plan \u00A73 step 8)', () {
      // Cyrillic a (U+0430) is not folded to Latin a: lookalikes are FR-24's job.
      expect(n('p\u0430ypal'), isNot('paypal'));
    });
  });

  group('bounds', () {
    test('a short input is returned untouched', () {
      final (text, truncated) = boundInput('abc');
      expect(text, 'abc');
      expect(truncated, isFalse);
    });

    test('a long input is truncated to the bound', () {
      final (text, truncated) = boundInput('a' * (maxInputCodeUnits + 500));
      expect(text.length, maxInputCodeUnits);
      expect(truncated, isTrue);
    });

    test('truncation never splits a surrogate pair', () {
      final input = '${'a' * (maxInputCodeUnits - 1)}\u{1F600}xyz';
      final (text, truncated) = boundInput(input);
      expect(truncated, isTrue);
      expect(text.length, maxInputCodeUnits - 1);
      expect(() => n(text), returnsNormally);
    });

    test('a pathological input is processed in linear time', () {
      final sw = Stopwatch()..start();
      n('\u200B' * 20000);
      n('a\u0301' * 10000);
      n('\u202E' * 20000);
      n('\uFB2A' * 20000);
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });

  group('keeping line breaks (used only by the clause logic)', () {
    String k(String s) => normaliseForMatching(s, keepLineBreaks: true);

    test('a run of line terminators becomes one line feed', () {
      expect(k('a\nb'), 'a\nb');
      expect(k('a \r\n\r\n b'), 'a\nb');
      expect(k('a\u2028b'), 'a\nb');
      expect(k('a\u0085b'), 'a\nb');
    });

    test('leading and trailing line breaks are dropped', () {
      expect(k('\n\n a b \n'), 'a b');
    });

    test('ordinary whitespace still collapses to one space', () {
      expect(k('a \t  b'), 'a b');
    });

    test('the DEFAULT form is unchanged: a line break is a space', () {
      expect(normaliseForMatching('a\nb'), 'a b');
      expect(normaliseForMatching('a \r\n\r\n b'), 'a b');
    });

    test('everything else folds the same way in both forms', () {
      const s = 'Ex\u200Bample \uFF21\uFF22 \u05E9\u05B0\u05C1\u05DC\u05D5\u05DD';
      expect(k(s), normaliseForMatching(s));
    });
  });
}
