// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 009, T922: static invariants for FR-30 (constitution v2.7.0, the
// FR-30 constraint; contracts/ui-contract.md invariants).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/domain/references/registry.dart';

List<File> dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

String strip(String source) =>
    source.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

bool imports(String src, String prefix) =>
    RegExp("import\\s+['\"]${RegExp.escape(prefix)}").hasMatch(src);

String unix(File f) => f.path.replaceAll(r'\', '/');

const network = <String>['dart:io', 'dart:html', 'package:http', 'package:dio', 'package:web_socket', 'package:url_launcher'];
const storage = <String>['package:shared_preferences', 'package:sqflite', 'package:drift', 'package:path_provider', 'package:flutter_secure_storage', 'package:hive'];
const telemetry = <String>['dart:developer', 'package:firebase', 'package:sentry'];

final logging = <RegExp>[
  RegExp(r'\bprint\s*\('),
  RegExp(r'\bdebugPrint\s*\('),
  RegExp(r'\bdeveloper\.log\b'),
  RegExp(r'\bHttpClient\b'),
  RegExp(r'\bSocket\b'),
];

void main() {
  final domain = dartFiles('lib/domain/references');
  final feature = dartFiles('lib/features/references');

  test('the planned files exist', () {
    expect(domain.length, greaterThanOrEqualTo(6));
    expect(feature.length, greaterThanOrEqualTo(8));
  });

  test('the domain: no network, storage, telemetry, Flutter, logging or app data layer', () {
    for (final f in domain) {
      final src = f.readAsStringSync();
      for (final p in [...network, ...storage, ...telemetry, 'package:flutter/', 'package:flutter_riverpod', 'package:phishguard/data/']) {
        expect(imports(src, p), isFalse, reason: '${f.path} imports $p');
      }
      for (final re in logging) {
        expect(re.hasMatch(strip(src)), isFalse, reason: '${f.path} matches $re');
      }
    }
  });

  test('the feature layer: no network, storage, telemetry or logging', () {
    for (final f in feature) {
      final src = f.readAsStringSync();
      for (final p in [...network, ...storage, ...telemetry, 'package:phishguard/data/']) {
        expect(imports(src, p), isFalse, reason: '${f.path} imports $p');
      }
      for (final re in logging) {
        expect(re.hasMatch(strip(src)), isFalse, reason: '${f.path} matches $re');
      }
    }
  });

  test('the official-site channel is used in one file, and passes an id only', () {
    for (final f in dartFiles('lib')) {
      final src = strip(f.readAsStringSync());
      final uses = src.contains('MethodChannel(kOfficialSiteChannel') || src.contains("'phishguard/official_site'");
      final isLauncher = unix(f) == 'lib/features/references/official_site_launcher.dart';
      expect(uses && !isLauncher, isFalse, reason: unix(f));
    }
    final launcher = File('lib/features/references/official_site_launcher.dart').readAsStringSync();
    expect(launcher, contains("<String, Object>{'id': destination.id}"));
    expect(strip(launcher), isNot(contains('destination.url')));
  });

  test('the clipboard is written only by the detail screen, and never read', () {
    for (final f in [...domain, ...feature]) {
      final src = strip(f.readAsStringSync());
      if (unix(f) == 'lib/features/references/reference_detail_screen.dart') {
        expect(RegExp(r'Clipboard\.').allMatches(src).length, 1);
        expect(src, contains('Clipboard.setData'));
      } else {
        expect(src, isNot(contains('Clipboard.')), reason: f.path);
      }
      expect(src, isNot(contains('Clipboard.getData')), reason: f.path);
    }
  });

  test('the development flag is ANDed with !kReleaseMode everywhere FR-30 is reached', () {
    expect(File('lib/features/references/references_dev_flag.dart').readAsStringSync(), contains("!kReleaseMode && bool.fromEnvironment('OFFICIAL_REFERENCES_DEV')"));
    expect(File('lib/app.dart').readAsStringSync(), contains('if (officialReferences && !kReleaseMode)'));
    expect(File('lib/features/home/home_screen.dart').readAsStringSync(), contains('!kReleaseMode && ref.watch(officialReferencesEnabledProvider)'));
    final summary = File('lib/features/evidence/evidence_summary_screen.dart').readAsStringSync();
    expect(summary, matches(RegExp(r'if \(!kReleaseMode &&\s+ref\.watch\(officialReferencesEnabledProvider\)\)')));
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, isNot(contains('/references/')));
    expect(main, isNot(contains('officialReferences')));
    expect(main, isNot(contains('referenceVerifiersProvider')));
  });

  test('only the router, home and the evidence summary reach the feature', () {
    final allowed = {'lib/app.dart', 'lib/features/home/home_screen.dart', 'lib/features/evidence/evidence_summary_screen.dart'};
    for (final f in dartFiles('lib')) {
      final path = unix(f);
      if (path.startsWith('lib/features/references/') || path.startsWith('lib/domain/references/')) continue;
      final src = f.readAsStringSync();
      final reaches = imports(src, 'package:phishguard/features/references/') || imports(src, 'package:phishguard/domain/references/');
      expect(reaches && !allowed.contains(path), isFalse, reason: '$path reaches FR-30');
    }
  });

  test('the only verifier in lib/ contacts nobody; authorised provenance is confined', () {
    final implementers = <String>[];
    for (final f in dartFiles('lib')) {
      final src = strip(f.readAsStringSync());
      if (RegExp(r'implements\s+ReferenceVerifier').hasMatch(src)) implementers.add(unix(f));
      if (src.contains('RecordProvenance.authorisedIntegration')) {
        expect(unix(f), 'lib/features/references/references_strings.dart', reason: 'authorisedIntegration used in ${unix(f)}');
      }
    }
    expect(implementers, ['lib/domain/references/verification.dart']);
    final verification = File('lib/domain/references/verification.dart').readAsStringSync();
    expect(RegExp('implements ReferenceVerifier').allMatches(verification).length, 1);
    expect(verification, contains('final class NoIntegrationVerifier implements ReferenceVerifier'));
  });

  test('dev/references is synthetic only and never claims an authorised integration', () {
    final files = dartFiles('dev/references');
    expect(files, isNotEmpty);
    for (final f in files) {
      final src = strip(f.readAsStringSync());
      expect(src, isNot(contains('authorisedIntegration')), reason: f.path);
      expect(src, isNot(contains(RegExp(r'isSynthetic\s*=>\s*false'))), reason: f.path);
    }
    final mocks = File('dev/references/mock_verifiers.dart').readAsStringSync();
    for (final m in RegExp(r"'([A-Z]{2}\d{9}([A-Z]{2}))'").allMatches(mocks)) {
      expect(m[2], 'ZZ', reason: 'synthetic postal numbers use ZZ: ${m[1]}');
    }
    for (final m in RegExp(r"'(\d{11})'").allMatches(mocks)) {
      expect(m[1], startsWith('99900'), reason: m[1]);
    }
  });

  test('lib/ never imports dev/', () {
    for (final f in dartFiles('lib')) {
      expect(RegExp(r'''import\s+['"][^'"]*dev/''').hasMatch(f.readAsStringSync()), isFalse, reason: f.path);
    }
  });

  test("the platform side's destinations equal the registry", () {
    final kotlin = File('android/app/src/main/kotlin/com/example/phishguard/MainActivity.kt').readAsStringSync();
    final map = {
      for (final m in RegExp('"([a-z0-9-]+)" to "(https://[^"]+)"').allMatches(kotlin)) m[1]!: m[2]!,
    };
    expect(map, {for (final p in referenceRegistry) p.destination.id: p.destination.url});
    expect(kotlin, contains('ApplicationInfo.FLAG_DEBUGGABLE'));
    expect(kotlin, contains('Intent.CATEGORY_BROWSABLE'));
  });

  test('no string claims that removal of personal details guarantees anonymity (FR-28 item 12)', () {
    for (final arb in ['lib/l10n/app_he.arb', 'lib/l10n/app_en.arb']) {
      final text = File(arb).readAsStringSync().toLowerCase();
      for (final word in ['anonym', 'אנונימ', 'לא ניתן לזהות אותך', 'cannot be identified', "can't be identified"]) {
        expect(text, isNot(contains(word)), reason: '$arb contains "$word"');
      }
    }
  });

  // Feature 010, T1003: a format match (UPU S10 is used by postal services
  // worldwide) shows that a number is well formed, never that the named
  // organisation issued it or that a parcel exists; and the heading names the
  // organisation to check with, not an owner.
  test('a format match never reads as proof of issuer or existence', () {
    final he = File('lib/l10n/app_he.arb').readAsStringSync();
    final en = File('lib/l10n/app_en.arb').readAsStringSync();
    String value(String arb, String key) => RegExp('"$key": "([^"]*)"').firstMatch(arb)![1]!;
    expect(value(en, 'refFormatMatches'), allOf(contains("doesn't show which organisation issued it"), contains('or that it exists')));
    expect(value(he, 'refFormatMatches'), allOf(contains('לא מראה איזה ארגון הנפיק אותו'), contains('שהוא קיים')));
    expect(value(en, 'refItemHeading'), '{kind} · to check with {org}');
    expect(value(he, 'refItemHeading'), '{kind} · לבדיקה מול {org}');
  });

  test('no SMS permission (owner: never collect background SMS)', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('READ_SMS')));
    expect(manifest, isNot(contains('RECEIVE_SMS')));
  });
}
