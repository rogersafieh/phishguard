// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 006: privacy, isolation and performance invariants.
//
// These are STATIC and BEHAVIOURAL checks that hold for every change to the
// engine: no network, no persistence, no AI, no logging, no telemetry, no
// content in results, hidden from every public surface, bounded work.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/scam_intel/normalise.dart';
import 'package:phishguard/domain/scam_intel/types.dart';

import 'support/fixtures.dart';

const engineDirs = ['lib/domain/scam_intel', 'lib/data/scam_intel'];

List<File> engineFiles() => [
  for (final d in engineDirs)
    ...Directory(d)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')),
];

String strip(String source) =>
    source.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

void main() {
  group('no network, no persistence, no AI, no logging (static)', () {
    // Imports the engine must never have.
    final forbiddenImports = <String, String>{
      'dart:io': 'files, sockets and processes',
      'dart:html': 'the browser',
      'dart:ffi': 'native code (the ada parser is injected, not imported)',
      'dart:isolate': 'isolates',
      'dart:developer': 'logging and the debugger',
      'package:http': 'network',
      'package:dio': 'network',
      'package:web_socket': 'network',
      'package:shared_preferences': 'persistence',
      'package:sqflite': 'persistence',
      'package:drift': 'persistence',
      'package:path_provider': 'persistence',
      'package:flutter_secure_storage': 'persistence',
      'package:hive': 'persistence',
      'package:firebase': 'telemetry',
      'package:sentry': 'telemetry',
      'package:flutter/': 'the UI layer',
      'package:flutter_riverpod': 'the UI layer',
      'package:phishguard/data/analysis': 'the AI analysis path',
      'package:phishguard/data/api': 'the project server',
      'package:phishguard/presentation': 'the UI layer',
    };
    // Calls the engine must never make.
    final forbiddenCalls = [
      RegExp(r'\bprint\s*\('),
      RegExp(r'\bdebugPrint\s*\('),
      RegExp(r'\bdeveloper\.log\b'),
      RegExp(r'\bFile\s*\('),
      RegExp(r'\bHttpClient\b'),
      RegExp(r'\bSocket\b'),
      RegExp(r'\bProcess\.'),
      RegExp(r'Platform\.'),
    ];

    test('the engine directories exist and hold code', () {
      expect(engineFiles().length, greaterThanOrEqualTo(6));
    });

    test('no forbidden import', () {
      for (final f in engineFiles()) {
        final src = f.readAsStringSync();
        for (final entry in forbiddenImports.entries) {
          expect(
            RegExp("import\\s+['\"]${RegExp.escape(entry.key)}").hasMatch(src),
            isFalse,
            reason: '${f.path} imports ${entry.key} (${entry.value})',
          );
        }
      }
    });

    test('no forbidden call', () {
      for (final f in engineFiles()) {
        final src = strip(f.readAsStringSync());
        for (final re in forbiddenCalls) {
          expect(re.hasMatch(src), isFalse, reason: '${f.path} matches $re');
        }
      }
    });

    test('the only external packages are crypto and the engine-reused Feature 005 code', () {
      final imports = <String>{};
      for (final f in engineFiles()) {
        for (final m in RegExp(
          r"import\s+'(package:[^']+)'",
        ).allMatches(f.readAsStringSync())) {
          imports.add(m.group(1)!);
        }
      }
      for (final i in imports) {
        expect(
          i.startsWith('package:phishguard/domain/scam_intel/') ||
              i == 'package:crypto/crypto.dart' ||
              i == 'package:phishguard/domain/intel/hostname/extract.dart' ||
              i == 'package:phishguard/domain/intel/hostname/hostname.dart' ||
              i == 'package:phishguard/domain/intel/hostname/whatwg_host_parser.dart',
          isTrue,
          reason: 'unexpected import $i',
        );
      }
    });

    test('FR-24 and FR-25 code is reused, not copied or modified here', () {
      // The engine imports the Feature 005 extraction; it does not import
      // FR-24's code, which lives on the server and in lib/data/url.
      for (final f in engineFiles()) {
        final src = f.readAsStringSync();
        expect(
          src.contains('package:phishguard/data/ada_host_parser'),
          isFalse,
        );
        expect(src.contains('url_check'), isFalse);
      }
    });
  });

  group('hidden from every public surface (FR-26-18)', () {
    test('nothing outside the engine and its tests references it', () {
      final offenders = <String>[];
      for (final root in ['lib', 'integration_test', 'android', 'tool']) {
        final dir = Directory(root);
        if (!dir.existsSync()) continue;
        for (final f in dir.listSync(recursive: true).whereType<File>()) {
          if (f.path.contains('scam_intel')) continue;
          if (!RegExp(r'\.(dart|kt|java|xml|yaml|json|gradle|kts)$')
              .hasMatch(f.path)) {
            continue;
          }
          String text;
          try {
            text = f.readAsStringSync();
          } on Object {
            continue;
          }
          if (text.contains('scam_intel') || text.contains('ScamIntelEngine')) {
            offenders.add(f.path);
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('no rule pack is bundled as an asset, and no synthetic pack is under lib/', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('scam_intel'), isFalse);
      expect(
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.contains('scam') && f.path.endsWith('.json')),
        isEmpty,
      );
    });

    test('the synthetic fixtures live only under test/', () {
      expect(
        File('test/unit/scam_intel/support/fixtures.dart').existsSync(),
        isTrue,
      );
      expect(
        Directory('lib')
            .listSync(recursive: true)
            .whereType<File>()
            .any(
              (f) =>
                  f.path.endsWith('fixtures.dart') && f.path.contains('scam'),
            ),
        isFalse,
      );
    });
  });

  group('results carry no message content', () {
    const marker = 'UNIQUE-MARKER-9f3b2a';
    test('a completed result never contains the input', () {
      final engine = engineFor(defaultPack());
      const text =
          '$marker https://host-a.synthetic.example/$marker 0501234567 zz exact phrase alpha 7731 $marker';
      final o = engine.check(text);
      final c = o as ScamCheckCompleted;
      final dump = StringBuffer()
        ..write(o)
        ..write(c.pack.packVersion);
      for (final f in c.findings) {
        dump
          ..write(f)
          ..write(f.campaign)
          ..write(f.distinguishing)
          ..writeAll(f.matched.map((m) => '${m.kind}${m.label}$m'))
          ..writeAll(
            f.citations.map((x) => '${x.title}${x.url}${x.publisher}'),
          );
      }
      expect(dump.toString().contains(marker), isFalse);
      expect(dump.toString().contains(marker.toLowerCase()), isFalse);
    });

    test(
      'matched features carry only rule-side labels (artefacts as published)',
      () {
        final c = engineFor(
          defaultPack(),
        ).check('https://host-a.synthetic.example/') as ScamCheckCompleted;
        expect(
          c.findings.single.matched.single.label,
          'host-a.synthetic.example',
        );
      },
    );

    test('the engine holds no state between checks', () {
      final engine = engineFor(defaultPack())
        ..check('https://host-a.synthetic.example/');
      final second = engine.check('hello') as ScamCheckCompleted;
      expect(second.findings, isEmpty);
    });
  });

  group('bounded work', () {
    final engine = engineFor(defaultPack());

    test('a 2,000-character message is checked well inside the 300 ms target (desktop; the reference device is measured separately)', () {
      final text = List.generate(
        200,
        (i) => 'word$i ${i % 7 == 0 ? heWordPayment : 'abc'}',
      ).join(' ').substring(0, 2000);
      engine.check(text); // warm up
      final sw = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        engine.check(text);
      }
      sw.stop();
      expect(sw.elapsedMilliseconds / 20, lessThan(300));
    });

    test(
      'a pack at the rule bound with a 2,000-character message stays bounded',
      () {
        final rules = [
          for (var i = 0; i < 480; i++)
            rule(
              'r$i',
              all: [
                host('h$i.synthetic.example'),
                phrase('unlikely phrase number $i xx'),
              ],
            ),
          rule(
            'b-pattern',
            tier: 'B',
            campaign: null,
            languages: ['he', 'en'],
            all: [lex('pay_demand'), structural('has_link')],
            distinguishing: 'synthetic',
          ),
        ];
        final big = engineFor(defaultPack(rules: rules));
        final text = List.filled(
          200,
          'abcdefghij klmnop',
        ).join(' ').substring(0, 2000);
        final sw = Stopwatch()..start();
        for (var i = 0; i < 10; i++) {
          big.check(text);
        }
        sw.stop();
        expect(sw.elapsedMilliseconds / 10, lessThan(300));
      },
    );

    test('adversarial inputs complete in bounded time', () {
      final inputs = <String>[
        'a' * maxInputCodeUnits,
        'a.' * (maxInputCodeUnits ~/ 2),
        ('1' * 20000),
        '0 ' * 10000,
        '+972 ' * 4000,
        'https://' * 2500,
        '\u200B' * maxInputCodeUnits,
        '\u202E' * maxInputCodeUnits,
        ('a\u0301' * 10000),
        '(' * 20000,
        'x.${'y' * 60}.' * 300,
        '\uD800' * 10000,
      ];
      for (final s in inputs) {
        final sw = Stopwatch()..start();
        final o = engine.check(s);
        sw.stop();
        expect(o, isA<ScamCheckReport>());
        // A bound that skipped content is never reported as complete.
        if (o is ScamCheckCompleted) {
          expect(o.limitations.any((l) => l is IncompleteAnalysis), isFalse);
        }
        expect(
          sw.elapsedMilliseconds,
          lessThan(3000),
          reason: s.substring(0, 12.clamp(0, s.length)),
        );
      }
    });

    test('the input bound is part of the contract', () {
      expect(maxInputCodeUnits, 20000);
    });
  });
}
