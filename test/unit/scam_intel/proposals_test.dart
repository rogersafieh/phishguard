// Dense test tables with synthetic message text.
// ignore_for_file: lines_longer_than_80_chars
// Feature 006: PROPOSED tier B rule "code request" run against the engine with
// legitimate counterexamples. This is a PROPOSAL harness, not an admitted rule:
// nothing here is bundled, the pack is marked synthetic, and its source is a
// placeholder. The wording of every phrase is AUTHOR-WRITTEN (our own
// formulation of what such a message says, not copied source text) and needs
// native-speaker review before any admission (see
// specs/006-israeli-scam-intelligence/proposed-tier-b-rules.md).
//
// The factual proposition the rule rests on (Bank of Israel, warning page
// last updated 19/11/2024): banks and credit-card companies do not ask a
// customer for verification or identification details sent to the customer,
// such as an SMS containing a personal code. The distinction the rule draws is
// between REQUESTING a code (asking the recipient to send it back, read it
// out or hand it over) and merely DELIVERING one (a one-time-code message,
// which usually warns not to share it).

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

import 'support/fixtures.dart';

Map<String, Object?> proposedPack() => defaultPack(
  lexicons: [
    lexicon('bank_words', {
      'en': ['bank', 'credit card company', 'card company'],
      'he': [
        '\u05D1\u05E0\u05E7',
        '\u05D4\u05D1\u05E0\u05E7',
        '\u05DE\u05D4\u05D1\u05E0\u05E7',
        '\u05DC\u05D1\u05E0\u05E7',
        '\u05D7\u05D1\u05E8\u05EA \u05D4\u05D0\u05E9\u05E8\u05D0\u05D9',
        '\u05D7\u05D1\u05E8\u05EA \u05DB\u05E8\u05D8\u05D9\u05E1\u05D9 \u05D4\u05D0\u05E9\u05E8\u05D0\u05D9',
        '\u05DB\u05E8\u05D8\u05D9\u05E1 \u05D4\u05D0\u05E9\u05E8\u05D0\u05D9',
      ],
      'ar': [
        '\u0628\u0646\u0643',
        '\u0627\u0644\u0628\u0646\u0643',
        '\u0645\u0646 \u0627\u0644\u0628\u0646\u0643',
        '\u0634\u0631\u0643\u0629 \u0628\u0637\u0627\u0642\u0627\u062A \u0627\u0644\u0627\u0626\u062A\u0645\u0627\u0646',
        '\u0628\u0637\u0627\u0642\u0629 \u0627\u0644\u0627\u0626\u062A\u0645\u0627\u0646',
      ],
    }),
    lexicon('institutional_voice', {
      'en': [
        'dear customer',
        'security department',
        'fraud department',
        'your bank account',
      ],
      'he': [
        '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8',
        '\u05DC\u05E7\u05D5\u05D7\u05D4 \u05D9\u05E7\u05E8\u05D4',
        '\u05DC\u05E7\u05D5\u05D7\u05D5\u05EA \u05D9\u05E7\u05E8\u05D9\u05DD',
        '\u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4',
        '\u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D4\u05D5\u05E0\u05D0\u05D5\u05EA',
        '\u05D7\u05E9\u05D1\u05D5\u05DF \u05D4\u05D1\u05E0\u05E7 \u05E9\u05DC\u05DA',
      ],
      'ar': [
        '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644',
        '\u0639\u0632\u064A\u0632\u062A\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u0629',
        '\u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646',
        '\u0642\u0633\u0645 \u0627\u0644\u0627\u062D\u062A\u064A\u0627\u0644',
        '\u062D\u0633\u0627\u0628\u0643 \u0627\u0644\u0645\u0635\u0631\u0641\u064A',
      ],
    }),
    lexicon('request_code', {
      'en': [
        'send us the code',
        'send the code',
        'reply with the code',
        'read out the code',
        'give us the code',
        'tell us the code',
        'forward the code',
        // The sources' own term is a personal verification code.
        'send the verification code',
        'send us the verification code',
        'reply with the verification code',
        'read out the verification code',
        'tell us the verification code',
      ],
      'he': [
        '\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05E9\u05DC\u05D7 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05E9\u05DC\u05D7\u05D5 \u05DC\u05E0\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05E9\u05DC\u05D7 \u05DC\u05E0\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05DE\u05E1\u05E8\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05DE\u05E1\u05D5\u05E8 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05D4\u05E9\u05D9\u05D1\u05D5 \u05E2\u05DD \u05D4\u05E7\u05D5\u05D3',
        '\u05D4\u05E9\u05D1 \u05E2\u05DD \u05D4\u05E7\u05D5\u05D3',
        '\u05D4\u05E7\u05E8\u05D9\u05D0\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        '\u05D4\u05E7\u05E8\u05D0 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3',
        // The sources' own terms: personal verification code, personal code.
        '\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA',
        '\u05DE\u05E1\u05E8\u05D5 \u05D0\u05EA \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA',
        '\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05E9\u05D9',
      ],
      'ar': [
        '\u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632',
        '\u0623\u0631\u0633\u0644\u0648\u0627 \u0627\u0644\u0631\u0645\u0632',
        '\u0623\u0631\u0633\u0644 \u0644\u0646\u0627 \u0627\u0644\u0631\u0645\u0632',
        '\u0623\u0631\u0633\u0644 \u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642',
        '\u0632\u0648\u062F\u0646\u0627 \u0628\u0627\u0644\u0631\u0645\u0632',
        '\u0623\u0639\u0637\u0646\u0627 \u0627\u0644\u0631\u0645\u0632',
        '\u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632 \u0627\u0644\u0634\u062E\u0635\u064A',
        '\u0623\u0631\u0633\u0644 \u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642 \u0627\u0644\u0634\u062E\u0635\u064A',
        '\u0632\u0648\u062F\u0646\u0627 \u0628\u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642',
      ],
    }),
    // Specific negated-request cues (a generic "do not" would also block "do
    // not worry, send the code"). Used ONLY as clause-scoped blockers.
    lexicon('negation_cues', {
      'en': [
        'never ask',
        'will never',
        'will not ask',
        'never send',
        'never share',
        'never give',
        'do not send',
        "don't send",
        'do not share',
        "don't share",
        'do not give',
        "don't give",
        'do not disclose',
        'do not read out',
        'do not forward',
        'do not reply',
      ],
      'he': [
        '\u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0',
        '\u05DC\u05D0 \u05D9\u05D1\u05E7\u05E9',
        '\u05DC\u05D0 \u05D9\u05D1\u05E7\u05E9\u05D5',
        '\u05DC\u05D0 \u05E0\u05D1\u05E7\u05E9',
        '\u05D0\u05D9\u05DF \u05DC\u05DE\u05E1\u05D5\u05E8',
        '\u05D0\u05D9\u05DF \u05DC\u05E9\u05DC\u05D5\u05D7',
        '\u05D0\u05D9\u05DF \u05DC\u05D4\u05E2\u05D1\u05D9\u05E8',
        '\u05D0\u05D9\u05DF \u05DC\u05E9\u05EA\u05E3',
        '\u05D0\u05D9\u05DF \u05DC\u05D4\u05E7\u05E8\u05D9\u05D0',
        '\u05D0\u05DC \u05EA\u05DE\u05E1\u05D5\u05E8',
        '\u05D0\u05DC \u05EA\u05DE\u05E1\u05E8\u05D5',
        '\u05D0\u05DC \u05EA\u05E9\u05DC\u05D7',
        '\u05D0\u05DC \u05EA\u05E9\u05DC\u05D7\u05D5',
        '\u05D0\u05DC \u05EA\u05E9\u05EA\u05E3',
        '\u05D0\u05DC \u05EA\u05E9\u05EA\u05E4\u05D5',
        '\u05D0\u05DC \u05EA\u05E7\u05E8\u05D9\u05D0',
        '\u05D0\u05DC \u05EA\u05E7\u05E8\u05D9\u05D0\u05D5',
        '\u05D0\u05DC \u05EA\u05E2\u05D1\u05D9\u05E8',
        '\u05D0\u05DC \u05EA\u05E2\u05D1\u05D9\u05E8\u05D5',
      ],
      'ar': [
        '\u0644\u0627 \u062A\u0631\u0633\u0644',
        '\u0644\u0627 \u062A\u0631\u0633\u0644\u0648\u0627',
        '\u0644\u0627 \u062A\u0634\u0627\u0631\u0643',
        '\u0644\u0627 \u062A\u0639\u0637',
        '\u0644\u0627 \u062A\u062E\u0628\u0631',
        '\u0644\u0627 \u062A\u0641\u0635\u062D',
        '\u0644\u0646 \u0646\u0637\u0644\u0628',
        '\u0644\u0646 \u064A\u0637\u0644\u0628',
        '\u0644\u0646 \u064A\u0642\u0648\u0645\u0648\u0627',
      ],
    }),
    // Reported speech: a message DESCRIBING what scammers say.
    lexicon('reported_context', {
      'en': [
        'scammers',
        'fraudsters',
        'criminals',
        'impersonators',
        'if someone asks',
        'if anyone asks',
        'if you are asked',
      ],
      'he': [
        '\u05E0\u05D5\u05DB\u05DC\u05D9\u05DD',
        '\u05D4\u05E0\u05D5\u05DB\u05DC\u05D9\u05DD',
        '\u05DE\u05EA\u05D7\u05D6\u05D9\u05DD',
        '\u05D4\u05DE\u05EA\u05D7\u05D6\u05D9\u05DD',
        '\u05E2\u05D1\u05E8\u05D9\u05D9\u05E0\u05D9\u05DD',
        '\u05D0\u05DD \u05DE\u05D1\u05E7\u05E9\u05D9\u05DD',
        '\u05D0\u05DD \u05DE\u05D9\u05E9\u05D4\u05D5 \u05DE\u05D1\u05E7\u05E9',
        '\u05D0\u05DD \u05D1\u05D9\u05E7\u05E9\u05D5',
      ],
      'ar': [
        '\u0627\u0644\u0645\u062D\u062A\u0627\u0644\u0648\u0646',
        '\u0627\u0644\u0645\u062D\u062A\u0627\u0644\u064A\u0646',
        '\u0645\u062D\u062A\u0627\u0644\u0648\u0646',
        '\u0625\u0630\u0627 \u0637\u0644\u0628',
        '\u0627\u0630\u0627 \u0637\u0644\u0628',
      ],
    }),
    // Entering a code in an application is not disclosing it to a person.
    lexicon('in_app_entry', {
      'en': [
        'in the app',
        'into the app',
        'in our app',
        'in the application',
        'on our website',
        'on the website',
      ],
      'he': ['\u05D1\u05D0\u05E4\u05DC\u05D9\u05E7\u05E6\u05D9\u05D4', '\u05D1\u05EA\u05D5\u05DA \u05D4\u05D0\u05E4\u05DC\u05D9\u05E7\u05E6\u05D9\u05D4', '\u05D1\u05D0\u05EA\u05E8'],
      'ar': ['\u0641\u064A \u0627\u0644\u062A\u0637\u0628\u064A\u0642', '\u062F\u0627\u062E\u0644 \u0627\u0644\u062A\u0637\u0628\u064A\u0642', '\u0639\u0644\u0649 \u0627\u0644\u0645\u0648\u0642\u0639'],
    }),
  ],
  rules: [
    rule(
      'proposed-code-request',
      tier: 'B',
      campaign: null,
      languages: ['he', 'ar', 'en'],
      all: [
        lex('bank_words'),
        lex('institutional_voice'),
        // The request must stand in a clause no blocker occurs in; a warning
        // elsewhere in the message is NOT a veto.
        clause('request_code', [
          'negation_cues',
          'reported_context',
          'in_app_entry',
        ]),
      ],
      distinguishing:
          'a genuine code message DELIVERS a code and warns not to share it; '
          'it does not ask the recipient to send the code back',
    ),
  ],
);

