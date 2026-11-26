// Feature 006: pack schema validation and the fail-closed loader.
// SYNTHETIC packs only.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/scam_intel/pack_loader.dart';
import 'package:phishguard/domain/scam_intel/pack.dart';

import 'support/fixtures.dart';

PackProblem? problemOf(
  Map<String, Object?> pack, {
  bool allowSynthetic = true,
}) {
  final r = validateRulePack(pack, allowSynthetic: allowSynthetic);
  return r is PackLoadFailure ? r.problem : null;
}

Map<String, Object?> deepCopy(Map<String, Object?> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, Object?>;

Map<String, Object?> withRule(Map<String, Object?> rule) =>
    defaultPack(rules: [rule]);

void main() {
  test('the default synthetic pack is valid', () {
    final r = validateRulePack(defaultPack(), allowSynthetic: true);
    expect(r, isA<LoadedPack>());
    final pack = (r as LoadedPack).pack;
    expect(pack.rules.length, 6);
    expect(pack.synthetic, isTrue);
  });

  group('rejections: the whole pack fails, never a part of it', () {
    final a = [host('host-a.synthetic.example')];

    final cases = <String, (Map<String, Object?> Function(), PackProblem)>{
      'not an object': (() => {'x': 1}, PackProblem.missingField),
      'unsupported schema version': (
        () => defaultPack(schemaVersion: 2),
        PackProblem.unsupportedSchema,
      ),
      'schema version 0': (
        () => defaultPack(schemaVersion: 0),
        PackProblem.unsupportedSchema,
      ),
      'empty rules': (() => defaultPack(rules: []), PackProblem.emptyPack),
      'unknown kind': (() => defaultPack(kind: 'beta'), PackProblem.badKind),
      'tier C rule': (
        () => withRule(
          rule(
            'c1',
            tier: 'C',
            campaign: null,
            all: [lex('pay_demand')],
            distinguishing: 'x',
          ),
        ),
        PackProblem.tierCNotSupported,
      ),
      'unknown tier': (
        () => withRule(rule('z1', tier: 'Z', all: a)),
        PackProblem.unknownTier,
      ),
      'tier A without a campaign': (
        () => withRule(rule('a1', campaign: null, all: a)),
        PackProblem.tierAWithoutCampaign,
      ),
      'tier A without an artefact': (
        () => withRule(rule('a1', all: [lex('pay_demand')])),
        PackProblem.tierAWithoutArtefact,
      ),
      'tier B without a distinguishing feature': (
        () => withRule(
          rule('b1', tier: 'B', campaign: null, all: [lex('pay_demand')]),
        ),
        PackProblem.tierBWithoutDistinguishing,
      ),
      'a rule of structural features only': (
        () => withRule(
          rule(
            's1',
            tier: 'B',
            campaign: null,
            distinguishing: 'x',
            all: [structural('has_link'), structural('has_amount')],
          ),
        ),
        PackProblem.structuralOnlyRule,
      ),
      'a tier B rule on urgency-like structure alone': (
        () => withRule(
          rule(
            's2',
            tier: 'B',
            campaign: null,
            distinguishing: 'x',
            all: [structural('has_link')],
          ),
        ),
        PackProblem.structuralOnlyRule,
      ),
      'unknown lexicon': (
        () => withRule(
          rule(
            'b1',
            tier: 'B',
            campaign: null,
            distinguishing: 'x',
            all: [lex('nope')],
          ),
        ),
        PackProblem.unknownLexicon,
      ),
      'review interval over 180 days': (
        () => withRule(rule('a1', all: a, reviewedOn: '2026-05-01')),
        PackProblem.reviewIntervalTooLong,
      ),
      'review due not after review': (
        () => withRule(rule('a1', all: a, reviewDue: '2026-05-20')),
        PackProblem.reviewBeforeReviewed,
      ),
      'reviewed after the build date': (
        () => withRule(
          rule('a1', all: a, reviewedOn: '2026-06-02', reviewDue: '2026-09-01'),
        ),
        PackProblem.reviewedAfterBuild,
      ),
      'bad date': (
        () => withRule(rule('a1', all: a, reviewDue: '2026-13-45')),
        PackProblem.badDate,
      ),
      'date with a time': (
        () => withRule(rule('a1', all: a, reviewDue: '2026-11-01T00:00:00Z')),
        PackProblem.badDate,
      ),
      'bad hostname artefact (scheme)': (
        () => withRule(
          rule('a1', all: [host('https://host-a.synthetic.example')]),
        ),
        PackProblem.badArtefact,
      ),
      'bad hostname artefact (uppercase)': (
        () => withRule(rule('a1', all: [host('Host-A.synthetic.example')])),
        PackProblem.badArtefact,
      ),
      'bad hostname artefact (no dot)': (
        () => withRule(rule('a1', all: [host('localhost')])),
        PackProblem.badArtefact,
      ),
      'bad phone (not E.164)': (
        () => withRule(rule('a1', all: [phone('0501234567')])),
        PackProblem.badArtefact,
      ),
      'bad phone (too short)': (
        () => withRule(rule('a1', all: [phone('+12345')])),
        PackProblem.badArtefact,
      ),
      'phrase artefact too short': (
        () => withRule(rule('a1', all: [phrase('short')])),
        PackProblem.badArtefact,
      ),
      'bad scope': (
        () => withRule(rule('a1', all: a, scope: 'parent_domain')),
        PackProblem.badScope,
      ),
      'bad language': (
        () => withRule(rule('a1', all: a, languages: ['fr'])),
        PackProblem.badLanguage,
      ),
      'no languages': (
        () => withRule(rule('a1', all: a, languages: [])),
        PackProblem.badLanguage,
      ),
      'duplicate rule id': (
        () => defaultPack(
          rules: [
            rule('a1', all: a),
            rule('a1', all: a),
          ],
        ),
        PackProblem.duplicateId,
      ),
      'bad rule id': (
        () => withRule(rule('A 1', all: a)),
        PackProblem.duplicateId,
      ),
      'too many conditions': (
        () => withRule(
          rule(
            'a1',
            all: List.generate(
              maxConditionsPerRule + 1,
              (i) => host('h$i.synthetic.example'),
            ),
          ),
        ),
        PackProblem.overBound,
      ),
      'too many rules': (
        () => defaultPack(
          rules: List.generate(
            maxRules + 1,
            (i) => rule('r$i', all: [host('h$i.synthetic.example')]),
          ),
        ),
        PackProblem.overBound,
      ),
    };
    for (final MapEntry(key: name, value: c) in cases.entries) {
      test(name, () => expect(problemOf(c.$1()), c.$2));
    }

    test('a rule with no source', () {
      final p = withRule(rule('a1', all: a));
      ((p['rules']! as List).first as Map)['sources'] = <String>[];
      expect(problemOf(p), PackProblem.ruleWithoutSource);
    });

    test('a rule citing an unknown source', () {
      final p = withRule(rule('a1', all: a));
      ((p['rules']! as List).first as Map)['sources'] = ['ghost'];
      expect(problemOf(p), PackProblem.unknownSource);
    });

    test('a source dated after the build date', () {
      final p = defaultPack();
      ((p['sources']! as List).first as Map)['publishedOn'] = '2026-07-01';
      expect(problemOf(p), PackProblem.sourceAfterBuild);
    });

    test('a source retrieved before it was published', () {
      final p = defaultPack();
      ((p['sources']! as List).first as Map)['retrievedOn'] = '2026-01-01';
      expect(problemOf(p), PackProblem.sourceAfterBuild);
    });

    test('a source without a licence basis', () {
      final p = defaultPack();
      ((p['sources']! as List).first as Map).remove('licenceBasis');
      expect(problemOf(p), PackProblem.missingField);
    });

    test('a source with a malformed archive hash', () {
      final p = defaultPack();
      ((p['sources']! as List).first as Map)['archiveSha256'] = 'xyz';
      expect(problemOf(p), PackProblem.missingField);
    });

    test('an unknown key anywhere is rejected (strict schema)', () {
      for (final path in [
        (Map<String, Object?> p) => p['extra'] = 1,
        (Map<String, Object?> p) =>
            ((p['rules']! as List).first as Map)['extra'] = 1,
        (Map<String, Object?> p) =>
            ((p['sources']! as List).first as Map)['extra'] = 1,
        (Map<String, Object?> p) =>
            ((p['lexicons']! as List).first as Map)['extra'] = 1,
      ]) {
        final p = deepCopy(defaultPack());
        path(p);
        expect(problemOf(p), PackProblem.unknownKey);
      }
    });

    // Round 17: a publisher's statement about its OWN sender name or domain is
    // an observation kept in the source register, never an authenticity
    // conclusion. The pack therefore cannot declare a message, a sender or a
    // host genuine, verified or safe, at any level.
    test('the pack cannot say a sender, host or message is genuine', () {
      const keys = [
        'legitimateSender',
        'genuineSender',
        'verifiedSender',
        'authenticDomains',
        'allowlist',
        'safe',
      ];
      for (final key in keys) {
        for (final path in [
          (Map<String, Object?> p) => p[key] = ['BituahLeumi'],
          (Map<String, Object?> p) =>
              ((p['rules']! as List).first as Map)[key] = ['BituahLeumi'],
          (Map<String, Object?> p) =>
              ((p['sources']! as List).first as Map)[key] = ['gov.il'],
        ]) {
          final p = deepCopy(defaultPack());
          path(p);
          expect(problemOf(p), PackProblem.unknownKey, reason: key);
        }
      }
      for (final kind in ['sender', 'genuine', 'allowlist', 'safe']) {
        final p = defaultPack(
          rules: [
            rule(
              'a-host',
              all: [
                host('host-a.synthetic.example'),
                {'kind': kind, 'value': 'BituahLeumi'},
              ],
            ),
          ],
        );
        expect(problemOf(p), isNot(isNull), reason: kind);
        expect(
          validateRulePack(p, allowSynthetic: true),
          isA<PackLoadFailure>(),
        );
      }
    });

    test('a lexicon with no phrases', () {
      final p = defaultPack(
        lexicons: [
          lexicon('pay_demand', {'he': <String>[]}),
        ],
      );
      expect(problemOf(p), PackProblem.overBound);
    });

    test('a lexicon phrase that normalises to almost nothing', () {
      final p = defaultPack(
        lexicons: [
          lexicon('pay_demand', {
            'en': ['\u200B\u200B a'],
          }),
        ],
      );
      expect(problemOf(p), PackProblem.badArtefact);
    });

    test('a pack of the wrong JSON types never crashes', () {
      for (final v in <Object?>[
        null,
        1,
        'x',
        <Object?>[],
        {'schemaVersion': 'one'},
      ]) {
        expect(validateRulePack(v), isA<PackLoadFailure>());
      }
    });
  });

  group('a synthetic pack in production mode', () {
    test('is refused when synthetic packs are not allowed', () {
      expect(
        problemOf(defaultPack(), allowSynthetic: false),
        PackProblem.syntheticPackInProduction,
      );
    });

    test('a production pack is accepted without the flag', () {
      expect(
        validateRulePack(defaultPack(kind: 'production')),
        isA<LoadedPack>(),
      );
    });
  });

  group('the loader (integrity, fail closed)', () {
    final pack = defaultPack();
    final bytes = encode(pack);
    final good = sha256Hex(bytes);

    test('loads a pack whose hash matches the compiled constant', () {
      expect(
        loadRulePack(bytes, expectedSha256: good, allowSynthetic: true),
        isA<LoadedPack>(),
      );
    });

    test('the hash comparison ignores case', () {
      expect(
        loadRulePack(
          bytes,
          expectedSha256: good.toUpperCase(),
          allowSynthetic: true,
        ),
        isA<LoadedPack>(),
      );
    });

    test('one changed byte fails the hash check', () {
      final tampered = Uint8List.fromList(bytes)..[bytes.length ~/ 2] ^= 1;
      final r = loadRulePack(
        tampered,
        expectedSha256: good,
        allowSynthetic: true,
      );
      expect((r as PackLoadFailure).problem, PackProblem.hashMismatch);
    });

    test('a wrong or missing expected hash fails', () {
      expect(
        (loadRulePack(
          bytes,
          expectedSha256: '0' * 64,
          allowSynthetic: true,
        ) as PackLoadFailure).problem,
        PackProblem.hashMismatch,
      );
      expect(
        (loadRulePack(
          bytes,
          expectedSha256: '',
          allowSynthetic: true,
        ) as PackLoadFailure).problem,
        PackProblem.hashMismatch,
      );
    });

    test('empty bytes fail as an empty pack', () {
      expect(
        (loadRulePack(
          Uint8List(0),
          expectedSha256: good,
        ) as PackLoadFailure).problem,
        PackProblem.emptyPack,
      );
    });

    test('a pack over the size bound fails before hashing it', () {
      final big = Uint8List(maxPackBytes + 1);
      expect(
        (loadRulePack(big, expectedSha256: good) as PackLoadFailure).problem,
        PackProblem.overBound,
      );
    });

    test('invalid UTF-8 and invalid JSON fail', () {
      for (final raw in [
        Uint8List.fromList([0xFF, 0xFE, 0xFD]),
        Uint8List.fromList(utf8.encode('{"schemaVersion": 1,')),
        Uint8List.fromList(utf8.encode('[]')),
      ]) {
        final r = loadRulePack(
          raw,
          expectedSha256: sha256Hex(raw),
          allowSynthetic: true,
        );
        expect(r, isA<PackLoadFailure>());
      }
    });

    test('a correctly hashed but empty pack is still an empty pack', () {
      final empty = encode(defaultPack(rules: []));
      final r = loadRulePack(
        empty,
        expectedSha256: sha256Hex(empty),
        allowSynthetic: true,
      );
      expect((r as PackLoadFailure).problem, PackProblem.emptyPack);
    });

    test('a synthetic pack is refused by default', () {
      final r = loadRulePack(bytes, expectedSha256: good);
      expect(
        (r as PackLoadFailure).problem,
        PackProblem.syntheticPackInProduction,
      );
    });
  });

  group(
    'what the SHA-256 check establishes (documented, and kept documented)',
    () {
      // Doc comments wrap: compare with comment markers and line breaks
      // collapsed.
      final source = File('lib/data/scam_intel/pack_loader.dart')
          .readAsStringSync()
          .replaceAll('///', ' ')
          .replaceAll(RegExp(r'\s+'), ' ');

      test('the loader states that it checks integrity, not the publisher', () {
        expect(source, contains('INTEGRITY'));
        expect(source, contains('does NOT'));
        expect(source, contains('authenticate'));
        expect(source, contains('not a'));
        expect(source, contains('signature'));
      });

      test('the expected hash is a required argument: there is no default', () {
        expect(
          RegExp('required String expectedSha256').hasMatch(source),
          isTrue,
        );
      });
    },
  );
}
