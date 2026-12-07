// Dense test tables: one case per line is easier to review than wrapped ones.
// ignore_for_file: lines_longer_than_80_chars

// Feature 008, T820: static invariants for FR-28 (constitution v2.6.0, FR-28
// clauses; contracts/ui-contract.md invariants).
//
// - The domain sends nothing, stores nothing, calls no AI and logs nothing.
// - The feature layer sends nothing and stores nothing either.
// - FR-28 is gated: the flag is ANDed with `!kReleaseMode`, and only the
//   router and the home screen reach the feature.
// - No SMS permission or SMS reading anywhere.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

List<File> dartFiles(String dir) => Directory(dir)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

String strip(String source) =>
    source.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

bool imports(String src, String prefix) =>
    RegExp("import\\s+['\"]${RegExp.escape(prefix)}").hasMatch(src);

const network = <String>['dart:io', 'dart:html', 'package:http', 'package:dio', 'package:web_socket', 'package:url_launcher'];
const storage = <String>['package:shared_preferences', 'package:sqflite', 'package:drift', 'package:path_provider', 'package:flutter_secure_storage', 'package:hive'];
const telemetry = <String>['dart:developer', 'package:firebase', 'package:sentry'];
const appPaths = <String>['package:phishguard/data/', 'package:phishguard/features/settings/app_language.dart'];

final calls = <RegExp>[
  RegExp(r'\bprint\s*\('),
  RegExp(r'\bdebugPrint\s*\('),
  RegExp(r'\bdeveloper\.log\b'),
  RegExp(r'\bHttpClient\b'),
  RegExp(r'\bSocket\b'),
  RegExp(r'\bClipboard\.'),
];

void main() {
  final domain = dartFiles('lib/domain/community');
  final feature = dartFiles('lib/features/community');

  test('the domain and feature directories hold the planned files', () {
    expect(domain.length, greaterThanOrEqualTo(8));
    expect(feature.length, greaterThanOrEqualTo(7));
  });

  test('the domain: no network, storage, telemetry, Flutter, AI path or app data layer', () {
    for (final f in domain) {
      final src = f.readAsStringSync();
      for (final p in [...network, ...storage, ...telemetry, ...appPaths, 'package:flutter/', 'package:flutter_riverpod']) {
        expect(imports(src, p), isFalse, reason: '${f.path} imports $p');
      }
      for (final re in calls) {
        expect(re.hasMatch(strip(src)), isFalse, reason: '${f.path} matches $re');
      }
    }
  });

  test('the feature layer: no network, storage, telemetry or app data layer', () {
    for (final f in feature) {
      final src = f.readAsStringSync();
      for (final p in [...network, ...storage, ...telemetry, ...appPaths]) {
        expect(imports(src, p), isFalse, reason: '${f.path} imports $p');
      }
      for (final re in calls) {
        expect(re.hasMatch(strip(src)), isFalse, reason: '${f.path} matches $re');
      }
    }
  });

  test('the development flag is ANDed with !kReleaseMode', () {
    final flag = File('lib/features/community/community_dev_flag.dart').readAsStringSync();
    expect(flag, contains("!kReleaseMode && bool.fromEnvironment('COMMUNITY_REPORTS_DEV')"));
    final app = File('lib/app.dart').readAsStringSync();
    expect(app, contains('if (communityReports && !kReleaseMode)'));
    final home = File('lib/features/home/home_screen.dart').readAsStringSync();
    expect(home, contains('!kReleaseMode && ref.watch(communityReportsEnabledProvider)'));
  });

  test('main() never enables FR-28', () {
    final main = File('lib/main.dart').readAsStringSync();
    expect(main, isNot(contains('community')));
  });

  test('only the router and the home screen reach the feature', () {
    final allowed = {'lib/app.dart', 'lib/features/home/home_screen.dart'};
    for (final f in dartFiles('lib')) {
      final path = f.path.replaceAll(r'\', '/');
      if (path.startsWith('lib/features/community/') || path.startsWith('lib/domain/community/')) {
        continue;
      }
      final src = f.readAsStringSync();
      final reaches = imports(src, 'package:phishguard/features/community/') || imports(src, 'package:phishguard/domain/community/');
      expect(reaches && !allowed.contains(path), isFalse, reason: '$path reaches FR-28');
    }
  });

  test('the domain never reads the install token', () {
    for (final f in [...domain, ...feature]) {
      expect(f.readAsStringSync(), isNot(contains('installToken')), reason: f.path);
    }
  });

  test('no SMS permission or SMS reading (owner: never collect background SMS)', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, isNot(contains('READ_SMS')));
    expect(manifest, isNot(contains('RECEIVE_SMS')));
    for (final f in [...domain, ...feature]) {
      expect(f.readAsStringSync().toLowerCase(), isNot(contains('telephony')), reason: f.path);
    }
  });

  test('lib/ holds no synthetic report and never imports dev/', () {
    for (final f in dartFiles('lib')) {
      final src = f.readAsStringSync();
      expect(src.contains('synthetic: true'), isFalse, reason: f.path);
      expect(RegExp(r'''import\s+['"][^'"]*dev/''').hasMatch(src), isFalse, reason: f.path);
    }
  });

  test('every synthetic report is marked synthetic and uses reserved hosts', () {
    final seed = File('dev/community/synthetic_reports.dart').readAsStringSync();
    final hosts = RegExp('https?://([a-z0-9.-]+)').allMatches(seed).map((m) => m.group(1)!);
    expect(hosts, isNotEmpty);
    for (final host in hosts) {
      expect(host, matches(RegExp(r'\.(example|test|invalid)$')), reason: host);
    }
    expect(seed, contains('synthetic: true'));
  });
}