void main() {
  final engine = engineFor(proposedPack());

  List<String> match(String text) {
    final o = engine.check(text);
    expect(o, isA<ScamCheckReport>(), reason: o.toString());
    return [for (final f in (o as ScamCheckReport).findings) f.ruleId];
  }

  group(
    'the request pattern matches (synthetic messages in the three languages)',
    () {
      test('English', () {
        expect(
          match(
            'Dear customer, this is the security department of your bank. '
            'Reply with the code you received to cancel the transfer.',
          ),
          ['proposed-code-request'],
        );
      });

      test('Hebrew', () {
        expect(
          match(
            '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DB\u05D0\u05DF \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. '
            '\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05E9\u05E7\u05D9\u05D1\u05DC\u05EA\u05DD \u05DB\u05D3\u05D9 \u05DC\u05D1\u05D8\u05DC \u05D0\u05EA \u05D4\u05D4\u05E2\u05D1\u05E8\u05D4.',
          ),
          ['proposed-code-request'],
        );
      });

      test('Arabic (author-written; native review required)', () {
        expect(
          match(
            '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0647\u0646\u0627 \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. '
            '\u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632 \u0627\u0644\u0630\u064A \u0648\u0635\u0644\u0643 \u0644\u0625\u0644\u063A\u0627\u0621 \u0627\u0644\u062A\u062D\u0648\u064A\u0644.',
          ),
          ['proposed-code-request'],
        );
      });

      test('with Hebrew points and an Arabic tatweel it still matches', () {
        expect(
          match(
            '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05E9\u05B0\u05C1\u05DC\u05D7\u05D5\u05BC \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3.',
          ),
          ['proposed-code-request'],
        );
      });
    },
  );

  group('legitimate counterexamples must NOT match', () {
    test('a one-time-code DELIVERY that warns not to share it (English)', () {
      expect(
        match(
          'Dear customer, your bank verification code is 482913. '
          'Do not share it with anyone, including bank staff.',
        ),
        isEmpty,
      );
    });

    test('a delivery with no request at all', () {
      expect(
        match(
          'Dear customer, enter the code 482913 in the app to approve your '
          'bank transfer.',
        ),
        isEmpty,
      );
    });

    test('a bank reminder that it will NEVER ask for the code (contains the request words)', () {
      expect(
        match(
          'Dear customer, a reminder from your bank: we will never ask you to '
          'send the code. Do not share it.',
        ),
        isEmpty,
      );
    });

    test('a genuine instruction to call the number on the card', () {
      expect(
        match(
          'Security department: if you did not make this payment, call the '
          'number on your card. Your bank',
        ),
        isEmpty,
      );
    });

    test(
      'a person asking another person for a code (no institutional voice)',
      () {
        expect(
          match('hey can you send the code you got from the bank?'),
          isEmpty,
        );
      },
    );

    test('Hebrew delivery with the warning', () {
      expect(
        match(
          '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA \u05E9\u05DC\u05DA \u05DE\u05D4\u05D1\u05E0\u05E7 \u05D4\u05D5\u05D0 482913. \u05D0\u05D9\u05DF \u05DC\u05DE\u05E1\u05D5\u05E8 \u05D0\u05D5\u05EA\u05D5 \u05DC\u05D0\u05D9\u05E9.',
        ),
        isEmpty,
      );
    });

    test(
      'Hebrew education message (contains "send the code" inside a negation)',
      () {
        expect(
          match(
            '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05D4\u05D1\u05E0\u05E7 \u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0 \u05D9\u05D1\u05E7\u05E9 \u05DE\u05DE\u05DA \u05DC\u05E9\u05DC\u05D5\u05D7 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3. '
            '\u05D0\u05DC \u05EA\u05DE\u05E1\u05D5\u05E8 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05DC\u05D0\u05D9\u05E9.',
          ),
          isEmpty,
        );
      },
    );

    test('Hebrew: "do not hand over the code" is not a request (prefix keeps it a different word)', () {
      expect(
        match(
          '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7: \u05D0\u05DC \u05EA\u05DE\u05E1\u05D5\u05E8 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3.',
        ),
        isEmpty,
      );
    });

    test('Arabic delivery with the warning (author-written)', () {
      expect(
        match(
          '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642 \u0645\u0646 \u0627\u0644\u0628\u0646\u0643 \u0647\u0648 482913. \u0644\u0627 \u062A\u0634\u0627\u0631\u0643\u0647 \u0645\u0639 \u0623\u062D\u062F.',
        ),
        isEmpty,
      );
    });

    test('Arabic education message', () {
      expect(
        match(
          '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0644\u0646 \u0646\u0637\u0644\u0628 \u0645\u0646\u0643 \u0623\u0628\u062F\u0627 \u0623\u0646 \u062A\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632. '
          '\u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643.',
        ),
        isEmpty,
      );
    });
  });

  group('scoped negation: a warning elsewhere is not a veto (round 15)', () {
    const head = 'Dear customer, security department of your bank. ';

    test('contradictory instructions: a warning, then a request, still match', () {
      expect(
        match('${head}Do not share the code with anyone. Please send the code to confirm.'),
        ['proposed-code-request'],
      );
    });

    test('the warning AFTER the request in another sentence does not veto it', () {
      expect(
        match('${head}Reply with the code. Do not share this message.'),
        ['proposed-code-request'],
      );
    });

    test('a contrast word separates a warning from the request', () {
      expect(
        match('${head}Do not share it with others but reply with the code.'),
        ['proposed-code-request'],
      );
    });

    test('Hebrew contradictory instructions', () {
      expect(
        match(
          '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05D0\u05D9\u05DF \u05DC\u05DE\u05E1\u05D5\u05E8 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05DC\u05D0\u05D9\u05E9. \u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05E9\u05E7\u05D9\u05D1\u05DC\u05EA\u05DD \u05DC\u05E0\u05E6\u05D9\u05D2.',
        ),
        ['proposed-code-request'],
      );
    });

    test('Arabic contradictory instructions (author-written)', () {
      expect(
        match(
          '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. \u0644\u0627 \u062A\u0634\u0627\u0631\u0643 \u0627\u0644\u0631\u0645\u0632 \u0645\u0639 \u0623\u062D\u062F. \u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632 \u0627\u0644\u0630\u064A \u0648\u0635\u0644\u0643.',
        ),
        ['proposed-code-request'],
      );
    });

    test('a bank reminder that it will never ask, with the request words in the same sentence', () {
      expect(match('${head}We will never ask you to send the code.'), isEmpty);
      expect(match('${head}Please do not send the code to anyone.'), isEmpty);
    });
  });

  group('quoted examples and reported speech are not requests by the message', () {
    const head = 'Dear customer, security department of your bank. ';

    test('a scam example in quotation marks (straight, curly, angle)', () {
      expect(match('${head}A fake message says "reply with the code".'), isEmpty);
      expect(match('${head}A fake message says \u201Creply with the code\u201D.'), isEmpty);
      expect(match('${head}A fake message says \u00ABreply with the code\u00BB.'), isEmpty);
    });

    test('a description of what criminals ask', () {
      expect(match('${head}Criminals may ask you to send the code. Do not.'), isEmpty);
      expect(match('${head}If someone asks you to send the code, hang up.'), isEmpty);
    });

    test('Hebrew: a quoted example and a description of what scammers ask', () {
      expect(
        match(
          '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05E0\u05D5\u05DB\u05DC\u05D9\u05DD \u05DB\u05D5\u05EA\u05D1\u05D9\u05DD "\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3" \u05DB\u05D3\u05D9 \u05DC\u05D2\u05E0\u05D5\u05D1 \u05DB\u05E1\u05E3.',
        ),
        isEmpty,
      );
      expect(
        match(
          '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7: \u05D0\u05DD \u05DE\u05D9\u05E9\u05D4\u05D5 \u05DE\u05D1\u05E7\u05E9 \u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3, \u05D0\u05DC \u05EA\u05DE\u05E1\u05E8\u05D5 \u05D0\u05D5\u05EA\u05D5.',
        ),
        isEmpty,
      );
    });

    test('Arabic: what to do if someone asks (author-written)', () {
      expect(
        match(
          '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643: \u0625\u0630\u0627 \u0637\u0644\u0628 \u0623\u062D\u062F \u0645\u0646\u0643 \u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632 \u0641\u0644\u0627 \u062A\u0641\u0639\u0644.',
        ),
        isEmpty,
      );
    });

    test('a request AFTER the quotation is still a request', () {
      expect(
        match('${head}A fake message says "hello". Reply with the code.'),
        ['proposed-code-request'],
      );
    });
  });

  group('disclosing a code versus entering it in an application', () {
    const head = 'Dear customer, security department of your bank. ';

    test('entering the code in the app is not a request to disclose it', () {
      expect(match('${head}Enter the code in the app to approve.'), isEmpty);
      expect(match('${head}Send the code in the app to approve.'), isEmpty);
    });

    test('reading it out or sending it to a person is a request to disclose it', () {
      expect(
        match('${head}Please read out the code to our agent on the phone.'),
        ['proposed-code-request'],
      );
      expect(
        match('${head}Reply with the code to this number.'),
        ['proposed-code-request'],
      );
    });

    test('Hebrew: in the app versus to a representative', () {
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05D1\u05D0\u05E4\u05DC\u05D9\u05E7\u05E6\u05D9\u05D4.'),
        isEmpty,
      );
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05DC\u05E0\u05E6\u05D9\u05D2 \u05D1\u05D8\u05DC\u05E4\u05D5\u05DF.'),
        ['proposed-code-request'],
      );
    });

    test('Arabic: in the app versus to an agent (author-written)', () {
      expect(
        match('\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. \u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632 \u0641\u064A \u0627\u0644\u062A\u0637\u0628\u064A\u0642.'),
        isEmpty,
      );
      expect(
        match('\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. \u0623\u0631\u0633\u0644 \u0627\u0644\u0631\u0645\u0632 \u0625\u0644\u0649 \u0627\u0644\u0645\u0648\u0638\u0641.'),
        ['proposed-code-request'],
      );
    });
  });

  group("the sources' own vocabulary: a personal verification code", () {
    const head = 'Dear customer, security department of your bank. ';

    test('English variants match as requests and not as warnings', () {
      expect(
        match('${head}Reply with the verification code you received.'),
        ['proposed-code-request'],
      );
      expect(
        match('${head}We will never ask you to send the verification code.'),
        isEmpty,
      );
    });

    test('Hebrew variants (personal code, verification code)', () {
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA \u05DC\u05E0\u05E6\u05D9\u05D2.'),
        ['proposed-code-request'],
      );
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05DE\u05E1\u05E8\u05D5 \u05D0\u05EA \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA \u05D1\u05D8\u05DC\u05E4\u05D5\u05DF.'),
        ['proposed-code-request'],
      );
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05D4\u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05E9\u05D9 \u05E9\u05E7\u05D9\u05D1\u05DC\u05EA\u05DD.'),
        ['proposed-code-request'],
      );
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05DE\u05D7\u05DC\u05E7\u05EA \u05D4\u05D0\u05D1\u05D8\u05D7\u05D4 \u05E9\u05DC \u05D4\u05D1\u05E0\u05E7. \u05D0\u05DC \u05EA\u05E9\u05DC\u05D7\u05D5 \u05D0\u05EA \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA \u05DC\u05D0\u05D9\u05E9.'),
        isEmpty,
      );
    });

    test('Arabic variants (personal code, verification code)', () {
      expect(
        match('\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. \u0623\u0631\u0633\u0644 \u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642 \u0627\u0644\u0634\u062E\u0635\u064A \u0625\u0644\u0649 \u0627\u0644\u0645\u0648\u0638\u0641.'),
        ['proposed-code-request'],
      );
      expect(
        match('\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. \u0632\u0648\u062F\u0646\u0627 \u0628\u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642 \u0627\u0644\u0630\u064A \u0648\u0635\u0644\u0643.'),
        ['proposed-code-request'],
      );
      expect(
        match('\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0642\u0633\u0645 \u0627\u0644\u0623\u0645\u0627\u0646 \u0641\u064A \u0627\u0644\u0628\u0646\u0643. \u0644\u0627 \u062A\u0631\u0633\u0644 \u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642 \u0627\u0644\u0634\u062E\u0635\u064A \u0644\u0623\u062D\u062F.'),
        isEmpty,
      );
    });
  });

  group('delivery messages in the three languages stay non-matches', () {
    test('delivery with the standard warning', () {
      expect(match('Dear customer, bank code 482913. Do not share it.'), isEmpty);
      expect(
        match('\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05E7\u05D5\u05D3 \u05D4\u05D0\u05D9\u05DE\u05D5\u05EA \u05DE\u05D4\u05D1\u05E0\u05E7 \u05D4\u05D5\u05D0 482913. \u05D0\u05D9\u05DF \u05DC\u05DE\u05E1\u05D5\u05E8 \u05D0\u05D5\u05EA\u05D5 \u05DC\u05D0\u05D9\u05E9.'),
        isEmpty,
      );
      expect(
        match('\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0631\u0645\u0632 \u0627\u0644\u062A\u062D\u0642\u0642 \u0645\u0646 \u0627\u0644\u0628\u0646\u0643 \u0647\u0648 482913. \u0644\u0627 \u062A\u0634\u0627\u0631\u0643 \u0627\u0644\u0631\u0645\u0632 \u0645\u0639 \u0623\u062D\u062F.'),
        isEmpty,
      );
    });

    test('delivery with no warning and no request is not a match either', () {
      expect(match('Dear customer, bank code 482913.'), isEmpty);
    });
  });

  group('known limits the admission tests would have to settle', () {
    test('a scam that avoids every listed phrase is NOT matched (recall is not promised)', () {
      expect(
        match(
          'Dear customer, security department of your bank: please tell '
          'the agent on the phone the number we just texted you.',
        ),
        isEmpty,
      );
    });

    test('a warning in the SAME clause as the request still blocks it (a scam can write it that way)', () {
      expect(
        match(
          'Dear customer, security department of your bank. Reply with the '
          'code (do not share it with anyone).',
        ),
        isEmpty,
      );
    });

    test('an in-application cue blocks a request that mentions the app (a scam saying it that way is missed)', () {
      expect(
        match(
          'Dear customer, security department of your bank. Read out the '
          'code you see in the app to our agent.',
        ),
        isEmpty,
      );
    });

    test('"do not worry" is not a negated request, so the request still matches', () {
      expect(
        match(
          'Dear customer, security department of your bank. Do not worry, '
          'send the code.',
        ),
        ['proposed-code-request'],
      );
    });

    test(
      'a request in a language the rule lists no phrases for is not matched',
      () {
        expect(
          match('Sehr geehrter Kunde, bitte senden Sie den Code. Bank'),
          isEmpty,
        );
      },
    );
  });

  loanTests();
}

