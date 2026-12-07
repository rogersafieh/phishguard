// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 006: the engine's behaviour on SYNTHETIC packs and messages.

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/scam_intel/engine.dart';
import 'package:phishguard/domain/scam_intel/features.dart'
    show maxCandidates, maxTokenLength;
import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

import 'support/fixtures.dart';

ScamCheckReport report(ScamCheckOutcome o) {
  expect(o, isA<ScamCheckReport>());
  return o as ScamCheckReport;
}

ScamCheckIncomplete incomplete(ScamCheckOutcome o) {
  expect(o, isA<ScamCheckIncomplete>(), reason: o.toString());
  return o as ScamCheckIncomplete;
}

ScamCheckCompleted completed(ScamCheckOutcome o) {
  expect(o, isA<ScamCheckCompleted>());
  return o as ScamCheckCompleted;
}

List<String> ids(ScamCheckReport c) => [for (final f in c.findings) f.ruleId];

bool has<T extends CoverageLimitation>(ScamCheckReport c) =>
    c.limitations.any((l) => l is T);

void main() {
  final engine = engineFor(defaultPack());

  group('tier A: exact artefacts', () {
    test(
      'an exact host yields one campaign_evidence finding with its citation',
      () {
        final c = completed(
          engine.check('go to https://host-a.synthetic.example/pay now'),
        );
        expect(ids(c), ['a-host']);
        final f = c.findings.single;
        expect(f.tier, Tier.campaignEvidence);
        expect(f.campaign, 'synthetic-campaign');
        expect(f.citations.single.publisher, 'Synthetic Publisher');
        expect(f.citations.single.title, 'Synthetic Publication');
        expect(f.citations.single.publishedOn, DateTime.utc(2026, 1, 10));
        expect(f.reviewDue, DateTime.utc(2026, 11));
        expect(f.matched.single.kind, MatchedKind.hostname);
      },
    );

    test('a parent or sibling host is NOT matched', () {
      for (final t in [
        'https://synthetic.example/',
        'https://example/',
        'https://other.synthetic.example/',
        'https://host-b.synthetic.example/',
        'https://xhost-a.synthetic.example/',
        'https://host-a.synthetic.example.evil.invalid/',
      ]) {
        expect(ids(completed(engine.check(t))), isEmpty, reason: t);
      }
    });

    test('a subdomain of an exact_host rule is not matched either', () {
      expect(
        ids(completed(engine.check('https://login.host-a.synthetic.example/'))),
        isEmpty,
      );
    });

    test('domain_and_subdomains matches the host and its subdomains only', () {
      expect(
        ids(completed(engine.check('https://sub-ok.synthetic.example/'))),
        ['a-host-sub'],
      );
      expect(
        ids(completed(engine.check('https://x.y.sub-ok.synthetic.example/'))),
        ['a-host-sub'],
      );
      expect(
        ids(completed(engine.check('https://notsub-ok.synthetic.example/'))),
        isEmpty,
      );
      expect(
        ids(completed(engine.check('https://synthetic.example/'))),
        isEmpty,
      );
    });

    test('hostname case, path, query and port do not change the match', () {
      expect(
        ids(
          completed(
            engine.check('HTTPS://HOST-A.Synthetic.Example:8443/a/b?c=d#e'),
          ),
        ),
        ['a-host'],
      );
    });

    test('phone numbers match in every formatting and digit system', () {
      for (final s in [
        '0501234567',
        '050-123-4567',
        '+972 50 123 4567',
        '\u0660\u0665\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0667',
      ]) {
        expect(ids(completed(engine.check('call $s'))), ['a-phone'], reason: s);
      }
    });

    test(
      'a number differing by one digit, or inside a longer run, does not match',
      () {
        expect(ids(completed(engine.check('call 0501234568'))), isEmpty);
        expect(ids(completed(engine.check('call 05012345678'))), isEmpty);
        expect(ids(completed(engine.check('call 99905012345670'))), isEmpty);
      },
    );

    test(
      'an exact phrase matches at word boundaries and survives obfuscation',
      () {
        expect(
          ids(completed(engine.check('Note: ZZ exact phrase alpha 7731.'))),
          ['a-phrase'],
        );
        expect(
          ids(
            completed(
              engine.check('zz\u200B exact\u00A0phrase \uFF41lpha 7731'),
            ),
          ),
          ['a-phrase'],
        );
        expect(
          ids(completed(engine.check('zz exact phrase alpha 77310'))),
          isEmpty,
        );
      },
    );

    test('a tier A finding never needs, and does not use, anything but its artefact', () {
      final c = completed(engine.check('https://host-a.synthetic.example/'));
      expect(c.findings.single.matched.map((m) => m.kind), [
        MatchedKind.hostname,
      ]);
    });
  });

  group('tier B: documented patterns', () {
    test('sourced wording plus a link yields a documented_pattern finding', () {
      final c = completed(
        engine.check(
          'synthetic payment demand: https://x.invalid-host.example/p',
        ),
      );
      expect(ids(c), ['b-pattern']);
      final f = c.findings.single;
      expect(f.tier, Tier.documentedPattern);
      expect(f.distinguishing, isNotEmpty);
      expect(f.matched.map((m) => m.kind), [
        MatchedKind.lexicon,
        MatchedKind.structural,
      ]);
    });

    test('Hebrew wording matches, with niqqud and presentation forms', () {
      const he = '$heWordPayment https://x.invalid-host.example/p';
      expect(ids(completed(engine.check(he))), ['b-pattern']);
      const withPoints =
          '\u05EA\u05B7\u05E9\u05B0\u05C1\u05DC\u05D5\u05B9\u05DD https://x.invalid-host.example/p';
      expect(ids(completed(engine.check(withPoints))), ['b-pattern']);
    });

    test('the wording alone, or the link alone, is not a finding (generic features are not evidence)', () {
      expect(ids(completed(engine.check('synthetic payment demand'))), isEmpty);
      expect(
        ids(completed(engine.check('see https://x.invalid-host.example/p'))),
        isEmpty,
      );
      expect(
        ids(
          completed(
            engine.check(
              'pay now! urgent! act today! https://x.invalid-host.example/p 150 \u20AA',
            ),
          ),
        ),
        isEmpty,
      );
    });

    test('Arabic wording is matched, with tashkeel, tatweel and presentation forms', () {
      expect(
        ids(
          completed(
            engine.check('$arWordPayment https://x.invalid-host.example/p'),
          ),
        ),
        ['b-arabic'],
      );
      const decorated =
          '\u062F\u064E\u0640\u0641\u0652\u0639 https://x.invalid-host.example/p';
      expect(ids(completed(engine.check(decorated))), ['b-arabic']);
    });

    test(
      'a Hebrew prefix letter makes a different word unless the pack lists it',
      () {
        expect(
          ids(
            completed(
              engine.check(
                '\u05D4$heWordPayment https://x.invalid-host.example/p',
              ),
            ),
          ),
          isEmpty,
        );
        expect(
          ids(
            completed(
              engine.check(
                '\u05D4-$heWordPayment https://x.invalid-host.example/p',
              ),
            ),
          ),
          ['b-pattern'],
        );
      },
    );

    test('legitimate variations that share a few words do not match', () {
      for (final t in [
        'your payments are up to date',
        'payment received, thank you; no action needed',
        'a message about demand for synthetic goods',
        'please pay at the counter, https://x.invalid-host.example is not required',
      ]) {
        expect(ids(completed(engine.check(t))), isEmpty, reason: t);
      }
    });
  });

  group('identifiers are kept apart from natural-language normalisation', () {
    test('format characters AROUND a link do not stop it matching', () {
      for (final t in [
        '\u202E https://host-a.synthetic.example/ \u202C',
        '\u200Fsee https://host-a.synthetic.example/\u200E',
        'HTTPS://HOST-A.Synthetic.Example:8443/a?b=c#d',
      ]) {
        expect(ids(completed(engine.check(t))), ['a-host'], reason: t);
      }
    });

    test(
      'a character INSIDE a hostname is never folded away: no exact match',
      () {
        // Natural-language folding would remove each of these, and so would turn a
        // different host into an apparent match. The host is left to the
        // standards-based parser instead.
        for (final t in [
          'https://host\u200B-a.synthetic.example/',
          'https://host-a.syn\u2060thetic.example/',
          'https://host-a.synthetic.exa\u00ADmple/',
          'https://host-a.synthetic.example\u{E0041}/',
          'https://host-a\uFF0Esynthetic\uFF0Eexample/',
          'https://\uFF48ost-a.synthetic.example/',
          'https://\u{1D421}ost-a.synthetic.example/',
          'https://h\u043Est-a.synthetic.example/',
        ]) {
          expect(ids(completed(engine.check(t))), isEmpty, reason: t);
        }
      },
    );

    test(
      'a phone number interrupted by an invisible character does not match',
      () {
        for (final t in [
          'call 050\u200B1234567',
          'call 05\u200C01234567',
          'call 050\u202E1234567\u202C',
          'call 050\u00AD1234567',
        ]) {
          expect(ids(completed(engine.check(t))), isEmpty, reason: t);
        }
      },
    );

    test(
      'formatting that is only a separator still matches a phone number',
      () {
        for (final t in [
          'call 050\u00A01234567',
          'call 050\u20031234567',
          'call 050\u20111234567',
          'call \uFF10\uFF15\uFF10-\uFF11\uFF12\uFF13\uFF14\uFF15\uFF16\uFF17',
        ]) {
          expect(ids(completed(engine.check(t))), ['a-phone'], reason: t);
        }
      },
    );

    test('digit folding is exact: a different digit is a different number', () {
      expect(
        ids(
          completed(
            engine.check(
              'call \u0660\u0665\u0660\u0661\u0662\u0663\u0664\u0665\u0666\u0668',
            ),
          ),
        ),
        isEmpty,
      );
    });

    test(
      'exact PHRASE artefacts, being natural language, are still folded',
      () {
        expect(
          ids(
            completed(
              engine.check('zz\u200B exact\u00A0phrase \uFF41lpha 7731'),
            ),
          ),
          ['a-phrase'],
        );
      },
    );

    test('a reordering control cannot create a match', () {
      // Matching uses the logical text, so a reversed host does not match.
      expect(
        ids(completed(engine.check('\u202Eelpmaxe.citehtnys.a-tsoh//:sptth'))),
        isEmpty,
      );
    });

    test('Latin lookalikes are not folded (FR-24 owns lookalikes)', () {
      expect(
        ids(
          completed(
            engine.check(
              'zz exact phrase alpha 7731'.replaceFirst('a', '\u0430'),
            ),
          ),
        ),
        isEmpty,
      );
      expect(
        ids(completed(engine.check('https://host-\u0430.synthetic.example/'))),
        isEmpty,
      );
    });
  });

  group('expiry and the clock', () {
    test('a rule is applied through its review-due day and not after', () {
      final e1 = engineFor(
        defaultPack(),
        clock: () => DateTime.utc(2026, 11, 1, 23, 59),
      );
      expect(ids(completed(e1.check('https://host-a.synthetic.example/'))), [
        'a-host',
      ]);
      final e2 = engineFor(
        defaultPack(),
        clock: () => DateTime.utc(2026, 11, 2),
      );
      expect(
        e2.check('https://host-a.synthetic.example/'),
        isA<ScamCheckUnavailable>(),
      );
    });

    test('a partly expired pack applies the live rules and says what it did not apply', () {
      final pack = defaultPack(
        rules: [
          rule('live', all: [host('host-a.synthetic.example')]),
          rule(
            'old',
            all: [host('host-b.synthetic.example')],
            reviewDue: '2026-07-10',
          ),
        ],
      );
      final e = engineFor(pack, clock: () => DateTime.utc(2026, 8));
      final c = completed(
        e.check(
          'https://host-a.synthetic.example/ https://host-b.synthetic.example/',
        ),
      );
      expect(ids(c), ['live']);
      expect(c.limitations.whereType<RulesNotApplied>().single.count, 1);
      expect(c.pack.ruleCount, 2);
      expect(c.pack.applicableRuleCount, 1);
    });

    test('a wholly expired pack is UNAVAILABLE, never a no-match', () {
      final e = engineFor(defaultPack(), clock: () => DateTime.utc(2027));
      final o = e.check('anything at all');
      expect(o, isA<ScamCheckUnavailable>());
      expect(
        (o as ScamCheckUnavailable).reason,
        UnavailableReason.allRulesExpired,
      );
    });

    test('a clock set in the past cannot revive an expired rule', () {
      final pack = defaultPack(
        rules: [
          rule(
            'old',
            all: [host('host-b.synthetic.example')],
            reviewedOn: '2026-01-10',
            reviewDue: '2026-02-01',
          ),
          rule('live', all: [host('host-a.synthetic.example')]),
        ],
      );
      // The device says January; the pack was built in June, so June applies.
      final e = engineFor(pack, clock: () => DateTime.utc(2026, 1, 15));
      final c = completed(e.check('https://host-b.synthetic.example/'));
      expect(ids(c), isEmpty);
      expect(has<RulesNotApplied>(c), isTrue);
      expect(has<ClockBehindPackBuild>(c), isTrue);
    });

    test('an unreadable clock is unavailable', () {
      final e = engineFor(
        defaultPack(),
        clock: () => throw StateError('no clock'),
      );
      final o = e.check('x');
      expect(
        (o as ScamCheckUnavailable).reason,
        UnavailableReason.clockUnavailable,
      );
    });

    test(
      'the clock is read as UTC (a local zone cannot move the boundary)',
      () {
        final e = engineFor(
          defaultPack(),
          clock: () => DateTime(2026, 11, 1, 23, 30),
        );
        expect(e.check('x'), isA<ScamCheckCompleted>());
      },
    );
  });

  group('unavailable states are never ordinary no-match results', () {
    ScamCheckUnavailable unavailable(ScamIntelEngine e) {
      final o = e.check('https://host-a.synthetic.example/ and some words');
      expect(o, isA<ScamCheckUnavailable>());
      return o as ScamCheckUnavailable;
    }

    test('an empty pack', () {
      final e = engineFor(defaultPack(rules: []));
      expect(unavailable(e).reason, UnavailableReason.emptyPack);
    });

    test('an invalid pack', () {
      final bad = defaultPack(
        rules: [
          rule(
            'c1',
            tier: 'C',
            campaign: null,
            all: [lex('pay_demand')],
            distinguishing: 'x',
          ),
        ],
      );
      expect(unavailable(engineFor(bad)).reason, UnavailableReason.invalidPack);
    });

    test('an unsupported schema', () {
      expect(
        unavailable(engineFor(defaultPack(schemaVersion: 9))).reason,
        UnavailableReason.unsupportedSchema,
      );
    });

    test('a synthetic pack in production mode', () {
      final e = ScamIntelEngine(
        validateRulePack(defaultPack()),
        clock: inWindow,
      );
      expect(
        unavailable(e).reason,
        UnavailableReason.syntheticPackInProduction,
      );
    });

    test('a pack that failed to load at all', () {
      final e = ScamIntelEngine(
        const PackLoadFailure(PackProblem.hashMismatch),
        clock: inWindow,
      );
      expect(unavailable(e).reason, UnavailableReason.invalidPack);
    });

    test('the unavailable result carries no message content', () {
      final o = engineFor(defaultPack(rules: [])).check('SECRET-MARKER-123');
      expect(o.toString(), isNot(contains('SECRET')));
      expect(
        (o as ScamCheckUnavailable).detail ?? '',
        isNot(contains('SECRET')),
      );
    });
  });

  group('coverage limitations are explicit', () {
    test('a valid pack and a clean message: no limitations, and "no pattern" is allowed', () {
      final c = completed(engine.check('hello, see you at the meeting'));
      expect(c.noDocumentedPatternFound, isTrue);
      expect(c.limitations, isEmpty);
      expect(c.languagesExamined, {DetectionLanguage.english});
    });

    test('Arabic content with no Arabic rule is examined only for artefacts, and says so', () {
      final heOnly = engineFor(
        defaultPack(
          rules: [
            rule(
              'a-host',
              languages: ['he', 'en'],
              all: [host('host-a.synthetic.example')],
            ),
          ],
        ),
      );
      final c = completed(
        heOnly.check('\u0645\u0631\u062D\u0628\u0627 \u0628\u0643\u0645'),
      );
      expect(has<ArabicCoverageLimited>(c), isTrue);
    });

    test('Arabic content with an Arabic rule has no Arabic limitation', () {
      final c = completed(
        engine.check('\u0645\u0631\u062D\u0628\u0627 \u0628\u0643\u0645'),
      );
      expect(has<ArabicCoverageLimited>(c), isFalse);
      expect(c.languagesExamined, {DetectionLanguage.arabic});
    });

    test('a language no rule covers is reported', () {
      final arOnly = engineFor(
        defaultPack(
          rules: [
            rule(
              'a-host',
              languages: ['ar'],
              all: [host('host-a.synthetic.example')],
            ),
          ],
        ),
      );
      final c = completed(
        arOnly.check(
          'hello there \u05E9\u05DC\u05D5\u05DD \u05E2\u05D5\u05DC\u05DD',
        ),
      );
      expect(
        c.limitations.whereType<LanguageNotCovered>().map((l) => l.language),
        unorderedEquals([DetectionLanguage.english, DetectionLanguage.hebrew]),
      );
    });

    test('no host parser: hostnames cannot be examined, so the analysis is INCOMPLETE', () {
      final e = engineFor(defaultPack(), parser: false);
      final c = incomplete(e.check('https://host-a.synthetic.example/'));
      expect(ids(c), isEmpty);
      expect(has<HostParserUnavailable>(c), isTrue);
      expect(c.incompleteReasons.single, isA<HostParserUnavailable>());
    });

    test(
      'no host parser and no link: nothing was skipped, so it is complete',
      () {
        final e = engineFor(defaultPack(), parser: false);
        expect(
          has<HostParserUnavailable>(completed(e.check('hello'))),
          isFalse,
        );
      },
    );

    test('an over-long input is truncated: INCOMPLETE, never a no-match', () {
      final c = incomplete(engine.check('a ' * maxInputCodeUnits));
      expect(has<InputTruncated>(c), isTrue);
    });

    test('a link past the bound is not examined: INCOMPLETE', () {
      final c = incomplete(
        engine.check(
          '${'x ' * maxInputCodeUnits}https://host-a.synthetic.example/',
        ),
      );
      expect(ids(c), isEmpty);
      expect(has<InputTruncated>(c), isTrue);
    });

    test('a link-only or number-only input says that only artefact rules could apply', () {
      expect(
        has<NoExaminableText>(
          completed(engine.check('https://host-a.synthetic.example/')),
        ),
        isTrue,
      );
      expect(
        has<NoExaminableText>(completed(engine.check('050-1234567'))),
        isTrue,
      );
      expect(
        has<NoExaminableText>(completed(engine.check('hello there'))),
        isFalse,
      );
    });

    test('empty input is a valid completed check with a stated limitation', () {
      final c = completed(engine.check(''));
      expect(c.noDocumentedPatternFound, isTrue);
      expect(has<NoExaminableText>(c), isTrue);
    });
  });

  group('determinism and ordering', () {
    test('the same input gives the same result every time', () {
      const text =
          'https://host-a.synthetic.example/ 0501234567 zz exact phrase alpha 7731';
      final a = completed(engine.check(text));
      final b = completed(engine.check(text));
      expect(
        [for (final f in a.findings) f.ruleId],
        [for (final f in b.findings) f.ruleId],
      );
    });

    test('tier A findings come first, each tier by rule id', () {
      final c = completed(
        engine.check(
          'synthetic payment demand https://host-a.synthetic.example/ 0501234567 zz exact phrase alpha 7731',
        ),
      );
      expect(ids(c), ['a-host', 'a-phone', 'a-phrase', 'b-pattern']);
    });

    test('the pack info names the pack', () {
      final c = completed(engine.check('hello'));
      expect(c.pack.packVersion, 'synthetic-1');
      expect(c.pack.buildDate, buildDate);
      expect(c.pack.synthetic, isTrue);
    });
  });

  group('no combination, no verdict, no level', () {
    test('a result carries tiers and typed evidence only', () {
      final c = completed(engine.check('https://host-a.synthetic.example/'));
      expect(
        c.toString(),
        isNot(
          matches(
            RegExp(
              'safe|malicious|fraud|verified|confirmed|risk',
              caseSensitive: false,
            ),
          ),
        ),
      );
      expect(Tier.values.map((t) => t.code), [
        'campaign_evidence',
        'documented_pattern',
      ]);
    });

    test('there is no claim-versus-link condition kind in the pack schema (D-006-5)', () {
      final p = defaultPack();
      ((p['rules']! as List).first as Map)['when'] = {
        'all': [
          {'kind': 'link_host_not_among_message_hosts', 'claimed_body': 'x'},
        ],
      };
      expect(validateRulePack(p, allowSynthetic: true), isA<PackLoadFailure>());
    });
  });

  group('every bound that skips content gives an INCOMPLETE state (never a no-match)', () {
    String links(int n) =>
        List.generate(n, (i) => 'https://h$i.synthetic.example/').join(' ');
    String numbers(int n) => List.generate(
      n,
      (i) => '05${(i % 8) + 1}12345${(10 + i).toString().padLeft(2, '0')}',
    ).join(' x ');

    test(
      'exactly the bound is complete; one more link candidate is incomplete',
      () {
        expect(engine.check(links(maxCandidates)), isA<ScamCheckCompleted>());
        final c = incomplete(engine.check(links(maxCandidates + 1)));
        expect(has<LinkCandidatesTruncated>(c), isTrue);
      },
    );

    test(
      'a tier A link beyond the bound is NOT found, and the result says so',
      () {
        final text =
            '${links(maxCandidates)} https://host-a.synthetic.example/';
        final c = incomplete(engine.check(text));
        expect(ids(c), isEmpty);
        expect(has<LinkCandidatesTruncated>(c), isTrue);
      },
    );

    test(
      'a tier A link inside the bound is found even when others are cut',
      () {
        final text =
            'https://host-a.synthetic.example/ ${links(maxCandidates + 5)}';
        final c = incomplete(engine.check(text));
        expect(ids(c), ['a-host']);
      },
    );

    test('more phone runs than the bound is incomplete', () {
      expect(engine.check(numbers(maxCandidates)), isA<ScamCheckCompleted>());
      final c = incomplete(engine.check(numbers(maxCandidates + 3)));
      expect(has<PhoneCandidatesTruncated>(c), isTrue);
    });

    test('an over-long token is clamped and the analysis is incomplete', () {
      final c = incomplete(
        engine.check(
          'https://host-a.synthetic.example/${'x' * (maxTokenLength + 10)}',
        ),
      );
      expect(has<TokensClamped>(c), isTrue);
      expect(ids(c), [
        'a-host',
      ], reason: 'the host comes first, so it is still found');
    });

    test('a token exactly at the clamp is not reported', () {
      final path =
          'x' * (maxTokenLength - 'https://host-a.synthetic.example/'.length);
      expect(
        engine.check('https://host-a.synthetic.example/$path'),
        isA<ScamCheckCompleted>(),
      );
    });

    test('an incomplete result still carries real findings, but offers no "no match"', () {
      final c = incomplete(
        engine.check(
          'https://host-a.synthetic.example/ ${'a ' * maxInputCodeUnits}',
        ),
      );
      expect(ids(c), ['a-host']);
      expect(c.toString(), contains('ScamCheckIncomplete'));
      expect(c, isNot(isA<ScamCheckCompleted>()));
    });

    test(
      'limitations that do not skip content leave the analysis complete',
      () {
        final e = engineFor(
          defaultPack(
            rules: [
              rule(
                'a-host',
                languages: ['he', 'en'],
                all: [host('host-a.synthetic.example')],
              ),
            ],
          ),
        );
        final c = completed(
          e.check('\u0645\u0631\u062D\u0628\u0627 \u0628\u0643\u0645'),
        );
        expect(has<ArabicCoverageLimited>(c), isTrue);
        expect(c.noDocumentedPatternFound, isTrue);
      },
    );

    test('a pack beyond a bound is an invalid pack (unavailable), not a partial one', () {
      final big = defaultPack(
        rules: List.generate(
          maxRules + 1,
          (i) => rule(r'r$i', all: [host(r'h$i.synthetic.example')]),
        ),
      );
      expect(engineFor(big).check('x'), isA<ScamCheckUnavailable>());
    });
  });

  group('time: an offline, non-persistent engine cannot know the true time', () {
    final due = DateTime.utc(2026, 11);

    test('the result reports the date used and the earliest expiry', () {
      final c = completed(engine.check('hello'));
      expect(c.time.evaluatedOn, DateTime.utc(2026, 7));
      expect(c.time.deviceClockAccepted, isTrue);
      expect(c.time.earliestRuleExpiry, due);
    });

    test('a clock behind the pack build date is floored at the build date', () {
      final e = engineFor(defaultPack(), clock: () => DateTime.utc(2020));
      final c = completed(e.check('hello'));
      expect(c.time.evaluatedOn, buildDate);
      expect(c.time.deviceClockAccepted, isFalse);
      expect(has<ClockBehindPackBuild>(c), isTrue);
    });

    test('a trusted floor the app supplies raises the judgement time', () {
      final pack = defaultPack(
        rules: [
          rule(
            'old',
            all: [host('host-b.synthetic.example')],
            reviewDue: '2026-08-01',
          ),
          rule('live', all: [host('host-a.synthetic.example')]),
        ],
      );
      // The device says 1 July. Without a floor the rule due 1 August is live.
      final noFloor = engineFor(pack, clock: () => DateTime.utc(2026, 7));
      expect(
        ids(completed(noFloor.check('https://host-b.synthetic.example/'))),
        ['old'],
      );
      // The app was installed on 15 August (a floor the operating system
      // keeps), so the rule is not applied however the clock is set.
      final withFloor = ScamIntelEngine(
        loaded(pack),
        hostParser: const FakeHostParser(),
        clock: () => DateTime.utc(2026, 7),
        trustedTimeFloors: [DateTime.utc(2026, 8, 15)],
      );
      final c = completed(withFloor.check('https://host-b.synthetic.example/'));
      expect(ids(c), isEmpty);
      expect(c.time.evaluatedOn, DateTime.utc(2026, 8, 15));
      expect(has<ClockBehindTrustedTime>(c), isTrue);
      expect(has<RulesNotApplied>(c), isTrue);
    });

    test('within one process the clock cannot go backwards', () {
      var now = DateTime.utc(2026, 10, 20);
      final e = engineFor(defaultPack(), clock: () => now)..check('x');
      now = DateTime.utc(2026, 7); // the user rolls the clock back
      final c = completed(e.check('x'));
      expect(c.time.evaluatedOn, DateTime.utc(2026, 10, 20));
      expect(has<ClockBehindTrustedTime>(c), isTrue);
    });

    test(
      'a rolled-back clock cannot revive a rule that expired in this session',
      () {
        final pack = defaultPack(
          rules: [
            rule(
              'soon',
              all: [host('host-a.synthetic.example')],
              reviewDue: '2026-08-01',
            ),
            rule('later', all: [host('host-b.synthetic.example')]),
          ],
        );
        var now = DateTime.utc(2026, 9);
        final e = engineFor(pack, clock: () => now);
        expect(
          ids(completed(e.check('https://host-a.synthetic.example/'))),
          isEmpty,
        );
        now = DateTime.utc(2026, 7);
        expect(
          ids(completed(e.check('https://host-a.synthetic.example/'))),
          isEmpty,
        );
      },
    );

    test('LIMITATION: repeated rollback in fresh processes keeps an expired rule active indefinitely; only a newer build ends it', () {
      final pack = defaultPack(
        rules: [
          rule(
            'soon',
            all: [host('host-a.synthetic.example')],
            reviewDue: '2026-08-01',
          ),
          rule('later', all: [host('host-b.synthetic.example')]),
        ],
      );
      // A device clock set back to 15 July although it is really October:
      // nothing offline can know. The 180-day cap limits a rule's validity by
      // its OWN dates; it does not limit what a rolled-back clock can do. Each
      // fresh process judges the same way, so the rule stays live for as long
      // as the rollback is repeated (indefinitely in real time).
      for (var restart = 0; restart < 3; restart++) {
        final e = engineFor(pack, clock: () => DateTime.utc(2026, 7, 15));
        expect(ids(completed(e.check('https://host-a.synthetic.example/'))), [
          'soon',
        ], reason: 'fresh process number $restart');
      }
      for (final r in (validateRulePack(
        pack,
        allowSynthetic: true,
      ) as LoadedPack).pack.rules) {
        expect(
          r.reviewDue.difference(r.reviewedOn).inDays,
          lessThanOrEqualTo(maxReviewIntervalDays),
          reason: "the cap is on the rule's own dates, not on the rollback",
        );
      }
      // What ends it: a NEWER app build, whose pack build date (and any trusted
      // floor) is later than the rolled-back clock.
      final newerBuild = defaultPack(
        buildDate: '2026-10-01',
        rules: [
          rule(
            'soon',
            all: [host('host-a.synthetic.example')],
            reviewDue: '2026-08-01',
          ),
          rule('later', all: [host('host-b.synthetic.example')]),
        ],
      );
      final updated = engineFor(
        newerBuild,
        clock: () => DateTime.utc(2026, 7, 15),
      );
      final c = completed(updated.check('https://host-a.synthetic.example/'));
      expect(ids(c), isEmpty);
      expect(has<ClockBehindPackBuild>(c), isTrue);
    });

    test('a clock set FORWARD only makes rules expire sooner (fail safe)', () {
      final e = engineFor(defaultPack(), clock: () => DateTime.utc(2030));
      expect(e.check('x'), isA<ScamCheckUnavailable>());
    });

    test('the engine keeps nothing about messages between checks', () {
      final e = engineFor(defaultPack())
        ..check('https://host-a.synthetic.example/ UNIQUE-MARKER');
      final c = completed(e.check('hello'));
      expect(c.findings, isEmpty);
    });
  });

  group('negated lexicon conditions (a legitimate warning keeps a request rule from matching)', () {
    Map<String, Object?> reqPack() => defaultPack(
      lexicons: [
        lexicon('request_code', {
          'en': ['send us the code', 'reply with the code'],
        }),
        lexicon('do_not_share', {
          'en': ['do not share', 'never share'],
        }),
      ],
      rules: [
        rule(
          'b-request',
          tier: 'B',
          campaign: null,
          languages: ['en'],
          all: [
            lex('request_code'),
            {'kind': 'lexicon', 'name': 'do_not_share', 'expect': false},
          ],
          distinguishing:
              'synthetic: a genuine message never asks for the code',
        ),
      ],
    );

    test(
      'the request alone matches; the same request with a warning does not',
      () {
        final e = engineFor(reqPack());
        expect(
          ids(completed(e.check('Please reply with the code you received.'))),
          ['b-request'],
        );
        expect(
          ids(
            completed(
              e.check(
                'Your code is 123456. Never share it. Do not reply with the code to anyone.',
              ),
            ),
          ),
          isEmpty,
        );
      },
    );

    test('the absence is a condition, not a matched feature', () {
      final c = completed(engineFor(reqPack()).check('send us the code'));
      expect(c.findings.single.matched.map((m) => m.kind), [
        MatchedKind.lexicon,
      ]);
    });

    test('an absent structural feature is a condition, not a matched feature (a display would invert it)', () {
      // Before round 18 the engine listed it under its feature code, so a
      // display read "has_link" for a rule that requires NO link.
      final p = defaultPack(
        rules: [
          rule(
            'b-no-link',
            tier: 'B',
            campaign: null,
            languages: ['en'],
            distinguishing: 'synthetic: the request comes without a link',
            all: [lex('request_code'), structural('has_link', expect: false)],
          ),
        ],
        lexicons: [
          {
            'name': 'request_code',
            'sources': ['syn-src-1'],
            'phrases': {
              'en': ['reply with the code'],
            },
          },
        ],
      );
      final e = engineFor(p);
      final c = completed(e.check('Please reply with the code now.'));
      expect(ids(c), ['b-no-link']);
      expect(c.findings.single.matched.map((m) => m.kind), [
        MatchedKind.lexicon,
      ]);
      expect(
        ids(completed(e.check('Please reply with the code: https://a.example/'))),
        isEmpty,
      );
    });

    test('a rule whose only lexicon condition is negated is invalid (no sourced evidence)', () {
      final p = defaultPack(
        rules: [
          rule(
            'b-only-negated',
            tier: 'B',
            campaign: null,
            distinguishing: 'x',
            all: [
              {'kind': 'lexicon', 'name': 'pay_demand', 'expect': false},
              structural('has_link'),
            ],
          ),
        ],
      );
      expect(validateRulePack(p, allowSynthetic: true), isA<PackLoadFailure>());
    });

    test('expect must be a boolean', () {
      final p = defaultPack(
        rules: [
          rule(
            'b1',
            tier: 'B',
            campaign: null,
            distinguishing: 'x',
            all: [
              lex('pay_demand'),
              {'kind': 'lexicon', 'name': 'pay_demand', 'expect': 'no'},
            ],
          ),
        ],
      );
      expect(validateRulePack(p, allowSynthetic: true), isA<PackLoadFailure>());
    });
  });
}
