// Dense test tables with synthetic message text.
// ignore_for_file: lines_longer_than_80_chars

// Feature 006 (round 15): clause-scoped conditions. A blocker (a negation, a
// reported-speech cue, an in-application cue) cancels a request ONLY inside
// the clause that holds the request; it is never a message-wide veto. The
// words are neutral synthetic tokens so that the mechanism is tested apart
// from any campaign wording.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/scam_intel/features.dart'
    show maskQuotedSpans, splitClauses;
import 'package:phishguard/domain/scam_intel/pack.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

import 'support/fixtures.dart';

Map<String, Object?> clausePack({
  List<String> blockedBy = const ['neg', 'rep'],
  List<Map<String, Object?>>? extraConditions,
  List<Map<String, Object?>>? lexicons,
}) => defaultPack(
  lexicons:
      lexicons ??
      [
        lexicon('req', {
          'en': ['zq request', 'zq ask'],
          'he': ['\u05D1\u05E7\u05E9\u05D4 \u05D6\u05E7'],
        }),
        lexicon('neg', {
          'en': ['zq never'],
          'he': ['\u05DC\u05E2\u05D5\u05DC\u05DD \u05D6\u05E7'],
        }),
        lexicon('rep', {
          'en': ['zq reported'],
        }),
        lexicon('app', {
          'en': ['zq inapp'],
        }),
      ],
  rules: [
    rule(
      'req-rule',
      tier: 'B',
      campaign: null,
      all: [clause('req', blockedBy), ...?extraConditions],
      distinguishing: 'synthetic: a request, not a warning',
    ),
  ],
);