// ---------------------------------------------------------------------------
// PROPOSAL 3 (round 15): a message in a bank's voice that asks the recipient to
// TRANSFER MONEY under the pretext of verifying the ability to repay a loan.
// Source proposition (Bank of Israel, 6 March 2024, last updated 10 March 2024):
// criminals impersonate the Bank and ask for a transfer, claiming it is needed
// to ensure the customer can meet loan repayments. The page does NOT say a
// genuine bank never asks for a transfer; the rule rests on the pretext as
// described. Phrases are author-written; native review is required.
// ---------------------------------------------------------------------------

Map<String, Object?> loanPack() {
  final base = proposedPack();
  final lexicons = [
    for (final l in base['lexicons']! as List<Object?>)
      l! as Map<String, Object?>,
  ];
  return defaultPack(
    lexicons: [
      ...lexicons,
      lexicon('loan_words', {
        'en': ['loan', 'loans'],
        'he': ['\u05D4\u05DC\u05D5\u05D5\u05D0\u05D4', '\u05D4\u05D4\u05DC\u05D5\u05D5\u05D0\u05D4', '\u05DC\u05D4\u05DC\u05D5\u05D5\u05D0\u05D4', '\u05D1\u05D4\u05DC\u05D5\u05D5\u05D0\u05D4', '\u05D4\u05DC\u05D5\u05D5\u05D0\u05D5\u05EA'],
        'ar': ['\u0642\u0631\u0636', '\u0627\u0644\u0642\u0631\u0636', '\u0642\u0631\u0648\u0636', '\u0627\u0644\u0642\u0631\u0648\u0636'],
      }),
      lexicon('repay_pretext', {
        'en': ['ability to repay', 'can repay the loan'],
        'he': ['\u05D9\u05DB\u05D5\u05DC\u05EA \u05D4\u05D4\u05D7\u05D6\u05E8', '\u05D9\u05DB\u05D5\u05DC\u05EA \u05DC\u05E4\u05E8\u05D5\u05E2', '\u05DB\u05D3\u05D9 \u05DC\u05D5\u05D5\u05D3\u05D0 \u05D0\u05EA \u05D9\u05DB\u05D5\u05DC\u05EA'],
        'ar': ['\u0642\u062F\u0631\u062A\u0643 \u0639\u0644\u0649 \u0627\u0644\u0633\u062F\u0627\u062F', '\u0644\u0644\u062A\u0623\u0643\u062F \u0645\u0646 \u0642\u062F\u0631\u062A\u0643'],
      }),
      lexicon('transfer_request', {
        'en': [
          'transfer money',
          'transfer the amount',
          'make a transfer',
          'send a transfer',
        ],
        'he': ['\u05D1\u05E6\u05E2\u05D5 \u05D4\u05E2\u05D1\u05E8\u05D4', '\u05D1\u05E6\u05E2 \u05D4\u05E2\u05D1\u05E8\u05D4', '\u05D4\u05E2\u05D1\u05D9\u05E8\u05D5 \u05DB\u05E1\u05E3', '\u05D4\u05E2\u05D1\u05E8 \u05DB\u05E1\u05E3'],
        'ar': ['\u0642\u0645 \u0628\u062A\u062D\u0648\u064A\u0644', '\u0642\u0648\u0645\u0648\u0627 \u0628\u062A\u062D\u0648\u064A\u0644', '\u062A\u062D\u0648\u064A\u0644 \u0645\u0628\u0644\u063A'],
      }),
      lexicon('transfer_negation', {
        'en': [
          'never ask',
          'will never',
          'never transfer',
          'do not transfer',
          "don't transfer",
        ],
        'he': [
          '\u05DC\u05E2\u05D5\u05DC\u05DD \u05DC\u05D0',
          '\u05DC\u05D0 \u05D9\u05D1\u05E7\u05E9',
          '\u05DC\u05D0 \u05E0\u05D1\u05E7\u05E9',
          '\u05D0\u05DC \u05EA\u05E2\u05D1\u05D9\u05E8\u05D5',
          '\u05D0\u05DC \u05EA\u05E2\u05D1\u05D9\u05E8',
          '\u05D0\u05DC \u05EA\u05D1\u05E6\u05E2\u05D5',
          '\u05D0\u05D9\u05DF \u05DC\u05D4\u05E2\u05D1\u05D9\u05E8',
        ],
        'ar': ['\u0644\u0646 \u0646\u0637\u0644\u0628', '\u0644\u0646 \u064A\u0637\u0644\u0628', '\u0644\u0627 \u062A\u0642\u0645 \u0628\u062A\u062D\u0648\u064A\u0644', '\u0644\u0627 \u062A\u062D\u0648\u0644'],
      }),
    ],
    rules: [
      rule(
        'proposed-loan-transfer-pretext',
        tier: 'B',
        campaign: null,
        languages: ['he', 'ar', 'en'],
        all: [
          lex('bank_words'),
          lex('loan_words'),
          lex('repay_pretext'),
          clause('transfer_request', [
            'transfer_negation',
            'reported_context',
          ]),
        ],
        distinguishing:
            'asks the recipient to transfer money in order to verify the '
            'ability to repay a loan (the pretext the source describes); an '
            'ordinary instalment reminder asks for no transfer',
      ),
    ],
  );
}

