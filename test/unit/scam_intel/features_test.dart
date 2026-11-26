// Feature 006: feature extraction. Synthetic inputs only.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart';
import 'package:phishguard/domain/scam_intel/features.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

import 'support/fixtures.dart';

Set<String> phones(String text) => extractPhones(foldIdentifierDigits(text));

// The extractor takes the ORIGINAL text and its normalised copy; most tests
// only need the original, and the engine computes the copy.
MessageFeatures feat(String original, WhatwgHostParser? parser) =>
    extractFeatures(original, normaliseForMatching(original), parser);

String _raw(String s) => s;

void main() {
  group('phone numbers to E.164', () {
    test('Israeli mobile in every common formatting', () {
      for (final s in [
        '0501234567',
        '050-1234567',
        '050 123 4567',
        '050.123.4567',
        '(050) 123-4567',
        '+972501234567',
        '+972-50-123-4567',
        '972501234567',
        '+972 (0) 50 123 4567',
      ]) {
        expect(phones('call $s now'), {'+972501234567'}, reason: s);
      }
    });

    test('Israeli landline and VoIP forms', () {
      expect(phones('03-1234567'), {'+97231234567'});
      expect(phones('077-1234567'), {'+972771234567'});
      expect(phones('+972-2-1234567'), {'+97221234567'});
    });

    test('digits in any supported digit system', () {
      expect(
        phones('\u0660\u0665\u0660-\u0661\u0662\u0663\u0664\u0665\u0666\u0667'),
        {'+972501234567'},
      );
      expect(
        phones('\uFF10\uFF15\uFF10\uFF11\uFF12\uFF13\uFF14\uFF15\uFF16\uFF17'),
        {'+972501234567'},
      );
    });

    test('a number differing by any digit is a different number', () {
      expect(phones('0501234568'), {'+972501234568'});
      expect(phones('0501234568'), isNot(contains('+972501234567')));
    });

    test('a valid-looking number inside a longer digit run yields nothing', () {
      expect(phones('0501234567890'), isEmpty);
      expect(phones('9990501234567'), isEmpty);
      expect(phones('05012345678'), isEmpty);
    });

    test('two numbers next to each other are both found', () {
      expect(phones('050-1234567 052-7654321'), {
        '+972501234567',
        '+972527654321',
      });
    });

    test('dates, amounts and short codes are not numbers', () {
      expect(
        phones('on 2026-11-25 pay 150.00 or *2345 or 05.12.2026'),
        isEmpty,
      );
    });

    test('a non-Israeli number is read only with its plus sign', () {
      expect(phones('+44 20 7946 0958'), {'+442079460958'});
      expect(phones('0044 20 7946 0958'), isEmpty);
    });

    test('at most maxCandidates runs are examined', () {
      final text = List.filled(maxCandidates + 20, '0501234567').join(' x ');
      expect(phones(text).length, 1);
      final many = List.generate(
        maxCandidates + 20,
        (i) => '05${(i % 8) + 1}123${1000 + i}',
      ).join(' x ');
      expect(phones(many).length, lessThanOrEqualTo(maxCandidates));
    });
  });

  group('link hosts (Feature 005 extraction, reused unmodified)', () {
    test('bare and scheme hosts are found and lowercased', () {
      final f = feat(
        _raw(
          'see HTTPS://Host-A.Synthetic.Example/x?y=1 and www.other.example',
        ),
        const FakeHostParser(),
      );
      expect(
        f.hostnames,
        containsAll(['host-a.synthetic.example', 'www.other.example']),
      );
      expect(f.linkCandidates, 2);
    });

    test(
      'without a parser, hostnames cannot be examined and that is reported',
      () {
        final f = feat(_raw('https://host-a.synthetic.example/'), null);
        expect(f.hostnames, isEmpty);
        expect(f.linkCandidates, 1);
        expect(f.hostParserAvailable, isFalse);
      },
    );

    test(
      'an invisible character inside a hostname is NOT removed: the hostname '
      'is left to the standards-based parser, never merged with another',
      () {
        final f = feat(
          'https://host-a.synth\u200Betic.example/',
          const FakeHostParser(),
        );
        expect(f.hostnames, isNot(contains('host-a.synthetic.example')));
      },
    );

    test('fullwidth dots and letters are not folded into a hostname', () {
      final f = feat(
        'https://host-a\uFF0Esynthetic\uFF0Eexample/',
        const FakeHostParser(),
      );
      expect(f.hostnames, isNot(contains('host-a.synthetic.example')));
    });

    test('a very long dotted token is handled in bounded time', () {
      final sw = Stopwatch()..start();
      feat(_raw('a.' * 9000), const FakeHostParser());
      feat(_raw('${'a' * 9000}.'), const FakeHostParser());
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });
  });

  group(
    'token clamping (the Feature 005 patterns are quadratic per token)',
    () {
      test('a host at the start of an over-long token is still found', () {
        final f = feat(
          _raw('https://host-a.synthetic.example/${'x' * 5000}'),
          const FakeHostParser(),
        );
        expect(f.hostnames, {'host-a.synthetic.example'});
      });

      test('an over-long token cannot make extraction slow', () {
        final sw = Stopwatch()..start();
        for (final s in ['a' * 20000, '1' * 20000, 'x.${'y' * 60}.' * 300]) {
          feat(_raw(s), const FakeHostParser());
        }
        sw.stop();
        expect(sw.elapsedMilliseconds, lessThan(1000));
      });
    },
  );

  group('amounts and languages', () {
    test('currency amounts in Hebrew, Arabic and English forms', () {
      for (final s in [
        '150 \u20AA',
        '\u20AA150',
        '150 \u05E9"\u05D7',
        '150 \u05E9\u05E7\u05DC\u05D9\u05DD',
        '150 NIS',
        '150 \u0634\u064A\u0643\u0644',
        '\u0661\u0665\u0660 \u0634\u064A\u0643\u0644',
      ]) {
        expect(feat(_raw(s), null).hasAmount, isTrue, reason: s);
      }
    });

    test('a bare number is not an amount', () {
      expect(feat(_raw('order 150 items'), null).hasAmount, isFalse);
    });

    test('languages need at least three letters of a script', () {
      expect(feat(_raw('abc'), null).languages, {DetectionLanguage.english});
      expect(feat(_raw('ab'), null).languages, isEmpty);
      expect(
        feat(
          _raw('abc \u05E9\u05DC\u05D5\u05DD \u0645\u0631\u062D\u0628\u0627'),
          null,
        ).languages,
        {
          DetectionLanguage.english,
          DetectionLanguage.hebrew,
          DetectionLanguage.arabic,
        },
      );
    });

    test('digits and links alone carry no language', () {
      expect(
        feat(_raw('050-1234567 https://x.example/'), null).languages,
        isEmpty,
      );
    });
  });

  group('phrase boundaries', () {
    test('a phrase matches at word boundaries only', () {
      expect(containsPhrase('please pay now', 'pay'), isTrue);
      expect(containsPhrase('payment due', 'pay'), isFalse);
      expect(containsPhrase('prepay now', 'pay'), isFalse);
      expect(containsPhrase('pay', 'pay'), isTrue);
      expect(containsPhrase('x pay, y', 'pay'), isTrue);
    });

    test('the second occurrence can satisfy the boundary', () {
      expect(containsPhrase('payment and pay.', 'pay'), isTrue);
    });

    test(
      'Hebrew prefix letters are a different word unless the rule lists them',
      () {
        const word = '\u05D3\u05D5\u05D0\u05E8';
        expect(containsPhrase('\u05DC$word', word), isFalse);
        expect(containsPhrase('\u05DC-$word', word), isTrue);
      },
    );

    test('surrogate pairs next to a phrase are handled', () {
      expect(containsPhrase('\u{1F600}pay\u{1F600}', 'pay'), isTrue);
      expect(containsPhrase('\u{1D400}pay', 'pay'), isFalse);
    });

    test('an empty phrase never matches', () {
      expect(containsPhrase('abc', ''), isFalse);
    });
  });
}
