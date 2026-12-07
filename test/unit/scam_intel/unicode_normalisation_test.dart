// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 006, T651: standards-compliant Unicode normalisation.
//
// The vectors were computed by CPython's unicodedata.normalize, an
// implementation independent of this one, by
// tool/scam_intel/generate_unicode_tables.py (which also generated the
// tables; `--check` proves both files are its output).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/unicode_data.g.dart' as ucd;
import 'package:phishguard/domain/scam_intel/unicode_normalisation.dart';

List<int> hex(String s) => [
  for (final h in s.split(' '))
    if (h.isNotEmpty) int.parse(h, radix: 16),
];

String show(List<int> cps) =>
    cps.map((c) => c.toRadixString(16).toUpperCase()).join(' ');

void main() {
  final lines = File(
    'test/unit/scam_intel/support/unicode_vectors.g.txt',
  ).readAsLinesSync();
  final rows = [
    for (final l in lines)
      if (l.startsWith('S|') || l.startsWith('Q|')) l.split('|'),
  ];

  group('generated tables', () {
    test('every entry the generator wrote is parsed', () {
      final (decompositions, exclusions, combining, folds) =
          parsedTableSizes();
      expect(decompositions, ucd.decompositionCount);
      expect(exclusions, ucd.compositionExclusionCount);
      expect(combining, ucd.combiningCodePointCount);
      expect(folds, ucd.caseFoldCount);
    });

    test('the vectors and the tables come from the same Unicode version', () {
      final version = lines.firstWhere((l) => l.startsWith('version|'));
      expect(version, 'version|$unicodeVersion');
    });

    test('the vector file holds both kinds of row', () {
      expect(rows.where((r) => r[0] == 'S').length, greaterThan(6000));
      expect(rows.where((r) => r[0] == 'Q').length, greaterThan(2000));
    });
  });

  group('conformance with an independent implementation', () {
    for (final kind in ['S', 'Q']) {
      test(kind == 'S' ? 'every code point a form changes' : 'random sequences (ordering, blocking, composition)', () {
        var checked = 0;
        final failures = <String>[];
        for (final r in rows.where((r) => r[0] == kind)) {
          final input = hex(r[1]);
          final expected = [
            for (var i = 2; i < 6; i++)
              if (r[i].isEmpty) input else hex(r[i]),
          ];
          final actual = [nfd(input), nfc(input), nfkd(input), nfkc(input)];
          for (var f = 0; f < 4; f++) {
            if (show(actual[f]) != show(expected[f])) {
              failures.add(
                '${['NFD', 'NFC', 'NFKD', 'NFKC'][f]}(${r[1]}) = ${show(actual[f])}, expected ${show(expected[f])}',
              );
            }
          }
          checked++;
        }
        expect(checked, greaterThan(2000));
        expect(failures.take(20), isEmpty, reason: '${failures.length} failures');
      });
    }
  });

  group('algorithm', () {
    test('Hangul syllables decompose and recompose algorithmically', () {
      // GA, GAG: L V and L V T.
      expect(nfd([0xAC00]), [0x1100, 0x1161]);
      expect(nfd([0xAC01]), [0x1100, 0x1161, 0x11A8]);
      expect(nfc([0x1100, 0x1161, 0x11A8]), [0xAC01]);
      expect(nfc([0xAC00, 0x11A8]), [0xAC01]);
    });

    test('a blocked mark does not compose', () {
      // a, grave (230), acute (230): the acute is blocked by the grave.
      expect(nfc([0x61, 0x300, 0x301]), [0xE0, 0x301]);
      // c, cedilla (202), acute (230): the acute is not blocked by the lower
      // class, so both compose (c with cedilla and acute).
      expect(nfc([0x63, 0x327, 0x301]), [0x1E09]);
    });

    test('canonical ordering is stable and linear for a long run of marks', () {
      final marks = [for (var i = 0; i < 20000; i++) if (i.isEven) 0x301 else 0x316];
      final sw = Stopwatch()..start();
      final out = nfd([0x61, ...marks]);
      sw.stop();
      // All class-220 marks (U+0316) move before the class-230 ones (U+0301).
      expect(out.sublist(1, 10001).every((c) => c == 0x316), isTrue);
      expect(out.sublist(10001).every((c) => c == 0x301), isTrue);
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });

    test('combining classes come from the tables', () {
      expect(combiningClass(0x41), 0);
      expect(combiningClass(0x301), 230);
      expect(combiningClass(0x5B0), 10); // Hebrew sheva
      expect(combiningClass(0x64B), 27); // Arabic fathatan
    });

    test('full case folding', () {
      expect(caseFold([0x1E9E]), [0x73, 0x73]); // capital sharp s
      expect(caseFold([0xDF]), [0x73, 0x73]);
      expect(caseFold([0x3C2]), [0x3C3]); // final sigma
      expect(caseFold([0x212A]), [0x6B]); // Kelvin sign
      expect(caseFold([0x130]), [0x69, 0x307]); // dotted capital I
      expect(caseFold([0x5D0]), [0x5D0]); // Hebrew has no case
    });
  });

  group('the matching pipeline over every code point', () {
    // The pipeline is a function on strings; these properties must hold for
    // every scalar value, not just for the examples in normalise_test.dart.
    late final sample = <int>[
      for (var cp = 0; cp < 0x110000; cp++)
        if (cp < 0xD800 || cp > 0xDFFF) cp,
    ];

    test('idempotent', () {
      // Every Unicode scalar value: 0x110000 minus 2,048 surrogates.
      expect(sample.length, 0x110000 - 0x800);
      final failures = <String>[];
      for (final cp in sample) {
        final once = normaliseForMatching(String.fromCharCode(cp));
        if (normaliseForMatching(once) != once) {
          failures.add(cp.toRadixString(16));
        }
      }
      expect(failures.take(20), isEmpty, reason: '${failures.length} failures');
    });

    test('closed under NFKC, and every code point it emits is kept by NFKC', () {
      final failures = <String>[];
      for (final cp in sample) {
        final out = normaliseForMatching(String.fromCharCode(cp)).runes.toList();
        if (show(nfkc(out)) != show(out)) failures.add(cp.toRadixString(16));
      }
      expect(failures.take(20), isEmpty, reason: '${failures.length} failures');
    });

    test('canonically equivalent inputs normalise identically', () {
      for (final (composed, decomposed) in [
        ('\u00E9', 'e\u0301'),
        ('\uAC01', '\u1100\u1161\u11A8'),
        ('\u0622', '\u0627\u0653'),
        ('\u1E0B\u0323', 'd\u0323\u0307'),
      ]) {
        expect(normaliseForMatching(composed), normaliseForMatching(decomposed));
      }
    });
  });
}