void loanTests() {
  final engine = engineFor(loanPack());
  List<String> loan(String text) {
    final o = engine.check(text);
    expect(o, isA<ScamCheckReport>(), reason: o.toString());
    return [for (final f in (o as ScamCheckReport).findings) f.ruleId];
  }

  const id = 'proposed-loan-transfer-pretext';

  group('PROPOSAL 3 (loan pretext) matches the described pretext', () {
    test('English', () {
      expect(
        loan(
          'Dear customer, your bank loan is pending. Transfer money today '
          'to verify your ability to repay the loan.',
        ),
        [id],
      );
    });

    test('Hebrew (author-written)', () {
      expect(
        loan(
          '\u05DC\u05E7\u05D5\u05D7 \u05D9\u05E7\u05E8, \u05D4\u05D1\u05E0\u05E7 \u05E9\u05DC\u05DA \u05DE\u05D0\u05E9\u05E8 \u05D4\u05DC\u05D5\u05D5\u05D0\u05D4. \u05D1\u05E6\u05E2\u05D5 \u05D4\u05E2\u05D1\u05E8\u05D4 \u05E9\u05DC 500 \u05DB\u05D3\u05D9 \u05DC\u05D5\u05D5\u05D3\u05D0 \u05D0\u05EA \u05D9\u05DB\u05D5\u05DC\u05EA \u05D4\u05D4\u05D7\u05D6\u05E8 \u05E9\u05DC \u05D4\u05D4\u05DC\u05D5\u05D5\u05D0\u05D4.',
        ),
        [id],
      );
    });

    test('Arabic (author-written)', () {
      expect(
        loan(
          '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0627\u0644\u0628\u0646\u0643 \u064A\u0648\u0627\u0641\u0642 \u0639\u0644\u0649 \u0627\u0644\u0642\u0631\u0636. \u0642\u0645 \u0628\u062A\u062D\u0648\u064A\u0644 \u0645\u0628\u0644\u063A 500 \u0644\u0644\u062A\u0623\u0643\u062F \u0645\u0646 \u0642\u062F\u0631\u062A\u0643 \u0639\u0644\u0649 \u0627\u0644\u0633\u062F\u0627\u062F.',
        ),
        [id],
      );
    });

    test('a warning in ANOTHER sentence does not veto it', () {
      expect(
        loan(
          'Dear customer, the bank will never ask you for passwords. Transfer '
          'money to verify your ability to repay the loan.',
        ),
        [id],
      );
    });
  });

  group('PROPOSAL 3 legitimate counterexamples must NOT match', () {
    test('an ordinary instalment reminder (no transfer request)', () {
      expect(
        loan(
          'Dear customer, your bank reminds you that the loan instalment is '
          'due on the 10th. Please make sure there are sufficient funds.',
        ),
        isEmpty,
      );
    });

    test('a loan approval that asks for a signature in the app', () {
      expect(
        loan(
          'Dear customer, your bank loan is approved. Sign the agreement in '
          'the app to receive it.',
        ),
        isEmpty,
      );
    });

    test('the bank saying it will NEVER ask for such a transfer', () {
      expect(
        loan(
          'Dear customer, the bank will never ask you to transfer money to '
          'verify your ability to repay a loan.',
        ),
        isEmpty,
      );
    });

    test('a description of what criminals ask', () {
      expect(
        loan(
          'Bank notice: criminals may ask you to transfer money to verify '
          'your ability to repay the loan.',
        ),
        isEmpty,
      );
    });

    test('a person asking another person (no bank voice, no pretext)', () {
      expect(
        loan('can you transfer money to my account for the loan? thanks'),
        isEmpty,
      );
    });

    test('Hebrew: scammers described, not a request', () {
      expect(
        loan(
          '\u05D4\u05D1\u05E0\u05E7: \u05E0\u05D5\u05DB\u05DC\u05D9\u05DD \u05D0\u05D5\u05DE\u05E8\u05D9\u05DD \u05D1\u05E6\u05E2\u05D5 \u05D4\u05E2\u05D1\u05E8\u05D4 \u05DB\u05D3\u05D9 \u05DC\u05D5\u05D5\u05D3\u05D0 \u05D0\u05EA \u05D9\u05DB\u05D5\u05DC\u05EA \u05D4\u05D4\u05D7\u05D6\u05E8 \u05E9\u05DC \u05D4\u05D4\u05DC\u05D5\u05D5\u05D0\u05D4.',
        ),
        isEmpty,
      );
    });

    test('Arabic: the bank will not ask (author-written)', () {
      expect(
        loan(
          '\u0639\u0632\u064A\u0632\u064A \u0627\u0644\u0639\u0645\u064A\u0644\u060C \u0627\u0644\u0628\u0646\u0643 \u0644\u0646 \u064A\u0637\u0644\u0628 \u0645\u0646\u0643 \u0642\u0645 \u0628\u062A\u062D\u0648\u064A\u0644 \u0645\u0628\u0644\u063A \u0644\u0644\u062A\u0623\u0643\u062F \u0645\u0646 \u0642\u062F\u0631\u062A\u0643 \u0639\u0644\u0649 \u0633\u062F\u0627\u062F \u0627\u0644\u0642\u0631\u0636.',
        ),
        isEmpty,
      );
    });
  });

  group('PROPOSAL 3 known limits', () {
    test('a transfer demand with a different pretext is NOT matched (recall is not promised)', () {
      expect(
        loan(
          'Dear customer, your bank needs a deposit before releasing your '
          'loan. Transfer money today.',
        ),
        isEmpty,
      );
    });
  });
}