void main() {
  final engine = engineFor(clausePack());

  bool matches(String text, [ScamCheckOutcome Function(String)? run]) {
    final o = (run ?? engine.check)(text);
    expect(o, isA<ScamCheckReport>(), reason: o.toString());
    return (o as ScamCheckReport).findings.isNotEmpty;
  }

  group('a blocker cancels a request only inside its own clause', () {
    test('a request with no blocker matches', () {
      expect(matches('hello zq request now'), isTrue);
    });

    test('a blocker BEFORE the request, in the same clause, cancels it', () {
      expect(matches('we zq never say zq request'), isFalse);
    });

    test('a blocker AFTER the request, in the same clause, cancels it too', () {
      expect(matches('zq request is something we zq never do'), isFalse);
    });

    test('a blocker in ANOTHER sentence does not veto the request', () {
      expect(matches('zq never share this. zq request'), isTrue);
      expect(matches('zq request. zq never share this'), isTrue);
    });

    test('each clause terminator separates clauses', () {
      for (final sep in [
        '. ',
        '! ',
        '? ',
        '; ',
        '\n',
        '\r\n',
        ' but ',
        ' however ',
        ' \u05D0\u05D1\u05DC ',
        ' \u05D0\u05D5\u05DC\u05DD ',
        ' \u0644\u0643\u0646 ',
        ' \u0648\u0644\u0643\u0646 ',
      ]) {
        expect(
          matches('zq never${sep}zq request'),
          isTrue,
          reason: 'separator ${sep.codeUnits}',
        );
      }
    });

    test('a comma or a colon does NOT end a clause (the negation reaches the request)', () {
      expect(matches('reminder: we zq never ask, zq request'), isFalse);
      expect(matches('zq never, in any case, zq request'), isFalse);
      expect(matches('note: zq never zq request'), isFalse);
    });

    test('a full stop inside a token (a number or a host) is not a boundary', () {
      expect(matches('zq never 3.14 zq request'), isFalse);
      expect(matches('zq never boi.org.il zq request'), isFalse);
    });

    test('a contrast word inside a longer word is not a boundary', () {
      expect(matches('zq never rebutted zq request'), isFalse);
      expect(matches('zq never butterfly zq request'), isFalse);
    });

    test('one unblocked occurrence is enough, wherever it is', () {
      expect(matches('zq never zq request. later zq ask'), isTrue);
      expect(matches('zq request zq never. zq never zq ask'), isFalse);
    });

    test('every blocker lexicon of the condition is honoured', () {
      expect(matches('zq reported zq request'), isFalse);
      expect(matches('zq never zq request'), isFalse);
      final only = engineFor(clausePack(blockedBy: const ['neg']));
      expect(matches('zq reported zq request', only.check), isTrue);
      final none = engineFor(clausePack(blockedBy: const []));
      expect(matches('zq never zq request', none.check), isTrue);
    });

    test('Hebrew phrases work the same way', () {
      expect(
        matches(
          '\u05DC\u05E2\u05D5\u05DC\u05DD \u05D6\u05E7 \u05D1\u05E7\u05E9\u05D4 \u05D6\u05E7',
        ),
        isFalse,
      );
      expect(
        matches(
          '\u05DC\u05E2\u05D5\u05DC\u05DD \u05D6\u05E7. \u05D1\u05E7\u05E9\u05D4 \u05D6\u05E7',
        ),
        isTrue,
      );
    });
  });

  group('quotations are not requests by the message itself', () {
    test('a request inside a pair of quotes is ignored', () {
      expect(matches('they write "zq request" to trick you'), isFalse);
      expect(matches('they write \u201Czq request\u201D to trick you'), isFalse);
      expect(matches('they write \u00ABzq request\u00BB to trick you'), isFalse);
    });

    test('a request outside the quotes still counts', () {
      expect(matches('they write "hello". zq request'), isTrue);
    });

    test('an unbalanced quote masks nothing: the request stays visible', () {
      expect(matches('they say "zq request'), isTrue);
    });

    test('an over-long quotation is not masked', () {
      final longQuote = '"zq request ${'x ' * 200}"';
      expect(matches(longQuote), isTrue);
    });

    test('a Hebrew abbreviation mark inside a word never opens a quotation', () {
      // Two abbreviations with a request between them: nothing is masked.
      expect(
        matches(
          '\u05D1\u05E2"\u05DE zq request \u05EA"\u05D0',
        ),
        isTrue,
      );
    });

    test('masking keeps text outside the quotes and hides inside', () {
      expect(maskQuotedSpans('a "bc" d'), 'a${' ' * 6}d');
      expect(maskQuotedSpans('no quotes'), 'no quotes');
      expect(maskQuotedSpans('lone " mark'), 'lone " mark');
    });

    test('clause splitting skips blank clauses', () {
      const text = 'one.  two!! three';
      final spans = splitClauses(text);
      expect([for (final s in spans) text.substring(s.$1, s.$2).trim()], [
        'one',
        'two',
        'three',
      ]);
    });
  });

  group('the rule still needs its other conditions', () {
    test('a clause condition plus a structural condition', () {
      final e = engineFor(
        clausePack(extraConditions: [structural('has_link')]),
      );
      expect(matches('zq request', e.check), isFalse);
      expect(matches('zq request https://host-a.synthetic.example/', e.check), isTrue);
    });

    test('the finding names the lexicon, never an excerpt', () {
      final o = engine.check('hello zq request now') as ScamCheckReport;
      final f = o.findings.single;
      expect(f.matched.single.kind, MatchedKind.lexicon);
      expect(f.matched.single.label, 'req');
      expect(f.toString().contains('hello'), isFalse);
    });
  });

  group('validation is strict and fail-closed', () {
    PackLoadResult load(Map<String, Object?> c) => validateRulePack(
      defaultPack(
        lexicons: [
          lexicon('req', {
            'en': ['zq request'],
          }),
          lexicon('neg', {
            'en': ['zq never'],
          }),
        ],
        rules: [
          rule(
            'r',
            tier: 'B',
            campaign: null,
            all: [c],
            distinguishing: 'synthetic',
          ),
        ],
      ),
      allowSynthetic: true,
    );

    test('a clause condition alone is a valid sourced condition', () {
      expect(load(clause('req', ['neg'])), isA<LoadedPack>());
    });

    test('an unknown request lexicon is refused', () {
      final r = load(clause('missing', ['neg']));
      expect(r, isA<PackLoadFailure>());
      expect((r as PackLoadFailure).problem, PackProblem.unknownLexicon);
    });

    test('an unknown blocker lexicon is refused', () {
      final r = load(clause('req', ['missing']));
      expect((r as PackLoadFailure).problem, PackProblem.unknownLexicon);
    });

    test('a lexicon cannot block itself', () {
      final r = load(clause('req', ['req']));
      expect((r as PackLoadFailure).problem, PackProblem.badKind);
    });

    test('a blocker named twice is refused', () {
      final r = load(clause('req', ['neg', 'neg']));
      expect((r as PackLoadFailure).problem, PackProblem.badKind);
    });

    test('more blockers than the bound is refused', () {
      final names = [for (var i = 0; i < maxClauseBlockers + 1; i++) 'n$i'];
      final r = validateRulePack(
        defaultPack(
          lexicons: [
            lexicon('req', {
              'en': ['zq request'],
            }),
            for (final n in names)
              lexicon(n, {
                'en': ['zq $n'],
              }),
          ],
          rules: [
            rule(
              'r',
              tier: 'B',
              campaign: null,
              all: [clause('req', names)],
              distinguishing: 'synthetic',
            ),
          ],
        ),
        allowSynthetic: true,
      );
      expect((r as PackLoadFailure).problem, PackProblem.overBound);
    });

    test('an unknown key or a missing lexicon key is refused', () {
      final extra = {...clause('req', ['neg']), 'extra': 1};
      expect((load(extra) as PackLoadFailure).problem, PackProblem.unknownKey);
      final missing = {'kind': 'clause', 'blockedBy': <String>[]};
      expect(load(missing), isA<PackLoadFailure>());
    });

    test('a rule whose only condition is a NEGATED lexicon is still refused', () {
      final r = load({'kind': 'lexicon', 'name': 'neg', 'expect': false});
      expect((r as PackLoadFailure).problem, PackProblem.structuralOnlyRule);
    });
  });

  group('bounded work', () {
    test('thousands of blocked clauses finish quickly', () {
      final text = 'zq never zq request. ' * 900; // about 19,000 characters
      final sw = Stopwatch()..start();
      expect(matches(text), isFalse);
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(3000));
    });

    test('thousands of unblocked clauses finish quickly and match', () {
      final text = 'zq request. ' * 1600;
      final sw = Stopwatch()..start();
      expect(matches(text), isTrue);
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(3000));
    });

    test('many tiny clauses with no request finish quickly', () {
      final text = 'a. ' * 6500;
      final sw = Stopwatch()..start();
      expect(matches(text), isFalse);
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(3000));
    });
  });
}
